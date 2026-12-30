# Accepted SAM7S MISO exception

Accepted by the owner on 13 November 2026. The RTL/protocol/edges and 24 MHz SPI are unchanged.
[SAM7S 6175M](https://ww1.microchip.com/downloads/en/DeviceDoc/doc6175.pdf),
section 37.10.1, figure 37-5 and table 37-22, specifies same-falling-edge MISO
capture, setup 26.5 ns + tMCK/2 = 36.916667 ns and hold 0 ns in the 3.3 V domain.
[MiST spi.c](https://github.com/mist-devel/mist-firmware/blob/96a5bf2d551d2dec14057cc45f592be8e6a76dd9/hw/AT91SAM/spi.c)
supplies the reference CPOL1/NCPHA0/divisor2 at MCK 48 MHz. It is a source
reference, not firmware executed by this preparation.

An assumed 0.6 ns PCB allowance plus retained 0.020 ns uncertainty yields the
conservative 4.130 ns informational FPGA response budget. It is not a measured
board flight time. The fitted IOE/direct-SCK sums at acceptance were
5.495/4.962/3.132 ns in slow 85C/slow 0C/fast 0C, and the signed SAM7S
margins -1.365/-0.832/+0.998 ns.

The accepted fixed ceiling is 5.600 ns including source-clock insertion. Own
setup slack was +0.085/+0.618/+2.448 ns; hold is positive. The strict gate also
requires IOE placement, direct falling-edge SCK, all other timing/skew and zero
unconstrained paths. There is no SPI_DO false-path or clock-group exclusion.
The output-enable limit stays 15 ns with an output max delay of 0.

Inherited full-core negative: disabling only FAST_OUTPUT_REGISTER moves TX to
fabric and produces 6.631/6.051/3.608 ns; it is rejected without RBF. A separate
MOSI setup violation is also rejected. Earlier logic/DDIO/premultiplexing
experiments did not close the SAM7S budget; no such TX variant is adopted.
Prior observed MiST-style operation motivates acceptance but does not prove
worst-case silicon compatibility. A predictive PLL is unsuitable for stoppable
SCK, and a half-cycle advance would alter prior-bit hold.

The machine-readable accepted policy is verification/sidi-spi-exception.json.
`TIMING_PASSED=1` means all checks under that policy pass. It explicitly records
`SAM7S_WORST_CASE_CLOSED=0`; no worst-case SAM7S guarantee or new board test is
claimed. ARM firmware, speed and pin assignments are unchanged.
