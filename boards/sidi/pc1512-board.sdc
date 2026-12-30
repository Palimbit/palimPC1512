# SPDX-License-Identifier: GPL-3.0-or-later
# SiDi board clocks and I/O constraints.
create_clock -name osc27 -period 37.037037 [get_ports CLOCK_27]
create_clock -name spi -period 41.666667 [get_ports SPI_SCK]
derive_pll_clocks
set service [get_clocks {*|altpll_component|auto_generated|pll1|clk[0]}]
if {[get_collection_size $service] != 1} {error "Service PLL clock not unique"}
create_generated_clock -name efi -source [get_pins {pll|altpll_component|auto_generated|pll1|clk[0]}] -divide_by 2 [get_registers {system|managed|core|efi}]
create_generated_clock -name cpu -source [get_registers {system|managed|core|efi}] -edges {1 3 7} [get_registers {system|managed|core|processor|frontend|clock_generator|cpu_clk}]
derive_clock_uncertainty
set forward_pin [get_pins {pll|altpll_component|auto_generated|pll1|clk[1]}]
if {[get_collection_size $forward_pin] != 1} {error "Forwarded PLL clock not found"}
create_generated_clock -name sdram_pin -source $forward_pin -divide_by 1 [get_ports SDRAM_CLK]
# MT48LC16M16A2-75 at CL2, plus a PCB allowance.
set_input_delay -clock sdram_pin -max 6.6 [get_ports {SDRAM_DQ[*]}]
set_input_delay -clock sdram_pin -min 1.8 [get_ports {SDRAM_DQ[*]}]
set_output_delay -clock sdram_pin -max 2.0 [get_ports {SDRAM_A[*] SDRAM_BA[*] SDRAM_nCS SDRAM_nRAS SDRAM_nCAS SDRAM_nWE SDRAM_CKE SDRAM_DQML SDRAM_DQMH SDRAM_DQ[*]}]
set_output_delay -clock sdram_pin -min -1.3 [get_ports {SDRAM_A[*] SDRAM_BA[*] SDRAM_nCS SDRAM_nRAS SDRAM_nCAS SDRAM_nWE SDRAM_CKE SDRAM_DQML SDRAM_DQMH SDRAM_DQ[*]}]
set_output_delay -clock $service -max 2.0 [get_ports {LED AUDIO_L AUDIO_R}]
set_output_delay -clock $service -min 0.0 [get_ports {LED AUDIO_L AUDIO_R}]
# AT91SAM7S, doc6175 table 37-22. 48 MHz MCK / 2 SPI, CPOL=1, NCPHA=0.
# MOSI falling launch: 2 ns +0.5 ns relative PCB flight allowance.
set_input_delay -clock spi -clock_fall -max 2.5 [get_ports SPI_DI]
set_input_delay -clock spi -clock_fall -min -0.5 [get_ports SPI_DI]
# Accepted exception: SAM7S SPI3 worst-case setup is informational only.
# See docs/sidi-spi-miso-exception.md and verification/sidi-spi-exception.json.
# This is a measured FPGA regression limit, NOT SAM7S worst-case closure.
set SPI_MISO_EXCEPTION_ID pc1512-sam7s-miso-20261113
set SPI_MISO_PIN_LIMIT_NS 5.600
set SAM7S_MISO_INFO_BUDGET_NS 4.130
set spi_tx_reg [get_registers {*|manager|spi|tx_bit}]
if {[get_collection_size $spi_tx_reg] != 1} {error "MISO transmitter not unique"}
set_output_delay -clock spi -clock_fall -max 0.0 [get_ports SPI_DO]
set_output_delay -clock spi -clock_fall -min 0.0 [get_ports SPI_DO]
# Source clock insertion remains INCLUDED in this register-to-port check.
set_max_delay $SPI_MISO_PIN_LIMIT_NS -from $spi_tx_reg -to [get_ports SPI_DO]
# Output-enable is a frame qualifier, not serial data. Firmware guarantees
# 83 ns CS-to-first-clock. Require enable within 15 ns, leaving >=68 ns lead;
# the external max output delay is zero.
set_max_delay 15.0 -from [get_ports {SPI_SS2 SPI_SS3 CONF_DATA0}] -to [get_ports SPI_DO]
set_min_delay 0.0 -from [get_ports {SPI_SS2 SPI_SS3 CONF_DATA0}] -to [get_ports SPI_DO]
# CS frame recovery model is stricter than the firmware's 4 MCK DLYBS (~83 ns).
set_input_delay -clock spi -max 2.0 [get_ports {SPI_SS2 SPI_SS3 CONF_DATA0}]
set_input_delay -clock spi -min 0.0 [get_ports {SPI_SS2 SPI_SS3 CONF_DATA0}]
# Serial asynchronous pin: all UART state machines synchronize the input.
set_input_delay -clock $service -max 0.0 [get_ports UART_RXD]
set_input_delay -clock $service -min 0.0 [get_ports UART_RXD]
set_output_delay -clock $service -max 2.0 [get_ports UART_TXD]
set_output_delay -clock $service -min 0.0 [get_ports UART_TXD]
set lock_pin [get_pins {pll|altpll_component|auto_generated|pll1|locked}]
set release_regs [get_registers {*release_pipe*}]
if {[get_collection_size $lock_pin] != 1 || [get_collection_size $release_regs] != 3} {error "Reset synchronizer not found"}
set_false_path -from $lock_pin -to $release_regs
# Single-bit CDC qualifiers: false only to first synchronizer stages.
foreach name {read_meta write_meta overflow_meta selected_meta} {
 set regs [get_registers "*|manager|spi|$name"]
 if {[get_collection_size $regs] != 1} {error "SPI synchronizer $name not found"}
 set_false_path -to $regs
}
# Gray buses have explicit flight/skew bounds; do not mask them by clock groups.
foreach {source destination bound} {rd_gray rd_meta 20.0 wr_gray wr_meta 40.0} {
 set src [get_registers "*|manager|spi|$source\[*\]"]
 set dst [get_registers "*|manager|spi|$destination\[*\]"]
 if {[get_collection_size $src] != 6 || [get_collection_size $dst] != 6} {error "Gray CDC endpoints missing"}
 set_max_delay $bound -from $src -to $dst
 set_min_delay 0.0 -from $src -to $dst
 set_max_skew 10.0 -from $src -to $dst
}
# LBA is held until the native ARM completes its single pending request.
set lba_src [get_registers {*|manager|cache_lba[*]}]
set lba_dst [get_registers {*|manager|spi|request_lba[*]}]
if {[get_collection_size $lba_src] != 16 || [get_collection_size $lba_dst] != 16} {error "LBA bundle not found"}
set_max_delay 40.0 -from $lba_src -to $lba_dst
set_min_delay 0.0 -from $lba_src -to $lba_dst
# Unit tags share the same held-bundle contract as LBA; no unsynchronized retag.
set unit_src [get_registers {*|manager|cache_unit[*]}]
set unit_dst [get_registers {*|manager|spi|request_unit[*]}]
if {[get_collection_size $unit_src] != 2 || [get_collection_size $unit_dst] != 2} {error "Unit bundle not found"}
set_max_delay 40.0 -from $unit_src -to $unit_dst
set_min_delay 0.0 -from $unit_src -to $unit_dst
# Asynchronous cold assertion; SCK release uses its two-stage local reset pipe.
set spi_resets [get_registers {*|manager|spi|sck_reset_pipe[*]}]
if {[get_collection_size $spi_resets] != 2} {error "SPI reset pipe not found"}
set_false_path -from $release_regs -to $spi_resets
# Frame flops are held by CS while cold reset releases; the ARM sees no ID
# until initialized. CS recovery/removal itself remains timed above.
set frame_regs [get_registers {*|manager|spi|bit_count[*] *|manager|spi|shift[*] *|manager|spi|command[*] *|manager|spi|first *|manager|spi|byte_count[*] *|manager|spi|tx_bit}]
set_false_path -from $release_regs -to $frame_regs
# Startup enable only: initialization and reset release precede any valid ID.
set init_reg [get_registers {*|engine|source_initialized}]
if {[get_collection_size $init_reg] != 1} {error "SDRAM init endpoint missing"}
set_max_delay 15.0 -from [add_to_collection $release_regs $init_reg] -to [get_ports SPI_DO]
set_min_delay 0.0 -from [add_to_collection $release_regs $init_reg] -to [get_ports SPI_DO]
# UART RX is asynchronous; only its first metastability stage is excluded.
set uart_meta [get_registers {{*|uart|pin_meta[0]} {*|uart|peripheral|pin_meta[0]}}]
if {[get_collection_size $uart_meta] != 1} {error "UART RX synchronizer missing"}
set_false_path -from [get_ports UART_RXD] -to $uart_meta

source pc1512-uniform-video.sdc

# Related memory domain: asynchronous assertion, synchronous release reset
# pipe. Only its reset boundary is excluded, like the SCK reset pipe.
# No request, response, data or arbitration path is excluded.
set memory_resets [get_registers {*|engine|memory_reset_pipe[*]}]
if {[get_collection_size $memory_resets] != 2} {error "Memory reset pipe missing"}
set_false_path -from $release_regs -to $memory_resets
