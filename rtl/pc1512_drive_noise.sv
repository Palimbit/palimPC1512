// SPDX-License-Identifier: GPL-3.0-or-later
// Drive sounds: the palimDriveSound player and its recordings.
module pc1512_drive_noise(
 input wire clk,reset,enabled,floppy_motor,floppy_step,hd_seek,
 input wire [1:0] floppy_volume,hd_volume,
 // Drives A (bit 0) and B (bit 1): motor on, head step, 3.5-inch drive.
 input wire [1:0] drive_motor,drive_step,drive_35,
 output wire signed [10:0] sample_out
);
 palim_drive_sound_pcm #(.SET_525(1),.SET_35(1)) player(.*);
endmodule
