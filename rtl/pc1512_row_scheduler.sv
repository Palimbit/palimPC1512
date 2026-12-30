// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// Sliding logical windows, not recovered 40041 physical rows. Never gates dots.
module pc1512_row_scheduler(
    input wire clk,reset,reconfigure,initialized,dot_ce,unit_start,last_unit,graphics,
    input wire [9:0] hpos,input wire [8:0] vpos,
    input wire [13:0] word_address,next_unit_address,line_end_address,next_line_address,
    output wire prepare_valid,input wire prepare_ready,output wire [22:0] prepare_base,
    input wire prepared,capture_ready,output wire capture_valid,output reg cancel,
    output wire [13:0] scan_address,
    output reg deadline_missed,output reg started,output wire deadline_event
);
    reg issued,preloading,cut_pending,blank_done;
    reg [13:0] target,current_window,preload_address,cut_window,cut_read;
    function [13:0] advance(input [13:0] a,input g);
        advance=g ? {a[13],a[12:0]+13'd64} : {2'b0,a[11:0]+12'd64};
    endfunction
    function contains(input [13:0] a,input [13:0] base,input g);
        reg [12:0] d;begin
            d=g ? a[12:0]-base[12:0] : {1'b0,a[11:0]-base[11:0]};
            contains=(g ? a[13]==base[13] : a[13:12]==base[13:12]) && d<64;
        end
    endfunction
    wire area=hpos<640 && vpos<200;
    wire [13:0] sequential_window=advance(current_window,graphics);
    wire [13:0] normal_plan=contains(line_end_address,current_window,graphics) ? next_line_address : sequential_window;
    wire [13:0] plan=!started ? next_line_address : preloading ?
        (area ? normal_plan : sequential_window) : !area ? next_line_address :
        contains(word_address,current_window,graphics) ? normal_plan :
        issued && contains(next_unit_address,target,graphics) ? target :
        contains(next_unit_address,sequential_window,graphics) ? sequential_window : word_address;
    wire replan=issued && !cut_pending && !preloading && target!=plan;
    assign prepare_valid=initialized && !issued && !reset && !cut_pending;
    assign prepare_base=23'h80000+{9'b0,plan};
    assign capture_valid=cut_pending && issued && target==cut_window && !reset;
    assign scan_address=preloading ? preload_address : word_address;
    assign deadline_event=!reset && !reconfigure && started && (
        (dot_ce && hpos==896 && !blank_done && !cut_pending) ||
        (dot_ce && unit_start && !last_unit && !contains(next_unit_address,current_window,graphics) &&
            !(issued && contains(next_unit_address,target,graphics))) ||
        (cut_pending && !(capture_valid && capture_ready)));
    always @(posedge clk) begin
        if(reset) begin
            issued<=0;preloading<=0;cut_pending<=0;blank_done<=0;target<=0;current_window<=0;
            preload_address<=0;cut_window<=0;cut_read<=0;deadline_missed<=0;started<=0;cancel<=0;
        end else if(reconfigure) begin
            // Restart planning, not the beam or sticky deadline history.
            issued<=0;preloading<=0;cut_pending<=0;blank_done<=0;started<=0;cancel<=0;
        end else begin
            cancel<=0;cut_pending<=0;
            if(replan && !cancel) cancel<=1;
            if(hpos<640) blank_done<=0;
            if(cancel) issued<=0;
            if(prepare_valid && prepare_ready) begin issued<=1;target<=plan;end
            // A programmed start can change after the blanking capture. The
            // first dot of a line ends that hint even if its address is stale;
            // otherwise it could mask real demand and suppress replanning forever.
            if(preloading && dot_ce && (unit_start || hpos==0) &&
                (word_address==preload_address || hpos==0)) preloading<=0;
            if(!blank_done && !cut_pending && issued && prepared && hpos>=640 && target==next_line_address) begin
                cut_pending<=1;cut_window<=target;cut_read<=next_line_address;
            end
            if(started && dot_ce && hpos==896 && !blank_done && !cut_pending) deadline_missed<=1;
            if(started && dot_ce && unit_start && !last_unit && !contains(next_unit_address,current_window,graphics)) begin
                if(issued && contains(next_unit_address,target,graphics)) begin
                    cut_pending<=1;cut_window<=target;cut_read<=next_unit_address;
                end else deadline_missed<=1;
            end
            if(cut_pending) begin
                if(capture_valid && capture_ready) begin
                    issued<=0;started<=1;preloading<=1;preload_address<=cut_read;current_window<=cut_window;
                    if(hpos>=640) blank_done<=1;
                end else deadline_missed<=1;
            end
        end
    end
endmodule
