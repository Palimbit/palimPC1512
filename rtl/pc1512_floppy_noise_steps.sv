// SPDX-License-Identifier: GPL-3.0-or-later
// Audio-only observer; does not feed controller timing, IRQ, DMA or READY.
module pc1512_floppy_noise_steps(
 input wire clk,reset,us_tick,
 input wire [1:0] seeking,started,
 input wire [3:0] srt,
 output wire step_event,
 output wire [1:0] step_events
);
 // The PC1512 runs its floppy controller at 250 kbit/s.
 palim_fdc765_step_events observer(.*,.rate_500(1'b0));
endmodule
