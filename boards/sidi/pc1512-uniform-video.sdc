# SPDX-License-Identifier: GPL-3.0-or-later
# Both line rates leave from the pixel clock registers of the line buffer. A
# virtual reference at the pixel rate constrains the ports with a 2ns
# external allowance.
set pixel [get_clocks {*|video_pll|auto_generated|pll1|clk[0]}]
if {[get_collection_size $pixel]!=1} {error "Pixel PLL clock missing"}
create_clock -name video_vga_reference -period 34.920635
set video_ports [get_ports {VGA_R[*] VGA_G[*] VGA_B[*] VGA_HS VGA_VS}]
set_output_delay -clock video_vga_reference -max 2.0 $video_ports
set_output_delay -clock video_vga_reference -min 0.0 $video_ports
derive_clock_uncertainty
# Gray ownership flight/skew bounds, not blanket asynchronous clock groups.
foreach {source destination bound} {wr_gray wr_meta 18.0 rd_gray rd_meta 30.0} {
 set src [get_registers "*video_output|$source\[*\]"]
 set dst [get_registers "*video_output|$destination\[*\]"]
 if {[get_collection_size $src]!=3 || [get_collection_size $dst]!=3} {error "Video Gray endpoints missing"}
 set_max_delay $bound -from $src -to $dst
 set_min_delay 0.0 -from $src -to $dst
 set_max_skew 8.0 -from $src -to $dst
}
# Descriptor bits are held from publication until the reader releases a bank.
# Gray publication takes >=two pixel periods before descriptor use; 60ns is
# less than that interval. Only reader registers are covered by this bundle.
set tags [get_registers {*video_output|tags[*]}]
set consumers [get_registers {*video_output|rd_binary[*] *video_output|rd_gray[*] *video_output|skip_pending *video_output|reading *video_output|last_source_vs *video_output|vs_lines[*] *video_output|vs_q}]
if {[get_collection_size $tags]!=4 || [get_collection_size $consumers]<8} {error "Video descriptor bundle missing"}
set_max_delay 60.0 -from $tags -to $consumers
set_min_delay 0.0 -from $tags -to $consumers
# Asynchronous assertion, local two-stage release in each video domain.
set vp [get_registers {*video_output|write_reset_pipe[*] *video_output|read_reset_pipe[*]}]
set pl [get_pins {*|video_pll|auto_generated|pll1|locked}]
if {[get_collection_size $vp]!=4 || [get_collection_size $pl]!=1} {error "Video reset synchronizers missing"}
set_false_path -from $release_regs -to $vp
set_false_path -from $pl -to $vp
# The line-rate and sync-form requests are quasi-static menu settings; each
# enters the pixel domain through two registers.
set modes [get_registers {*video_output|single_meta *video_output|composite_meta}]
if {[get_collection_size $modes]!=2} {error "Video mode synchronizers missing"}
set_false_path -to $modes
