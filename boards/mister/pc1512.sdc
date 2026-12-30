# SPDX-License-Identifier: GPL-3.0-or-later
# Native core constraints, in addition to the unmodified MiSTer sys_top.sdc.
# Service 48 MHz, EFI 24 MHz, CPU 8 MHz. Keep all native related-clock paths timed.
set service [get_clocks {emu|pll|pll_inst|altera_pll_i|*[0].*|divclk}]
if {[get_collection_size $service]!=1} {error "Native48MHz clock not unique"}
create_generated_clock -name pc1512_efi -source [get_pins -compatibility_mode {emu|pll|pll_inst|altera_pll_i|*[0].*|divclk}] -divide_by 2 [get_registers {*|service|managed|core|efi}]
create_generated_clock -name pc1512_cpu -source [get_registers {*|service|managed|core|efi}] -edges {1 3 7} [get_registers {*|service|managed|core|processor|frontend|clock_generator|cpu_clk}]
set forwarded [get_pins -compatibility_mode {emu|pll|pll_inst|altera_pll_i|*[1].*|divclk}]
if {[get_collection_size $forwarded]!=1} {error "Forwarded SDRAM clock missing"}
create_generated_clock -name pc1512_sdram_pin -source $forwarded -divide_by 1 [get_ports SDRAM_CLK]
# CL2 at 48 MHz; conservative -75 SDRAM plus PCB allowance. Sparse chip0 map
# is shared across standard 32/64/128 MiB module geometry, not full RAM capacity.
set_input_delay -clock pc1512_sdram_pin -max 6.6 [get_ports {SDRAM_DQ[*]}]
set_input_delay -clock pc1512_sdram_pin -min 1.8 [get_ports {SDRAM_DQ[*]}]
set_output_delay -clock pc1512_sdram_pin -max 2.0 [get_ports {SDRAM_A[*] SDRAM_BA[*] SDRAM_nCS SDRAM_nRAS SDRAM_nCAS SDRAM_nWE SDRAM_CKE SDRAM_DQML SDRAM_DQMH SDRAM_DQ[*]}]
set_output_delay -clock pc1512_sdram_pin -min -1.3 [get_ports {SDRAM_A[*] SDRAM_BA[*] SDRAM_nCS SDRAM_nRAS SDRAM_nCAS SDRAM_nWE SDRAM_CKE SDRAM_DQML SDRAM_DQMH SDRAM_DQ[*]}]
# Only first metastability stages of asynchronous framework/user controls.
foreach name {{*|reset_sync[0]} {*|focus_sync[0]} {{*|service|managed|core|uart|pin_meta[0]} {*|service|managed|core|uart|peripheral|pin_meta[0]}}} {
 set regs [get_registers $name]
 if {[get_collection_size $regs]!=1} {error "Native synchronizer missing: $name"}
 set_false_path -to $regs
}
set lock [get_pins -compatibility_mode {emu|pll|pll_inst|altera_pll_i|general[0].gpll~FRACTIONAL_PLL|lock}]
set release [get_registers {*|release_pipe[*]}]
if {[get_collection_size $lock]!=1 || [get_collection_size $release]!=3} {error "Native PLL/reset release endpoints missing"}
set_false_path -from $lock -to $release
# Include the EFI/CPU clocks just created, after the framework's base pass.
derive_clock_uncertainty

# The memory domain is related to service. Only asynchronous reset release is excluded.
set memory_resets [get_registers {*|engine|memory_reset_pipe[*]}]
if {[get_collection_size $memory_resets] != 2} {error "Memory reset pipe missing"}
set_false_path -from $release -to $memory_resets

# Video pixel clock (CLK_VIDEO), second PLL. It must be in the framework's
# group of core PLL clocks, which is exclusive with the HDMI and other clocks.
set pixel [get_clocks {emu|video_clock|pll|pll_inst|altera_pll_i|*[0].*|divclk}]
if {[get_collection_size $pixel]!=1} {error "Pixel clock missing"}
if {[get_collection_size [get_clocks {*|pll|pll_inst|altera_pll_i|*[*].*|divclk}]]!=4} {error "Pixel clock outside the core PLL clock group"}
# Line buffer between the service and pixel clocks: Gray ownership flight and
# skew bounds, not blanket asynchronous clock groups.
foreach {source destination bound} {wr_gray wr_meta 18.0 rd_gray rd_meta 30.0} {
 set src [get_registers "*analog|line_buffer|$source\[*\]"]
 set dst [get_registers "*analog|line_buffer|$destination\[*\]"]
 # The fitter may duplicate a register; its copies are constrained the same.
 if {[get_collection_size $src]<3 || [get_collection_size $dst]<3} {error "Video Gray endpoints missing"}
 set_max_delay $bound -from $src -to $dst
 set_min_delay 0.0 -from $src -to $dst
 set_max_skew 8.0 -from $src -to $dst
}
# Descriptor bits are held from publication until the reader releases a bank.
set tags [get_registers {*analog|line_buffer|tags[*]}]
set consumers [get_registers {*analog|line_buffer|rd_binary[*] *analog|line_buffer|rd_gray[*] *analog|line_buffer|skip_pending *analog|line_buffer|reading *analog|line_buffer|last_source_vs *analog|line_buffer|vs_lines[*] *analog|line_buffer|vs_q}]
if {[get_collection_size $tags]<4 || [get_collection_size $consumers]<8} {error "Video descriptor bundle missing"}
set_max_delay 60.0 -from $tags -to $consumers
set_min_delay 0.0 -from $tags -to $consumers
# Asynchronous reset assertion, local two-stage release in each video domain;
# the line-rate request enters the pixel domain through two registers.
set vp [get_registers {*analog|line_buffer|write_reset_pipe[*] *analog|line_buffer|read_reset_pipe[*]}]
set pl [get_pins -compatibility_mode {emu|video_clock|pll|pll_inst|altera_pll_i|general[0].gpll~FRACTIONAL_PLL|lock}]
set sm [get_registers {*analog|line_buffer|single_meta}]
if {[get_collection_size $vp]!=4 || [get_collection_size $pl]!=1 || [get_collection_size $sm]!=1} {error "Video synchronizers missing"}
set_false_path -from $release -to $vp
set_false_path -from $pl -to $vp
set_false_path -to $sm
# The framework (outside emu, and the video_calc counters in hps_io) moves
# quasi-static settings and video measurements between clk_sys and CLK_VIDEO
# through its own synchronisers. CLK_VIDEO here is a second PLL with no integer
# relation to clk_sys, so cut only those framework crossings; every crossing
# inside the core stays bounded by the constraints above.
set framework [remove_from_collection [get_keepers *] [get_keepers {emu|*}]]
set video_calc [get_keepers {emu|hps_io|video_calc|*}]
set pixel_pin [get_pins -compatibility_mode {emu|video_clock|pll|pll_inst|altera_pll_i|*[0].*|divclk}]
if {[get_collection_size $pixel_pin]!=1} {error "Pixel clock pin missing"}
set pixel_keepers [get_fanouts $pixel_pin]
set pixel_framework [remove_from_collection $pixel_keepers [remove_from_collection [get_keepers {emu|*}] $video_calc]]
if {[get_collection_size $pixel_framework]<100} {error "Framework video registers missing"}
set_false_path -from $service -to $pixel_framework
set_false_path -from $pixel_framework -to $service
set_false_path -from $pixel -to [remove_from_collection $framework $pixel_keepers]

# Sound Blaster DSP microcontroller (pc1512_mister_sound_blaster, MiSTer only).
# sb_card_mcu advances JT8051, its internal RAM, the MOVX read register and
# the program memory read only on its 12 MHz enable, which at 48 MHz is
# every fourth clock.
# The bus side, the mailboxes and the image load stay single-cycle.
set sb_dsp {*|pc1512_mister_sound_blaster:blaster|sb_card_mcu:dsp|}
set sb_mcu [get_registers -nowarn [list "${sb_dsp}jt8051:cpu|*" "${sb_dsp}sb_mcu_iram:memory|storage*" "${sb_dsp}sb_mcu_iram:memory|q*" "${sb_dsp}xread_q*"]]
set sb_rom [get_registers -nowarn {*|pc1512_mister_sound_blaster:blaster|sb_firmware_store:firmware|altsyncram:*}]
if {[get_collection_size $sb_mcu]==0 || [get_collection_size $sb_rom]==0} {error "Sound Blaster DSP registers missing"}
set_multicycle_path -setup -from $sb_mcu -to $sb_mcu 4
set_multicycle_path -hold -from $sb_mcu -to $sb_mcu 3
set_multicycle_path -setup -from $sb_mcu -to $sb_rom 4
set_multicycle_path -hold -from $sb_mcu -to $sb_rom 3
set_multicycle_path -setup -from $sb_rom -to $sb_mcu 4
set_multicycle_path -hold -from $sb_rom -to $sb_mcu 3
