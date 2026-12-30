// SPDX-License-Identifier: GPL-3.0-or-later
// CPU, peripherals and VDU on the 48 MHz service clock: 24 MHz EFI, 8 MHz CPU.
// The VDU owns the only SDRAM controller. No board diagnostics/PLL/PHY here.
// COMPACT_EXECUTION_UNIT selects the smaller implementation of the 8086
// execution unit; both give the same results and clocks.
// NDP_SOCKET builds the 8087 socket; ndp_fitted says whether an 8087 is in
// it. An empty socket leaves the bus exactly as a machine without one.
module pc1512_cpu_vdu_core #(parameter OPEN_EXPANSION=1,parameter EXPANSIONS=0,parameter integer MEDIA_TIMEOUT_CLOCKS=262144,
 parameter bit COMPACT_EXECUTION_UNIT=0,parameter bit NDP_SOCKET=0,parameter bit BOARD_TIME=0)(
 input wire memory_clk,
    /* verilator lint_off UNUSEDSIGNAL */ input wire ndp_fitted, /* verilator lint_on UNUSEDSIGNAL */
    input wire clk,cold_reset,warm_reset,run_enable,
    input wire font_load_start,font_load_finish,font_load_abort,font_load_valid,font_load_wide,
    input wire [26:0] font_load_address,input wire [15:0] font_load_data,
    output wire font_ready,font_busy,font_error,
    input wire ems_enable,
    input wire intr_pin,nmi_pin,test_pin,input wire [1:0] font_quadrant,
    input wire [3:0] dma_dreq,input wire dma_eop_n,
    output wire dma_dev_valid,input wire dma_dev_ready,output wire dma_dev_write,
    output wire [1:0] dma_dev_channel,output wire [7:0] dma_dev_wdata,
    input wire dma_dev_rsp_valid,output wire dma_dev_rsp_ready,input wire [7:0] dma_dev_rdata,input wire dma_dev_error,
    output wire [3:0] dma_dack_n,output wire dma_tc,dma_granted,dma_busy,dma_fault,
    output wire [31:0] dma_transfers,dma_io_operations,
    output wire pit_irq0,system_irq1,speaker,software_reset_active,peripheral_reset,
    output wire [31:0] pit_operations,system_operations,
    input wire fdc_drive_ready,fdc_media_present,fdc_write_protected,
    input wire fdc_drive_b_ready,fdc_media_b_present,fdc_write_b_protected,fdc_a_8spt,fdc_a_single_sided,hd_rom_enable,memory_640,
    // Drive B: fdc_no_drive_b 1 when no drive is fitted on the cable;
    // fdc_b_40_cylinders 1 for a 40-cylinder 360K drive, 0 for an
    // 80-cylinder 720K drive.
    input wire fdc_no_drive_b,fdc_b_40_cylinders,
    input wire video_fast,
    input wire disk_fast,
    output wire fdc_media_valid,input wire fdc_media_ready,output wire fdc_media_write,
    output wire [1:0] fdc_media_unit,output wire [10:0] fdc_media_lba,output wire [8:0] fdc_media_offset,output wire [7:0] fdc_media_wdata,output wire fdc_media_mark_deleted,
    input wire fdc_media_rsp_valid,output wire fdc_media_rsp_ready,input wire [7:0] fdc_media_rdata,input wire [2:0] fdc_media_error,input wire fdc_media_deleted,
    output wire fdc_irq6,fdc_drq2,output wire [5:0] fdc_dor,output wire [7:0] fdc_msr,
    output wire [31:0] fdc_io_operations,fdc_dma_bytes,fdc_media_operations,
    output wire fdc_motion_us_tick,output wire [1:0] fdc_motion_active,fdc_motion_started,output wire [3:0] fdc_motion_srt,
    input wire keyboard_attached,keyboard_event_valid,output wire keyboard_event_ready,
    input wire [6:0] keyboard_event_code,input wire keyboard_event_pressed,
    input wire [5:0] keyboard_joystick,input wire [1:0] keyboard_mouse_buttons,
    input wire keyboard_external_clock,keyboard_external_data,
    output wire keyboard_clock_release,keyboard_data_release,keyboard_reset_qualified,
    output wire [31:0] keyboard_transmitted,keyboard_received,
    output wire [3:0] keyboard_queued,output wire keyboard_input_error,
    input wire mouse_x_step,mouse_x_positive,mouse_y_step,mouse_y_positive,
    output wire [7:0] mouse_x_count,mouse_y_count,output wire [31:0] mouse_operations,
    input wire [7:0] pic_irq_external,output wire pic_intr,
    output wire [31:0] pic_operations,pic_acknowledges,
    output wire [7:0] pic_irr,pic_isr,pic_imr,
    input wire parallel_busy,parallel_ack_n,parallel_paper_out,parallel_selected,parallel_error_n,
    input wire [3:0] parallel_control_asserted,input wire [2:0] parallel_link_value,
    output wire [7:0] parallel_data,output wire parallel_strobe_n,parallel_autofeed_n,parallel_init_n,parallel_select_n,parallel_irq7,
    output wire [31:0] parallel_operations,
    input wire uart_sin,uart_cts_n,uart_dsr_n,uart_ri_n,uart_dcd_n,
    output wire uart_sout,uart_dtr_n,uart_rts_n,uart_out1_n,uart_out2_n,uart_irq4,
    output wire [31:0] uart_operations,uart_transmitted,uart_received,
    // Settings file of the clock chip: load is the pulse of a mount and comes
    // with a warm reset, which lasts while busy. Then the bytes of the file.
    input wire settings_load,settings_present,output wire settings_busy,
    output wire settings_valid,input wire settings_ready,output wire settings_write,output wire [8:0] settings_offset,output wire [7:0] settings_wdata,
    input wire settings_rsp_valid,input wire [7:0] settings_rdata,input wire settings_error,
    // Time of the board for the clock chip (BOARD_TIME), see palim_battery_rtc.
    input wire time_valid,output wire time_ready,input wire [2:0] time_index,input wire [7:0] time_data,output wire time_done,
    input wire rtc_seed_preserve_calendar,output wire [7:0] rtc_drive_config,rtc_config_checksum,
    input wire rtc_seed_valid,output wire rtc_seed_ready,input wire [5:0] rtc_seed_address,input wire [7:0] rtc_seed_data,
    output wire [7:0] rtc_image_data,
    output wire rtc_irq2,rtc_uip,output wire [31:0] rtc_operations,rtc_updates,
    input wire load_valid,load_write,output wire load_ready,
    input wire [17:0] load_address,input wire [31:0] load_wdata,input wire [3:0] load_be,
    output wire load_rsp_valid,input wire load_rsp_ready,output wire [31:0] load_rdata,
    output wire x_valid,input wire x_ready,output wire x_write,
    output wire [15:0] x_address,output wire [7:0] x_wdata,
    input wire x_rsp_valid,output wire x_rsp_ready,input wire [7:0] x_rdata,input wire x_error,
    output wire initialized,cpu_clk,cpu_reset,retired,halted,unsupported,
    output wire [7:0] unsupported_opcode,output wire [223:0] architectural_state,
    output wire fault,output wire [19:0] fault_address,
    output wire [31:0] cycles_completed,bytes_completed,io_pulses,
    output wire bridge_idle,output wire [3:0] bridge_state,
    output wire video_ce,hsync_n,vsync_n,csync_n,tv_blank,
    output wire [5:0] red,green,blue,
    output wire [9:0] hpos,output wire [8:0] vpos,
    output wire [5:0] mode_control,colour_select,output wire [3:0] border,
    output wire [7:0] glyph_character,output wire [2:0] glyph_row,output wire [7:0] glyph_bits,
    output wire pixel_active,output wire [3:0] pixel_irgb,
    output wire underflow,deadline_missed,word_miss,
    output wire vdu_io_read,vdu_io_write,output wire [15:0] vdu_io_address,
    output wire [7:0] vdu_io_data,vdu_io_rdata,output wire vdu_io_owned,
    output wire [12:0] sd_address,output wire [1:0] sd_bank,
    output wire sd_cs_n,sd_ras_n,sd_cas_n,sd_we_n,sd_cke,
    output wire [1:0] sd_dqm,output wire [15:0] dq_o,output wire dq_oe,input wire [15:0] dq_i
);
    // Oscillator division continues during reset so the 8284 sees clock edges.
    reg efi=0;
    always @(posedge clk)efi<=!efi;
    reg [5:0] warm_count;
    reg warm_pending,vdu_reset,warm_done;
    assign peripheral_reset=vdu_reset;
    wire software_reset_request;
    reg [14:0] software_reset_count;
    assign software_reset_active=software_reset_count!=0;
    wire reset_request=warm_reset || software_reset_request;
    wire warm_active=reset_request || software_reset_active || warm_count!=0 || warm_pending || vdu_reset;
    wire sys_busy;
    always @(posedge clk)begin
        if(cold_reset)begin warm_count<=0;warm_pending<=0;vdu_reset<=1;warm_done<=0;software_reset_count<=0;end
        else begin
            vdu_reset<=0;
            if(software_reset_request)software_reset_count<=15'd24576;
            else if(software_reset_count!=0)software_reset_count<=software_reset_count-1'b1;
            if(reset_request)begin warm_count<=6'd48;warm_pending<=1;warm_done<=0;end
            else if(warm_count!=0 && !settings_busy)warm_count<=warm_count-1'b1;
            if(warm_pending && !warm_done && bridge_idle && !sys_busy && !dma_busy)begin
                vdu_reset<=1;warm_done<=1;
            end
            if(!reset_request && !software_reset_active && warm_count==0 && warm_done)warm_pending<=0;
        end
    end
    wire cpu_res_n=initialized && run_enable && font_ready && !warm_active && !cold_reset;
    /* verilator lint_off UNUSEDSIGNAL */ wire [15:0] ad_out,ad_oe,ad_in; /* verilator lint_on UNUSEDSIGNAL */
    wire [3:0] a_out;
    wire bhe_n,ale,mrdc_n,mwtc_n,iorc_n,iowc_n,inta_n,bus_ready;
    wire dma_hrq,dma_rq_n,cpu_grant,cpu_owned;
    wire [19:0] dma_address;
    wire cpu_fault;wire [19:0] cpu_fault_address;
    assign fault=cpu_fault || dma_fault;
    assign fault_address=dma_fault ? dma_address : cpu_fault_address;
    // Local bus shared by the CPU and the 8087 socket (RQ/GT1, TEST, the
    // status and AD lines), resolved in the generate block below.
    /* verilator lint_off UNUSEDSIGNAL */
    wire [1:0] cpu_qs;
    wire cpu_reset_pin,cpu_ready_pin,cpu_rq1_grant,cpu_a_status_oe,cpu_bhe_oe;
    /* verilator lint_on UNUSEDSIGNAL */
    wire cpu_test_pin,cpu_rq1_n,ndp_nmi_source;
    wire bus_ale,bus_bhe_n,bus_mrdc_n,bus_mwtc_n,bus_amwc_n;
    wire [15:0] bus_ad;wire [3:0] bus_a;wire [2:0] bus_status;
    // The adapter takes its reset asynchronously: vdu_reset is shorter than a
    // CPU clock, and the CPU clock stands still in a cold reset. Register it,
    // so that no glitch of the decode reaches the CPU clock domain.
    reg dma_arbitration_reset;
    always @(posedge clk)dma_arbitration_reset<=cold_reset || vdu_reset;
    pc1512_dma_rqgt dma_arbitration(.cpu_clk(cpu_clk),.reset(dma_arbitration_reset),
        .hrq(dma_hrq),.cpu_grant(cpu_grant),.cpu_reset(cpu_reset),.cpu_owned(cpu_owned),.rq_n(dma_rq_n),.granted(dma_granted));
    // Related CPU/service clocks: register the grant before the service-domain
    // target mux. No DMA transaction starts until this sampled grant is high.
    reg service_dma_granted;
    always @(posedge clk)begin
        if(cold_reset || vdu_reset)service_dma_granted<=0;
        else service_dma_granted<=dma_granted && bridge_idle;
    end
    reg cpu_bus_ready,service_cpu_reset;
    reg [15:0] cpu_ad_in;
    // CPU rising edges derive from service rising edges. Return data/READY on
    // the opposite service edge so neither changes at a CPU sampling edge.
    // This phase relationship is timed explicitly, without false/multicycle paths.
    always @(negedge clk)begin
        if(cold_reset)begin cpu_bus_ready<=0;cpu_ad_in<=16'hffff;end
        else begin cpu_bus_ready<=bus_ready;cpu_ad_in<=ad_in;end
    end
    // Keep the CPU recovery/reset decode out of the service-domain target mux.
    // Warm/cold reset still abort immediately; accepted replies are drained.
    always @(posedge clk)begin
        if(cold_reset)service_cpu_reset<=1;
        else service_cpu_reset<=cpu_reset;
    end
    // The board adapter waits for completed data on conventional RAM reads, so
    // READY skips the CPU's latch on those transfers only.
    /* verilator lint_off UNUSEDSIGNAL */ wire [2:0] cpu_bus_kind;wire [19:0] cpu_bus_address; /* verilator lint_on UNUSEDSIGNAL */
    wire direct_ram_read=(cpu_bus_kind==0 || cpu_bus_kind==1) &&
                         (!cpu_bus_address[19] || (memory_640 && cpu_bus_address[19:17]==3'b100));
    // Only RESET stops the CPU: its 8288 follows the status lines, and a cycle
    // withdrawn after it was announced would still run on the bus.
    palim8086_isolated #(.COMPACT_EXECUTION_UNIT(COMPACT_EXECUTION_UNIT)) processor(
        .ready_direct(direct_ram_read),
        .efi(efi),.power_reset(cold_reset),.csync(1'b0),.res_n(cpu_res_n),
        .rdy1(cpu_bus_ready),.rdy2(1'b0),.aen1(1'b0),.aen2(1'b1),.async_mode(1'b0),
        .intr_pin(intr_pin || pic_intr),.nmi_pin(system_nmi),.test_pin(cpu_test_pin),
        .clk(cpu_clk),.pclk(),.reset_pin(cpu_reset_pin),.reset(cpu_reset),.ready(cpu_ready_pin),.intr(),.nmi(),.test_busy(),
        .prefetch_enable(1'b1),.start(1'b0),.state_load(1'b0),.run(1'b1),.initial_state(224'b0),
        .architectural_state(architectural_state),.load_ready(),.idle(),.retired(retired),.unsupported(unsupported),.halted(halted),
        .interrupt_taken(),.interrupt_kind(),.unsupported_opcode(unsupported_opcode),.eu_state(),
        .ad_in(cpu_ad_in),.rq0_n(dma_rq_n),.rq1_n(cpu_rq1_n),.rq0_drive_low(cpu_grant),.rq1_drive_low(cpu_rq1_grant),.bus_owned(cpu_owned),
        .ad_out(ad_out),.ad_oe(ad_oe),.a_status_out(a_out),.a_status_oe(cpu_a_status_oe),.bhe_status_out(bhe_n),.bhe_status_oe(cpu_bhe_oe),
        .status(cpu_status),.status_oe(),.lock_n(),.lock_oe(),.rd_n(),.ale(ale),.den(),.dt_r(),
        .mrdc_n(mrdc_n),.mwtc_n(mwtc_n),.amwc_n(cpu_amwc_n),.iorc_n(iorc_n),.iowc_n(iowc_n),.aiowc_n(),.inta_n(inta_n),
        .qs(cpu_qs),.phase(),.bus_kind(cpu_bus_kind),.bus_address(cpu_bus_address),.bus_lanes(),.bus_data(),.queue_valid(),.queue_take(),
        .queue_first(),.redirect_active(),.queue_byte(),.queue_count(),.queue_contents()
    );
    wire v_valid,v_ready,v_write,v_rsp_valid,v_rsp_ready,v_error;
    wire [19:0] v_address;wire [7:0] v_wdata,v_rdata;
    wire m_valid,m_ready,m_write,m_rsp_valid,m_rsp_ready;
    wire [22:0] m_address;wire [31:0] m_wdata,m_rdata;wire [3:0] m_be;
    wire cx_valid,cx_ready,cx_write,cx_rsp_valid,cx_rsp_ready,cx_error;
    wire [15:0] cx_address;wire [7:0] cx_wdata,cx_rdata;
    wire dio_valid,dio_ready,dio_rsp_valid,dio_rsp_ready,dio_error;wire [7:0] dio_rdata;
    wire a_valid,a_ready,a_rsp_valid,a_rsp_ready,a_error,inta_end;
    wire [7:0] a_rdata;
    wire fdc_decode=cx_address[9:3]==7'h7e;
    wire f_ready,f_rsp_valid,f_rsp_ready,f_error;wire [7:0] f_rdata;
    wire fdc_dma_active,fdc_dma_valid,fdc_dma_ready,fdc_dma_rsp_valid,fdc_dma_rsp_ready,fdc_dma_error;wire [7:0] fdc_dma_rdata;
    wire pic_decode=cx_address[9:1]==9'h010;
    wire c_ready,c_rsp_valid,c_rsp_ready,c_error,c_rsp_inta;wire [7:0] c_rdata;
    wire [7:0] irq_sources=pic_irq_external | {parallel_irq7,fdc_irq6,1'b0,uart_irq4,1'b0,rtc_irq2,system_irq1,pit_irq0};
    reg [7:0] irq_meta,irq_sync;
    always @(posedge clk)begin
        if(cold_reset || vdu_reset)begin irq_meta<=0;irq_sync<=0;end
        else begin irq_meta<=irq_sources;irq_sync<=irq_meta;end
    end
    wire dma_decode=cx_address[9:4]==0 || (cx_address[9:0]>=10'h081 && cx_address[9:0]<=10'h083);
    wire pit_decode=cx_address[9:2]==8'h10;
    wire control_decode=(cx_address[9:0]>=10'h060 && cx_address[9:0]<=10'h066) || cx_address[9:0]==10'h0a0;
    wire rtc_decode=cx_address[9:1]==9'h038;
    wire mouse_decode=cx_address[9:2]==8'h1e;
    wire mo_ready,mo_rsp_valid,mo_rsp_ready,mo_error;wire [7:0] mo_rdata;
    wire parallel_decode=cx_address[9:2]==8'hde;
    wire l_ready,l_rsp_valid,l_rsp_ready,l_error;wire [7:0] l_rdata;
    wire uart_decode=cx_address[9:3]==7'h7f;
    wire u_ready,u_rsp_valid,u_rsp_ready,u_error;wire [7:0] u_rdata;wire uart_tick;
    wire r_ready,r_rsp_valid,r_rsp_ready,r_error;wire [7:0] r_rdata;
    wire p_ready,p_rsp_valid,p_rsp_ready,p_error,sio_ready,sio_rsp_valid,sio_rsp_ready,sio_error;
    wire [7:0] p_rdata,sio_rdata;
    wire [2:0] pit_out;wire pit_gate2,system_nmi;
    wire ems_decode=cx_address[9:2]==8'h98;
    wire em_ready,em_rsp_valid;wire [31:0] ems_pages;
    palim_ems ems(.clk(clk),.reset(cold_reset),.enabled(ems_enable),.frame_select(2'd1),.io_select(2'd0),
        .io_valid(cx_valid && ems_decode),.io_ready(em_ready),.io_write(cx_write),.io_address(cx_address),.io_wdata(cx_wdata),
        .io_hit(),.io_rsp_valid(em_rsp_valid),.io_rsp_ready(cx_rsp_ready && io_owner==10),.io_rdata(),
        .mem_valid(1'b0),.mem_ready(),.mem_write(1'b0),.mem_address(20'b0),.mem_wdata(8'b0),
        .mem_rsp_valid(),.mem_rsp_ready(1'b1),.mem_rdata(),
        .ram_valid(),.ram_ready(1'b0),.ram_write(),.ram_address(),.ram_wdata(),
        .ram_rsp_valid(1'b0),.ram_rsp_ready(),.ram_rdata(8'b0),.page_probe(ems_pages));
    wire [3:0] decoded_owner=ems_decode ? 4'd10:fdc_decode ? 4'd9:pic_decode ? 4'd8:dma_decode ? 4'd1:pit_decode ? 4'd2:control_decode ? 4'd3:rtc_decode ? 4'd4:uart_decode ? 4'd5:parallel_decode ? 4'd6:mouse_decode ? 4'd7:4'd0;
    reg [3:0] io_owner;
    always @(posedge clk)if(cold_reset)io_owner<=0;else if(cx_valid && cx_ready)io_owner<=decoded_owner;
    assign dio_valid=cx_valid && dma_decode;assign x_valid=cx_valid && decoded_owner==0;
    assign x_write=cx_write;assign x_address=cx_address;assign x_wdata=cx_wdata;
    assign cx_ready=ems_decode ? em_ready:fdc_decode ? f_ready:pic_decode ? c_ready:dma_decode ? dio_ready:pit_decode ? p_ready:control_decode ? sio_ready:rtc_decode ? r_ready:uart_decode ? u_ready:parallel_decode ? l_ready:mouse_decode ? mo_ready:x_ready;
    assign cx_rsp_valid=io_owner==10 ? em_rsp_valid:io_owner==9 ? f_rsp_valid:io_owner==8 ? (c_rsp_valid && !c_rsp_inta):io_owner==1 ? dio_rsp_valid:io_owner==2 ? p_rsp_valid:io_owner==3 ? sio_rsp_valid:io_owner==4 ? r_rsp_valid:io_owner==5 ? u_rsp_valid:io_owner==6 ? l_rsp_valid:io_owner==7 ? mo_rsp_valid:x_rsp_valid;
    assign cx_rdata=io_owner==10 ? 8'hff:io_owner==9 ? f_rdata:io_owner==8 ? c_rdata:io_owner==1 ? dio_rdata:io_owner==2 ? p_rdata:io_owner==3 ? sio_rdata:io_owner==4 ? r_rdata:io_owner==5 ? u_rdata:io_owner==6 ? l_rdata:io_owner==7 ? mo_rdata:x_rdata;
    // A register access always completes on the I/O channel, also at a port with
    // no device or a register that its chip does not define: it is no machine
    // fault. Memory, interrupt acknowledge and DMA keep their own errors.
    assign cx_error=1'b0;
    /* verilator lint_off UNUSEDSIGNAL */ wire unused_register_error=io_owner==10 ? 1'b0:io_owner==9 ? f_error:io_owner==8 ? c_error:io_owner==1 ? dio_error:io_owner==2 ? p_error:io_owner==3 ? sio_error:io_owner==4 ? r_error:io_owner==5 ? u_error:io_owner==6 ? l_error:io_owner==7 ? mo_error:x_error; /* verilator lint_on UNUSEDSIGNAL */
    assign dio_rsp_ready=cx_rsp_ready && io_owner==1;assign p_rsp_ready=cx_rsp_ready && io_owner==2;
    assign sio_rsp_ready=cx_rsp_ready && io_owner==3;assign x_rsp_ready=cx_rsp_ready && io_owner==0;
    assign r_rsp_ready=cx_rsp_ready && io_owner==4;
    assign u_rsp_ready=cx_rsp_ready && io_owner==5;
    assign l_rsp_ready=cx_rsp_ready && io_owner==6;
    assign mo_rsp_ready=cx_rsp_ready && io_owner==7;
    assign a_ready=c_ready;assign a_rsp_valid=c_rsp_valid && c_rsp_inta;
    assign a_rdata=c_rdata;assign a_error=c_error;
    assign c_rsp_ready=c_rsp_inta ? a_rsp_ready:(cx_rsp_ready && io_owner==8);
    pc1512_pic8259 pic(.clk(clk),.bus_reset(cold_reset),.system_reset(vdu_reset),.irq(irq_sync),
        .valid(a_valid || (cx_valid && pic_decode)),.ready(c_ready),.write(cx_write),.address(cx_address[0]),.inta(a_valid),.wdata(cx_wdata),
        .rsp_valid(c_rsp_valid),.rsp_ready(c_rsp_ready),.rdata(c_rdata),.error(c_error),.rsp_inta(c_rsp_inta),
        .inta_end(inta_end),.interrupt_request(pic_intr),.irr(pic_irr),.isr(pic_isr),.imr(pic_imr),.initialized(),.ack_phase(),
        .operations(pic_operations),.acknowledges(pic_acknowledges));
    assign f_rsp_ready=cx_rsp_ready && io_owner==9;
    // disk_fast: Original or Fast drive mechanics for the controller below.
    palim_fdc765 #(.MEDIA_TIMEOUT_CLOCKS(MEDIA_TIMEOUT_CLOCKS),.ENABLE_B(EXPANSIONS)) fdc(.clk(clk),.fast(disk_fast),.cold_reset(cold_reset),.system_reset(vdu_reset),
        .no_drive({fdc_no_drive_b,1'b0}),.b_40_cylinders(fdc_b_40_cylinders),
        .io_valid(cx_valid && fdc_decode),.io_ready(f_ready),.io_write(cx_write),.io_address(cx_address[2:0]),.io_wdata(cx_wdata),
        .io_rsp_valid(f_rsp_valid),.io_rsp_ready(f_rsp_ready),.io_rdata(f_rdata),.io_error(f_error),
        .drive_ready(fdc_drive_ready),.media_present(fdc_media_present),.write_protected(fdc_write_protected),
        .drive_b_ready(fdc_drive_b_ready),.media_b_present(fdc_media_b_present),.write_b_protected(fdc_write_b_protected),.a_8spt(fdc_a_8spt),.a_10spt(1'b0),.a_single_sided(fdc_a_single_sided),.media_unit(fdc_media_unit),
        .irq6(fdc_irq6),.drq2(fdc_drq2),.dma_active(fdc_dma_active),.tc(dma_tc && dt_channel==2),
        .dma_complete(dt_rsp_valid && dt_rsp_ready && dt_channel==2),
        .dma_valid(fdc_dma_valid),.dma_ready(fdc_dma_ready),.dma_write(dma_dev_write),.dma_wdata(dma_dev_wdata),
        .dma_rsp_valid(fdc_dma_rsp_valid),.dma_rsp_ready(fdc_dma_rsp_ready),.dma_rdata(fdc_dma_rdata),.dma_error(fdc_dma_error),
        .media_valid(fdc_media_valid),.media_ready(fdc_media_ready),.media_write(fdc_media_write),.media_lba(fdc_media_lba),.media_offset(fdc_media_offset),
        .media_wdata(fdc_media_wdata),.media_mark_deleted(fdc_media_mark_deleted),
        .media_rsp_valid(fdc_media_rsp_valid),.media_rsp_ready(fdc_media_rsp_ready),.media_rdata(fdc_media_rdata),.media_error(fdc_media_error),.media_deleted(fdc_media_deleted),
        .dor(fdc_dor),.msr(fdc_msr),.io_operations(fdc_io_operations),.dma_bytes(fdc_dma_bytes),.media_operations(fdc_media_operations),.state_probe(),
        .motion_us_tick(fdc_motion_us_tick),.motion_active(fdc_motion_active),.motion_started(fdc_motion_started),.motion_srt(fdc_motion_srt));
    pc1512_mouse mouse(.clk(clk),.bus_reset(cold_reset),.system_reset(vdu_reset),
        .x_step(mouse_x_step),.x_positive(mouse_x_positive),.y_step(mouse_y_step),.y_positive(mouse_y_positive),
        .valid(cx_valid && mouse_decode),.ready(mo_ready),.write(cx_write),.address(cx_address[1:0]),
        .rsp_valid(mo_rsp_valid),.rsp_ready(mo_rsp_ready),.rdata(mo_rdata),.error(mo_error),
        .x_count(mouse_x_count),.y_count(mouse_y_count),.operations(mouse_operations));
    pc1512_parallel parallel(.clk(clk),.bus_reset(cold_reset),.system_reset(vdu_reset),
        .valid(cx_valid && parallel_decode),.ready(l_ready),.write(cx_write),.address(cx_address[1:0]),.wdata(cx_wdata),
        .rsp_valid(l_rsp_valid),.rsp_ready(l_rsp_ready),.rdata(l_rdata),.error(l_error),
        .busy(parallel_busy),.ack_n(parallel_ack_n),.paper_out(parallel_paper_out),.selected(parallel_selected),.error_n(parallel_error_n),
        .control_asserted(parallel_control_asserted),.link_value(parallel_link_value),
        .data(parallel_data),.strobe_n(parallel_strobe_n),.autofeed_n(parallel_autofeed_n),.init_n(parallel_init_n),.select_n(parallel_select_n),
        .irq7(parallel_irq7),.operations(parallel_operations),.control_probe());
    pc1512_uart_clock uart_clock(.clk(clk),.reset(cold_reset),.tick1843(uart_tick));
    pc1512_uart8250 uart(.clk(clk),.bus_reset(cold_reset),.system_reset(vdu_reset),.tick1843(uart_tick),
        .valid(cx_valid && uart_decode),.ready(u_ready),.write(cx_write),.address(cx_address[2:0]),.wdata(cx_wdata),
        .rsp_valid(u_rsp_valid),.rsp_ready(u_rsp_ready),.rdata(u_rdata),.error(u_error),
        .sin(uart_sin),.cts_n(uart_cts_n),.dsr_n(uart_dsr_n),.ri_n(uart_ri_n),.dcd_n(uart_dcd_n),
        .sout(uart_sout),.dtr_n(uart_dtr_n),.rts_n(uart_rts_n),.out1_n(uart_out1_n),.out2_n(uart_out2_n),.irq(),.irq4(uart_irq4),
        .operations(uart_operations),.transmitted(uart_transmitted),.received(uart_received),.baud_tick(),.lsr_probe(),.msr_probe());
    wire rtc_tick,seed_ready_internal;
    assign rtc_seed_ready=!run_enable && seed_ready_internal;
    wire rtc_valid,rtc_ready,rtc_write,rtc_address,rtc_rsp_valid,rtc_rsp_ready;wire [7:0] rtc_wdata;
    pc1512_rtc_clock rtc_clock(.clk(clk),.tick32768(rtc_tick));
    pc1512_rtc146818 rtc(.clk(clk),.bus_reset(cold_reset),.system_reset(vdu_reset),.tick32768(rtc_tick),.power_good(1'b1),
        .seed_preserve_calendar(rtc_seed_preserve_calendar),.drive_config(rtc_drive_config),.config_checksum(rtc_config_checksum),
        .seed_valid(rtc_seed_valid && !run_enable),.seed_ready(seed_ready_internal),.seed_address(rtc_seed_address),.seed_data(rtc_seed_data),.image_data(rtc_image_data),
        .valid(rtc_valid),.ready(rtc_ready),.write(rtc_write),.address(rtc_address),.wdata(rtc_wdata),
        .rsp_valid(rtc_rsp_valid),.rsp_ready(rtc_rsp_ready),.rdata(r_rdata),.error(r_error),
        .irq(rtc_irq2),.uip(rtc_uip),.sqw(),.operations(rtc_operations),.updates(rtc_updates),.index_probe(),.phase_probe());
    // The batteries: the 64 bytes of the chip in a file.
    palim_battery_rtc #(.PLACE(1),.BOARD_TIME(BOARD_TIME)) battery(.clk(clk),.reset(cold_reset),
        .load(settings_load),.present(settings_present),.update(rtc_uip),.busy(settings_busy),
        .guest_valid(cx_valid && rtc_decode),.guest_ready(r_ready),.guest_write(cx_write),.guest_address(cx_address[0]),.guest_wdata(cx_wdata),
        .guest_rsp_valid(r_rsp_valid),.guest_rsp_ready(r_rsp_ready),
        .rtc_valid(rtc_valid),.rtc_ready(rtc_ready),.rtc_write(rtc_write),.rtc_address(rtc_address),.rtc_wdata(rtc_wdata),
        .rtc_rsp_valid(rtc_rsp_valid),.rtc_rsp_ready(rtc_rsp_ready),.rtc_rdata(r_rdata),
        .file_valid(settings_valid),.file_ready(settings_ready),.file_write(settings_write),.file_offset(settings_offset),.file_wdata(settings_wdata),
        .file_rsp_valid(settings_rsp_valid),.file_rdata(settings_rdata),.file_error(settings_error),
        .time_valid(time_valid),.time_ready(time_ready),.time_index(time_index),.time_data(time_data),.time_done(time_done));
    assign pit_irq0=pit_out[0];
    palim_pit8253 pit(.clk(clk),.reset(cold_reset || vdu_reset),
        .valid(cx_valid && pit_decode),.ready(p_ready),.write(cx_write),.address(cx_address[1:0]),.wdata(cx_wdata),
        .rsp_valid(p_rsp_valid),.rsp_ready(p_rsp_ready),.rdata(p_rdata),.error(p_error),
        .gate2(pit_gate2),.out(pit_out),.tick(),.operations(pit_operations));
    /* verilator lint_off UNUSEDSIGNAL */ wire key_valid,key_ready,key_clock,key_ack;wire [7:0] key_data,key_port_b; /* verilator lint_on UNUSEDSIGNAL */
    wire key_tx_clock,key_tx_data;
    assign keyboard_clock_release=key_clock && key_tx_clock;
    assign keyboard_data_release=!key_ack && key_tx_data;
    pc1512_keyboard keyboard(.clk(clk),.cold_reset(cold_reset),.attached(keyboard_attached),
        .clock_enable(key_clock),.data_enable(!key_port_b[7]),.ack(key_ack),
        .event_valid(keyboard_event_valid),.event_ready(keyboard_event_ready),.event_code(keyboard_event_code),.event_pressed(keyboard_event_pressed),
        .joystick(keyboard_joystick),.mouse_buttons(keyboard_mouse_buttons),
        .clock_release(key_tx_clock),.data_release(key_tx_data),.qualified_reset(keyboard_reset_qualified),
        .transmitted(keyboard_transmitted),.queued(keyboard_queued),.input_error(keyboard_input_error));
    pc1512_keyboard_rx keyboard_rx(.clk(clk),.reset(cold_reset || vdu_reset || keyboard_reset_qualified),
        .enabled(key_clock && !key_port_b[7]),.clock_pin(keyboard_clock_release && keyboard_external_clock),
        .data_pin(keyboard_data_release && keyboard_external_data),.valid(key_valid),.ready(key_ready),.data(key_data),.received(keyboard_received));
    pc1512_system_control control_ports(.clk(clk),.cold_reset(cold_reset),.system_reset(vdu_reset),
        .valid(cx_valid && control_decode),.ready(sio_ready),.write(cx_write),.address(cx_address[9:0]),.wdata(cx_wdata),
        .rsp_valid(sio_rsp_valid),.rsp_ready(sio_rsp_ready),.rdata(sio_rdata),.error(sio_error),
        .pit_out2(pit_out[2]),.parity_error(1'b0),.io_check(1'b0),.ndp_irq(ndp_nmi_source),
        .keyboard_reset(keyboard_reset_qualified),.keyboard_valid(key_valid),.keyboard_data(key_data),.keyboard_ready(key_ready),.keyboard_clock(key_clock),.keyboard_ack(key_ack),
        .irq1(system_irq1),.nmi(system_nmi),.speaker(speaker),.gate2(pit_gate2),
        .reset_request(software_reset_request),.port_b(key_port_b),.operations(system_operations));
    wire cpu_amwc_n;
    wire [2:0] cpu_status;
    generate
        if(NDP_SOCKET)begin:ndp_socket
            pc1512_ndp_socket socket(.clk(clk),.cpu_clk(cpu_clk),.cold_reset(cold_reset),.fitted(ndp_fitted),
                .cpu_reset_pin(cpu_reset_pin),.cpu_ready_pin(cpu_ready_pin),.cpu_rq1_grant(cpu_rq1_grant),
                .cpu_qs(cpu_qs),.cpu_ad_out(ad_out),.cpu_ad_oe(ad_oe),.cpu_ad_in(cpu_ad_in),
                .cpu_a(a_out),.cpu_a_oe(cpu_a_status_oe),.cpu_bhe_n(bhe_n),.cpu_bhe_oe(cpu_bhe_oe),.cpu_status(cpu_status),
                .cpu_ale(ale),.cpu_mrdc_n(mrdc_n),.cpu_mwtc_n(mwtc_n),.cpu_amwc_n(cpu_amwc_n),.test_pin(test_pin),.nmi_pin(nmi_pin),
                .cpu_rq1_n(cpu_rq1_n),.cpu_test_pin(cpu_test_pin),.nmi_source(ndp_nmi_source),
                .bus_ale(bus_ale),.bus_ad(bus_ad),.bus_a(bus_a),.bus_bhe_n(bus_bhe_n),.bus_status(bus_status),
                .bus_mrdc_n(bus_mrdc_n),.bus_mwtc_n(bus_mwtc_n),.bus_amwc_n(bus_amwc_n));
        end else begin:empty_socket
            assign cpu_rq1_n=1'b1;
            assign cpu_test_pin=test_pin;
            assign ndp_nmi_source=nmi_pin;
            assign bus_ale=ale;assign bus_ad=ad_out;assign bus_a=a_out;assign bus_bhe_n=bhe_n;assign bus_status=cpu_status;
            assign bus_mrdc_n=mrdc_n;assign bus_mwtc_n=mwtc_n;assign bus_amwc_n=cpu_amwc_n;
        end
    endgenerate
    pc1512_posted_cpu_bus48 #(.OPEN_EXPANSION(OPEN_EXPANSION),.OPTION_ROM(EXPANSIONS)) bus_adapter(
        .amwc_n(bus_amwc_n),.video_fast(video_fast),
        .ems_enable(ems_enable),.ems_pages(ems_pages),        .option_rom_enable(hd_rom_enable),.ram_640(memory_640),
        // DMA reads, including refresh, cannot change cached RAM. Invalidate
        // on an accepted DMA backing-store write, before CPU bus ownership
        // resumes. Loader mode and reset/abort still discard every entry.
        .clk(clk),.cold_reset(cold_reset),.abort(warm_active || service_cpu_reset),.bus_status(bus_status),.invalidate_memory(loader_mode || (dm_valid && dm_ready && dm_write)),
        .ale(bus_ale),.ad_out(bus_ad),.a_out(bus_a),.bhe_n(bus_bhe_n),
        .mrdc_n(bus_mrdc_n),.mwtc_n(bus_mwtc_n),.iorc_n(iorc_n),.iowc_n(iowc_n),.inta_n(inta_n),
        .ready(bus_ready),.ad_in(ad_in),.idle(bridge_idle),.fault(cpu_fault),.fault_address(cpu_fault_address),
        .v_valid(v_valid),.v_ready(v_ready),.v_write(v_write),.v_address(v_address),.v_wdata(v_wdata),
        .v_rsp_valid(v_rsp_valid),.v_rsp_ready(v_rsp_ready),.v_rdata(v_rdata),.v_error(v_error),
        .io_write(vdu_io_write),.io_read(vdu_io_read),.io_address(vdu_io_address),.io_wdata(vdu_io_data),
        .io_read_valid(vdu_io_owned),.io_rdata(vdu_io_rdata),
        .m_valid(m_valid),.m_ready(m_ready),.m_write(m_write),.m_address(m_address),.m_wdata(m_wdata),.m_be(m_be),
        .m_rsp_valid(m_rsp_valid),.m_rsp_ready(m_rsp_ready),.m_rdata(m_rdata),
        .x_valid(cx_valid),.x_ready(cx_ready),.x_write(cx_write),.x_address(cx_address),.x_wdata(cx_wdata),
        .x_rsp_valid(cx_rsp_valid),.x_rsp_ready(cx_rsp_ready),.x_rdata(cx_rdata),.x_error(cx_error),
        .a_valid(a_valid),.a_ready(a_ready),.a_rsp_valid(a_rsp_valid),.a_rsp_ready(a_rsp_ready),.a_rdata(a_rdata),.a_error(a_error),.inta_end(inta_end),
        .cycles_completed(cycles_completed),.bytes_completed(bytes_completed),.io_pulses(io_pulses),.state_probe(bridge_state)
    );
    reg [3:0] dma_divider;
    always @(posedge clk)if(cold_reset)dma_divider<=0;else dma_divider<=dma_divider==11 ? 4'd0:dma_divider+1'b1;
    wire dt_valid,dt_ready,dt_rsp_valid,dt_rsp_ready,dt_error;
    wire [1:0] dt_channel,dt_kind;
    wire dm_valid,dm_ready,dm_write,dm_rsp_valid,dm_rsp_ready;
    wire [22:0] dm_address;wire [31:0] dm_wdata;wire [3:0] dm_be;
    wire dv_valid,dv_ready,dv_write,dv_rsp_valid,dv_rsp_ready,dv_error;
    wire [19:0] dv_address;wire [7:0] dv_wdata;
    wire vm_ready,vm_rsp_valid,vm_rsp_ready,vm_error;wire [7:0] vm_rdata;
    pc1512_dma8237 dma(
        .clk(clk),.reset(cold_reset || vdu_reset),.abort(warm_active),.tick4(dma_divider==11),
        .io_valid(dio_valid),.io_ready(dio_ready),.io_write(cx_write),.io_address(cx_address[9:0]),.io_wdata(cx_wdata),
        .io_rsp_valid(dio_rsp_valid),.io_rsp_ready(dio_rsp_ready),.io_rdata(dio_rdata),.io_error(dio_error),
        .dreq(dma_dreq | {1'b0,fdc_drq2,1'b0,refresh_pending}),.eop_n(dma_eop_n),.hrq(dma_hrq),.grant(service_dma_granted),
        .transfer_valid(dt_valid),.transfer_ready(dt_ready),.transfer_address(dma_address),.transfer_channel(dt_channel),.transfer_type(dt_kind),
        .transfer_rsp_valid(dt_rsp_valid),.transfer_rsp_ready(dt_rsp_ready),.transfer_error(dt_error),.busy(dma_busy),
        .dack_n(dma_dack_n),.tc_pulse(dma_tc),.fault(dma_fault),.transfers(dma_transfers),.io_operations(dma_io_operations),
        .address_probe(),.count_probe(),.mask_probe(),.command_probe());
    pc1512_dma_bus48 #(.OPTION_ROM(EXPANSIONS)) dma_master(.ems_enable(ems_enable),.ems_pages(ems_pages),.option_rom_enable(hd_rom_enable),.ram_640(memory_640),
        .clk(clk),.reset(cold_reset),.abort(warm_active),.granted(service_dma_granted && bridge_idle),
        .valid(dt_valid),.ready(dt_ready),.address(dma_address),.channel(dt_channel),.kind(dt_kind),
        .rsp_valid(dt_rsp_valid),.rsp_ready(dt_rsp_ready),.error(dt_error),
        .m_valid(dm_valid),.m_ready(dm_ready),.m_write(dm_write),.m_address(dm_address),.m_wdata(dm_wdata),.m_be(dm_be),
        .m_rsp_valid(dm_rsp_valid),.m_rsp_ready(dm_rsp_ready),.m_rdata(s_rdata),
        .v_valid(dv_valid),.v_ready(dv_ready),.v_write(dv_write),.v_address(dv_address),.v_wdata(dv_wdata),
        .v_rsp_valid(dv_rsp_valid),.v_rsp_ready(dv_rsp_ready),.v_rdata(vm_rdata),.v_error(dv_error),
        .dev_valid(dev_valid),.dev_ready(dev_ready),.dev_write(dma_dev_write),.dev_channel(dma_dev_channel),.dev_wdata(dma_dev_wdata),
        .dev_rsp_valid(dev_rsp_valid),.dev_rsp_ready(dev_rsp_ready),.dev_rdata(dev_rdata),.dev_error(dev_error),.idle());
    // Channel zero is the refresh sink: a rising edge of PIT OUT1 latches a
    // request until the DMA serves it. This glue logic is inferred.
    wire dev_valid,dev_ready,dev_rsp_valid,dev_rsp_ready,dev_error;wire [7:0] dev_rdata;
    wire refresh_select=dma_dev_channel==0 && dma_dev_write;
    wire fdc_select=dma_dev_channel==2 && fdc_dma_active;
    reg refresh_pending,last_out1,refresh_reply;reg [1:0] device_owner;
    assign dma_dev_valid=dev_valid && !refresh_select && !fdc_select;
    assign fdc_dma_valid=dev_valid && fdc_select && !refresh_select;
    assign dev_ready=refresh_select ? !refresh_reply:fdc_select ? fdc_dma_ready:dma_dev_ready;
    assign dev_rsp_valid=device_owner==0 ? refresh_reply:device_owner==1 ? fdc_dma_rsp_valid:dma_dev_rsp_valid;
    assign dev_rdata=device_owner==0 ? 8'b0:device_owner==1 ? fdc_dma_rdata:dma_dev_rdata;
    assign dev_error=device_owner==1 ? fdc_dma_error:device_owner==2 && dma_dev_error;
    assign dma_dev_rsp_ready=dev_rsp_ready && device_owner==2;
    assign fdc_dma_rsp_ready=dev_rsp_ready && device_owner==1;
    always @(posedge clk)begin
        if(cold_reset)begin refresh_pending<=0;last_out1<=0;refresh_reply<=0;device_owner<=0;end
        else begin
            last_out1<=pit_out[1];
            if(refresh_reply && dev_rsp_ready)refresh_reply<=0;
            if(dev_valid && dev_ready)begin
                device_owner<=refresh_select ? 0:fdc_select ? 1:2;
                if(refresh_select)begin refresh_reply<=1;refresh_pending<=0;end
            end
            if(!last_out1 && pit_out[1])refresh_pending<=1;
            if(vdu_reset)begin refresh_pending<=0;last_out1<=0;end
        end
    end
    assign v_ready=!service_dma_granted && vm_ready;assign dv_ready=service_dma_granted && vm_ready;
    assign v_rsp_valid=!service_dma_granted && vm_rsp_valid;assign dv_rsp_valid=service_dma_granted && vm_rsp_valid;
    assign v_rdata=vm_rdata;assign v_error=vm_error;assign dv_error=vm_error;
    assign vm_rsp_ready=service_dma_granted ? dv_rsp_ready:v_rsp_ready;
    reg port_busy;reg [1:0] system_owner;
    wire loader_mode=!run_enable && bridge_idle;
    wire s_valid,s_ready,s_write,s_rsp_valid,s_rsp_ready;
    wire [22:0] s_address;wire [31:0] s_wdata,s_rdata;wire [3:0] s_be;
    assign sys_busy=port_busy;
    assign s_valid=!port_busy && !cold_reset && (loader_mode ? load_valid : service_dma_granted ? dm_valid:m_valid);
    assign s_write=loader_mode ? load_write : service_dma_granted ? dm_write:m_write;
    // Loader address: a guest 32-bit word address, at most physical 0FFFFFh,
    // never the reserved 2 MiB of VRAM.
    assign s_address=loader_mode ? {5'b0,load_address} : service_dma_granted ? dm_address:m_address;
    assign s_wdata=loader_mode ? load_wdata : service_dma_granted ? dm_wdata:m_wdata;
    assign s_be=loader_mode ? load_be : service_dma_granted ? dm_be:m_be;
    assign load_ready=loader_mode && !port_busy && !cold_reset && s_ready;
    assign m_ready=!loader_mode && !service_dma_granted && !port_busy && !cold_reset && s_ready;
    assign dm_ready=!loader_mode && service_dma_granted && !port_busy && !cold_reset && s_ready;
    assign load_rsp_valid=port_busy && system_owner==0 && s_rsp_valid;
    assign m_rsp_valid=port_busy && system_owner==1 && s_rsp_valid;
    assign dm_rsp_valid=port_busy && system_owner==2 && s_rsp_valid;
    assign load_rdata=s_rdata;assign m_rdata=s_rdata;
    assign s_rsp_ready=port_busy && (system_owner==0 ? load_rsp_ready : system_owner==2 ? dm_rsp_ready:m_rsp_ready);
    always @(posedge clk)begin
        if(cold_reset)begin port_busy<=0;system_owner<=0;end
        else begin
            if(s_valid && s_ready)begin port_busy<=1;system_owner<=loader_mode ? 2'd0 : service_dma_granted ? 2'd2:2'd1;end
            if(s_rsp_valid && s_rsp_ready)port_busy<=0;
        end
    end
    reg [21:0] dot_phase;reg dot_ce;
    wire [22:0] dot_sum={1'b0,dot_phase}+23'd715909;
    always @(posedge clk)begin
        if(cold_reset)begin dot_phase<=0;dot_ce<=0;end
        else begin dot_ce<=dot_sum>=23'd2400000;dot_phase<=22'(dot_sum>=23'd2400000 ? dot_sum-23'd2400000 : dot_sum);end
    end
    wire glyph_fetch;
    pc1512_font_rom font(.clk(clk),.reset(cold_reset),.fetch(glyph_fetch),.quadrant(font_quadrant),.character(glyph_character),.row(glyph_row),.bits(glyph_bits),
        .load_start(font_load_start),.load_finish(font_load_finish),.load_abort(font_load_abort),
        .load_valid(font_load_valid),.load_wide(font_load_wide),.load_address(font_load_address),.load_data(font_load_data),
        .ready(font_ready),.busy(font_busy),.error(font_error));
    pc1512_vdu_rgb #(.CLOCK_MHZ(48)) vdu(.memory_clk(memory_clk),
        .clk(clk),.cold_reset(cold_reset),.vdu_reset(vdu_reset),.dot_ce(dot_ce),
        .lightpen_input(1'b0),.lightpen_switch_off(1'b1),
        .io_write(vdu_io_write),.io_read(vdu_io_read),.io_address(vdu_io_address),.io_data(vdu_io_data),
        .io_read_valid(vdu_io_owned),.io_rdata(vdu_io_rdata),.mode_control(mode_control),.colour_select(colour_select),.border(border),
        .cpu_valid(service_dma_granted ? dv_valid:v_valid),.cpu_ready(vm_ready),.cpu_write(service_dma_granted ? dv_write:v_write),
        .cpu_address(service_dma_granted ? dv_address:v_address),.cpu_wdata(service_dma_granted ? dv_wdata:v_wdata),
        .cpu_rsp_valid(vm_rsp_valid),.cpu_rsp_ready(vm_rsp_ready),.cpu_rdata(vm_rdata),.cpu_error(vm_error),
        .sys_valid(s_valid),.sys_ready(s_ready),.sys_write(s_write),.sys_address(s_address),.sys_wdata(s_wdata),.sys_byte_enable(s_be),
        .sys_rsp_valid(s_rsp_valid),.sys_rsp_ready(s_rsp_ready),.sys_rdata(s_rdata),
        .glyph_fetch(glyph_fetch),.glyph_character(glyph_character),.glyph_row(glyph_row),.glyph_bits(glyph_bits),
        .video_ce(video_ce),.hsync_n(hsync_n),.vsync_n(vsync_n),.csync_n(csync_n),.tv_blank(tv_blank),.red(red),.green(green),.blue(blue),
        .hpos(hpos),.vpos(vpos),.pixel_active(pixel_active),.pixel_irgb(pixel_irgb),
        .underflow(underflow),.deadline_missed(deadline_missed),.word_miss(word_miss),
        .captured(),.capture_missed(),.capture_event(),.active_valid(),.active_base(),.frame_flyback(),.line_tick(),.frame_tick(),
        .fifo_level(),.scan_word_valid(),.auto_started(),.initialized(initialized),
        .sd_address(sd_address),.sd_bank(sd_bank),.sd_cs_n(sd_cs_n),.sd_ras_n(sd_ras_n),.sd_cas_n(sd_cas_n),.sd_we_n(sd_we_n),.sd_cke(sd_cke),
        .sd_dqm(sd_dqm),.dq_o(dq_o),.dq_oe(dq_oe),.dq_i(dq_i)
    );
endmodule
