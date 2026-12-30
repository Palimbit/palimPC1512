// SPDX-License-Identifier: GPL-3.0-or-later
// Complete physical-pin transactions from the related /6 CPU clock into 48 MHz.
// CPU clock MUST be derived from this service clock as in cpu_vdu_core.
// ALE/address and command/data are captured after one full service period;
// replies remain stable through synchronized READY and command release.
// This is not a CDC adapter for an unrelated external 8086 clock.
module pc1512_cpu_bus48 #(parameter OPEN_EXPANSION=1,parameter OPTION_ROM=0,parameter PACK_SYSTEM_WORDS=1,parameter READ_BUFFER=1,parameter VIDEO_MIN_SERVICE=294)(
    input wire ahead_fill_valid,input wire [19:0] ahead_fill_address,input wire [31:0] ahead_fill_data,
    output wire ahead_seed_valid,output wire [19:0] ahead_seed_address,
    input wire option_rom_enable,ram_640,video_fast,
    input wire ems_enable,input wire [31:0] ems_pages,
    input wire clk,cold_reset,abort,
    input wire [2:0] bus_status,input wire invalidate_memory,
    input wire ale,input wire [15:0] ad_out,input wire [3:0] a_out,
    input wire bhe_n,mrdc_n,mwtc_n,iorc_n,iowc_n,inta_n,
    output wire ready,output reg [15:0] ad_in,
    output wire idle,output reg fault,output reg [19:0] fault_address,
    output wire v_valid,input wire v_ready,output wire v_write,
    output wire [19:0] v_address,output wire [7:0] v_wdata,
    input wire v_rsp_valid,output wire v_rsp_ready,input wire [7:0] v_rdata,input wire v_error,
    output wire io_write,io_read,output wire [15:0] io_address,output wire [7:0] io_wdata,
    input wire io_read_valid,input wire [7:0] io_rdata,
    output wire m_valid,input wire m_ready,output wire m_write,
    output wire [22:0] m_address,output wire [31:0] m_wdata,output wire [3:0] m_be,
    input wire m_rsp_valid,output wire m_rsp_ready,input wire [31:0] m_rdata,
    output wire x_valid,input wire x_ready,output wire x_write,
    output wire [15:0] x_address,output wire [7:0] x_wdata,
    input wire x_rsp_valid,output wire x_rsp_ready,input wire [7:0] x_rdata,input wire x_error,
    output wire a_valid,input wire a_ready,input wire a_rsp_valid,output wire a_rsp_ready,
    input wire [7:0] a_rdata,input wire a_error,output wire inta_end,
    output reg [31:0] cycles_completed,bytes_completed,io_pulses,
    output wire [3:0] state_probe
);
    localparam [3:0] IDLE=0,DECODE=1,VREQ=2,VWAIT=3,MREQ=4,MWAIT=5,IOPULSE=6,XREQ=7,XWAIT=8,END=9,AREQ=10,AWAIT=11;
    reg [3:0] state;
    reg last_ale,have_address,reply;
    reg [19:0] latched_address,base;
    reg [1:0] latched_lanes,remaining;
    reg lane,write_cycle,io_cycle,inta_cycle;
    reg [15:0] data;
    reg ems_cycle;reg [6:0] ems_page;
    reg packed_cycle;
    reg buffered_read;
    // Snapshot-only: read ordinary RAM before MRDC, after captured ALE and
    // the cache-miss lookup. No IO/VRAM/EMS/ROM read is advanced.
    reg early_candidate,early_code,early_inflight,early_cancelled;
    wire early_start=early_candidate && have_address && state==IDLE &&
        cache_response && !early_cached_match && !abort && !cold_reset;
    wire [15:0] early_pair=latched_address[1] ? m_rdata[31:16]:m_rdata[15:0];
    // PC1512 TR1 1.11.6.2: at least twelve 125ns wait states per VRAM
    // cycle, including the 16-to-8-bit conversion. This models the floor;
    // the undocumented capture/contention phase is not reproduced here.
    // video_fast drops this hold: a display RAM cycle then ends as soon as
    // its byte transfers complete. Each cycle takes the setting at its ALE.
    reg [8:0] video_delay;
    wire ems_memory=ems_enable && byte_address[19:16]==4'hd;
    wire [7:0] selected_ems_page=ems_pages[byte_address[15:14]*8+:8];
    wire [2:0] command=!mrdc_n?3'd1:!iorc_n?3'd2:!mwtc_n?3'd3:!iowc_n?3'd4:!inta_n?3'd5:3'd0;
    wire [19:0] byte_address=base+{19'b0,lane};
    wire [7:0] byte_data=lane ? data[15:8]:data[7:0];
    // Fixed 512 KiB profile: no external monochrome 4 KiB card. FF is the
    // explicit unpopulated-bus model; writes must not allocate RAM or touch VDU.
    wire video_memory=byte_address>=20'hb8000 && byte_address<=20'hbbfff;
    wire option_rom=OPTION_ROM && option_rom_enable && byte_address>=20'hc8000 && byte_address<=20'hc8fff;
    wire system_memory=option_rom || byte_address<20'h80000 || (ram_640 && byte_address<20'ha0000) || byte_address>=(OPEN_EXPANSION ? 20'hf0000:20'hfc000);
    wire readonly_memory=option_rom || byte_address>=(OPEN_EXPANSION ? 20'hf0000:20'hfc000);
    // The local RAM and paired ROS chips have a 16-bit bus. ISA option ROM,
    // EMS, VRAM and I/O remain byte transactions even for an aligned word.
    wire local_word=PACK_SYSTEM_WORDS && remaining==2'b11 && !lane &&
        (byte_address<20'h80000 || (ram_640 && byte_address<20'ha0000) ||
         byte_address>=(OPEN_EXPANSION ? 20'hf0000:20'hfc000));
    wire [19:0] mapped_address=OPEN_EXPANSION && byte_address>=20'hf0000 ? {6'b111111,byte_address[13:0]}:byte_address;
    wire [9:0] io_port=byte_address[9:0];
    wire ale_edge=ale && !last_ale;
    wire [19:0] pin_address={a_out,ad_out};
    wire [19:0] pin_mapped=OPEN_EXPANSION && pin_address>=20'hf0000 ? {6'b111111,pin_address[13:0]}:pin_address;
    wire pin_local=pin_address<20'h80000 || (ram_640 && pin_address<20'ha0000) || pin_address>=(OPEN_EXPANSION ? 20'hf0000:20'hfc000);
    wire cache_flush_busy;
    wire demand_fill=READ_BUFFER && state==MWAIT && m_rsp_valid && !write_cycle && !ems_cycle && !option_rom && !abort && !early_cancelled;
    wire ahead_cache_fill=ahead_fill_valid && !demand_fill && !(READ_BUFFER && ale_edge && pin_local && (bus_status==4 || bus_status==5) && !abort && !cold_reset) && !(ale_edge && bus_status==6 && pin_local) &&
        !invalidate_memory && !cache_flush_busy && !abort && !cold_reset;
    assign ahead_seed_valid=demand_fill && early_code &&
        (mapped_address<20'h80000 || (ram_640 && mapped_address<20'ha0000));
    assign ahead_seed_address=mapped_address;
    wire early_cached_match;wire cache_response,cache_hit;wire [31:0] cache_data;
    wire [15:0] cache_pair=latched_address[1] ? cache_data[31:16]:cache_data[15:0];
    pc1512_read_buffer_bram #(.INDEX_BITS(11)) read_buffer(.clk(clk),.reset(cold_reset || abort),.invalidate(invalidate_memory),
        .lookup_valid(READ_BUFFER && ale_edge && pin_local && (bus_status==4 || bus_status==5) && !abort && !cold_reset),.lookup_address(pin_mapped),
        .response_valid(cache_response),.hit(cache_hit),.raw_match(early_cached_match),.response_data(cache_data),
        .fill_valid(demand_fill || ahead_cache_fill),.fill_address(ahead_cache_fill ? ahead_fill_address:mapped_address),.fill_data(ahead_cache_fill ? ahead_fill_data:m_rdata),
        .store_valid(ale_edge && bus_status==6 && pin_local),.store_address(pin_mapped),.flush_busy(cache_flush_busy));
    wire absent_io=(io_port>=10'h2f8 && io_port<=10'h2ff) ||
        (io_port>=10'h278 && io_port<=10'h27f) ||
        (io_port>=10'h3b0 && io_port<=10'h3bf) ||
        (!OPTION_ROM && io_port>=10'h320 && io_port<=10'h323) ||
        (OPTION_ROM && ((io_port>=10'h324 && io_port<=10'h32f) || (io_port>=10'h210 && io_port<=10'h217))) || io_port==10'h201;
    wire video_io=byte_address[9:4]==6'h3d;
    assign state_probe=state;
    assign idle=(state==IDLE || state==END) && !(early_candidate && have_address && !buffered_read);
    assign ready=reply && video_delay==0 && !abort && !cold_reset;
    assign v_valid=state==VREQ && !abort && !cold_reset;
    assign v_write=write_cycle;assign v_address=byte_address;assign v_wdata=byte_data;
    assign v_rsp_ready=state==VWAIT && !cold_reset;
    assign io_write=state==IOPULSE && write_cycle && !abort && !cold_reset;
    assign io_read=state==IOPULSE && !write_cycle && !abort && !cold_reset;
    assign io_address=byte_address[15:0];assign io_wdata=byte_data;
    assign m_valid=(state==MREQ || early_start) && !abort && !cold_reset;
    assign m_write=early_start ? 1'b0:write_cycle;
    // EMS pages are physical bytes 400000h..5FFFFFh; the mapping is frozen before the request.
    assign m_address=early_start ? {5'b0,latched_address[19:2]}:ems_cycle ? {4'b0010,ems_page,byte_address[13:2]}:{5'b0,mapped_address[19:2]};
    assign m_wdata=(early_start || early_inflight) ? 32'b0:packed_cycle ? {2{data}}:{4{byte_data}};
    assign m_be=early_start ? 4'b1111:READ_BUFFER && !write_cycle ? 4'b1111 : packed_cycle ? (4'b0011<<byte_address[1:0]):(4'b0001<<byte_address[1:0]);
    assign m_rsp_ready=state==MWAIT && !cold_reset;
    assign x_valid=state==XREQ && !abort && !cold_reset;
    assign x_write=write_cycle;assign x_address=byte_address[15:0];assign x_wdata=byte_data;
    assign x_rsp_ready=state==XWAIT && !cold_reset;
    assign a_valid=state==AREQ && !abort && !cold_reset;
    assign a_rsp_ready=state==AWAIT && !cold_reset;
    assign inta_end=state==END && inta_cycle && command==0;
    task automatic finish_byte(input [7:0] value,input error);
        reg [1:0] rest;
        begin
            rest=remaining & ~(2'b01<<lane);remaining<=rest;
            if(!write_cycle)ad_in[lane*8 +:8]<=value;
            if(error)begin fault<=1;fault_address<=byte_address;end
            bytes_completed<=bytes_completed+1'b1;
            if(rest!=0)begin lane<=rest[0]?1'b0:1'b1;state<=DECODE;end
            else begin reply<=1;state<=END;cycles_completed<=cycles_completed+1'b1;end
        end
    endtask
    always @(posedge clk) begin
        if(cold_reset)begin
            state<=IDLE;last_ale<=0;have_address<=0;reply<=0;ad_in<=16'hffff;
            latched_address<=0;latched_lanes<=0;base<=0;remaining<=0;lane<=0;
            write_cycle<=0;io_cycle<=0;inta_cycle<=0;data<=0;fault<=0;fault_address<=0;
            cycles_completed<=0;bytes_completed<=0;io_pulses<=0;ems_cycle<=0;ems_page<=0;packed_cycle<=0;buffered_read<=0;video_delay<=0;early_candidate<=0;early_code<=0;early_inflight<=0;early_cancelled<=0;
        end else begin
            last_ale<=ale;
            if(abort)fault<=0; // a reset of the machine clears the notice
            if(video_delay!=0)video_delay<=video_delay-1'b1;
            if(ale && !last_ale)begin
                latched_address<={a_out,ad_out};latched_lanes<={!bhe_n,!ad_out[0]};
                have_address<=1;reply<=0;buffered_read<=0;
                early_candidate<=READ_BUFFER && PACK_SYSTEM_WORDS &&
                    (pin_address<20'h80000 || (ram_640 && pin_address<20'ha0000)) &&
                    (bus_status==4 || bus_status==5);
                early_code<=bus_status==4;
                video_delay<=!video_fast && pin_address>=20'hb8000 && pin_address<=20'hbbfff && (bus_status==4 || bus_status==5 || bus_status==6) ? VIDEO_MIN_SERVICE:0;
            end
            if(abort)begin
                reply<=0;early_candidate<=0;
                if(early_inflight)early_cancelled<=1;
            end
            case(state)
                IDLE:if(abort)have_address<=0;
                    else if(command!=0)begin
                        if(command==5)begin
                            base<=0;remaining<=1;lane<=0;write_cycle<=0;io_cycle<=0;inta_cycle<=1;
                            ad_in<=16'hffff;state<=AREQ;have_address<=0;
                        end else if(!have_address)begin
                            fault<=1;fault_address<=latched_address;ad_in<=16'hffff;reply<=1;state<=END;
                        end else if(buffered_read && command==1)begin
                            inta_cycle<=0;remaining<=0;have_address<=0;state<=END;
                            bytes_completed<=bytes_completed+{31'b0,latched_lanes[0]}+{31'b0,latched_lanes[1]};
                            cycles_completed<=cycles_completed+1'b1;
                        end else begin
                            inta_cycle<=0;base<=latched_address & 20'hffffe;remaining<=latched_lanes;
                            lane<=latched_lanes[0]?1'b0:1'b1;data<=ad_out;
                            write_cycle<=command==3 || command==4;io_cycle<=command==2 || command==4;
                            ad_in<=16'hffff;state<=DECODE;have_address<=0;
                        end
                    end
                DECODE:begin ems_cycle<=0;packed_cycle<=0;if(abort)state<=END;
                    else if(io_cycle)begin
                        if(OPEN_EXPANSION && absent_io)finish_byte(8'hff,1'b0);
                        else state<=video_io?IOPULSE:XREQ;
                    end
                    else if(ems_memory)begin
                        if(selected_ems_page[7])finish_byte(8'hff,1'b0);
                        else begin ems_cycle<=1;ems_page<=selected_ems_page[6:0];state<=MREQ;end
                    end
                    else if(OPEN_EXPANSION && ((!ram_640 && byte_address>=20'h80000 && byte_address<=20'h9ffff) || (byte_address>=20'hc0000 && byte_address<20'hf0000 && !option_rom) || (byte_address>=20'hb0000 && byte_address<=20'hb0fff)))finish_byte(8'hff,1'b0);
                    else if(video_memory)state<=VREQ;
                    else if(system_memory && !(write_cycle && readonly_memory))begin packed_cycle<=local_word;state<=MREQ;end
                    else finish_byte(8'hff,1'b1);end
                VREQ:if(abort)state<=END;else if(v_ready)state<=VWAIT;
                VWAIT:if(v_rsp_valid)begin if(abort)state<=END;else finish_byte(v_rdata,v_error);end
                MREQ:if(abort)begin state<=END;early_inflight<=0;early_cancelled<=0;end
                    else if(m_ready)state<=MWAIT;
                MWAIT:if(m_rsp_valid)begin
                    if(early_inflight)begin
                        early_inflight<=0;early_cancelled<=0;
                        if(abort || early_cancelled)begin
                            state<=END;reply<=0;have_address<=0;buffered_read<=0;
                        end else begin
                            ad_in<={latched_lanes[1] ? early_pair[15:8]:8'hff,
                                    latched_lanes[0] ? early_pair[7:0]:8'hff};
                            reply<=1;
                            if(command==1)begin
                                state<=END;remaining<=0;have_address<=0;
                                cycles_completed<=cycles_completed+1'b1;
                                bytes_completed<=bytes_completed+{31'b0,latched_lanes[0]}+{31'b0,latched_lanes[1]};
                            end else begin
                                // Keep READY/data until the physical command;
                                // the normal buffered-read path commits once.
                                state<=IDLE;have_address<=1;buffered_read<=1;
                            end
                        end
                    end else if(abort)state<=END;
                    else if(packed_cycle)begin
                        if(!write_cycle)ad_in<=m_rdata[byte_address[1]*16 +:16];
                        remaining<=0;bytes_completed<=bytes_completed+32'd2;
                        reply<=1;state<=END;cycles_completed<=cycles_completed+1'b1;
                    end else finish_byte(m_rdata[byte_address[1:0]*8 +:8],1'b0);
                end
                IOPULSE:if(abort)state<=END;
                    else begin
                        io_pulses<=io_pulses+1'b1;
                        if(write_cycle || io_read_valid)finish_byte(io_rdata,1'b0);
                        else state<=XREQ; // explicit unowned-read policy lives in the external IO responder
                    end
                XREQ:if(abort)state<=END;else if(x_ready)state<=XWAIT;
                XWAIT:if(x_rsp_valid)begin if(abort)state<=END;else finish_byte(x_rdata,x_error);end
                AREQ:if(abort)state<=END;else if(a_ready)state<=AWAIT;
                AWAIT:if(a_rsp_valid)begin if(abort)state<=END;else finish_byte(a_rdata,a_error);end
                END:if(command==0)begin state<=IDLE;reply<=0;end
                default:state<=IDLE;
            endcase
            if(early_start)begin
                early_candidate<=0;early_inflight<=1;early_cancelled<=0;
                base<=latched_address & 20'hffffe;remaining<=latched_lanes;
                lane<=latched_lanes[0]?1'b0:1'b1;
                write_cycle<=0;io_cycle<=0;inta_cycle<=0;
                ems_cycle<=0;packed_cycle<=latched_lanes==2'b11;
                ad_in<=16'hffff;state<=m_ready ? MWAIT:MREQ;
            end
            // Lookup starts at physical ALE, before the 8288 read command.
            // A hit may therefore satisfy READY in the normal four-T cycle.
            if(READ_BUFFER && cache_response && cache_hit && have_address && state==IDLE && !ale_edge && !abort)begin
                buffered_read<=1;reply<=1;
                ad_in<={latched_lanes[1] ? cache_pair[15:8]:8'hff,latched_lanes[0] ? cache_pair[7:0]:8'hff};
            end
        end
    end
`ifndef SYNTHESIS
    always @(posedge clk)if(!cold_reset)begin
        if(unsigned'(!mrdc_n)+unsigned'(!mwtc_n)+unsigned'(!iorc_n)+unsigned'(!iowc_n)+unsigned'(!inta_n)>1)
            $fatal(1,"overlapping CPU physical commands");
        if(ale && !last_ale && state!=IDLE && state!=END)$fatal(1,"ALE while previous CPU transaction pending");
    end
`endif
endmodule
