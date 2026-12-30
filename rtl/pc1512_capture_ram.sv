// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// 128x32, synchronous read, four independently writable bytes.
// Cyclone IV byte-enable granularity is nine bits in x36 mode. Padding is
// explicit so the snapshot does not silently expand to thousands of FFs.
module pc1512_capture_ram(
    input wire clk,write_enable,input wire [6:0] write_address,read_address,
    input wire [31:0] write_data,input wire [3:0] byte_enable,
    output wire [31:0] read_data
);
`ifdef PC1512_ALTERA_CAPTURE_RAM
    /* verilator lint_off UNUSEDSIGNAL */ wire [35:0] padded_out; /* verilator lint_on UNUSEDSIGNAL */
    wire [35:0] padded_in={1'b0,write_data[31:24],1'b0,write_data[23:16],
                          1'b0,write_data[15:8],1'b0,write_data[7:0]};
    altsyncram #(
        .operation_mode("DUAL_PORT"),.intended_device_family("Cyclone IV E"),
        .ram_block_type("M9K"),.width_a(36),.widthad_a(7),.numwords_a(128),
        .width_b(36),.widthad_b(7),.numwords_b(128),.width_byteena_a(4),.byte_size(9),
        .address_reg_b("CLOCK0"),.outdata_reg_b("UNREGISTERED"),
        .read_during_write_mode_mixed_ports("DONT_CARE"),
        .power_up_uninitialized("TRUE"),.lpm_type("altsyncram")
    ) ram(
        .clock0(clk),.clocken0(1'b1),.aclr0(1'b0),
        .address_a(write_address),.address_b(read_address),
        .data_a(padded_in),.wren_a(write_enable),.byteena_a(byte_enable),
        .rden_b(1'b1),.q_b(padded_out)
    );
    assign read_data={padded_out[34:27],padded_out[25:18],padded_out[16:9],padded_out[7:0]};
`else
    // Portable functional model of the vendor RAM port contract. No reset or
    // collision bypass: the caller must keep read/write banks distinct.
    reg [31:0] image[0:127];reg [31:0] q;integer b;
    assign read_data=q;
    always @(posedge clk) begin
        q<=image[read_address];
        for(b=0;b<4;b=b+1) if(write_enable && byte_enable[b])
            image[write_address][b*8+:8]<=write_data[b*8+:8];
    end
`endif
endmodule
