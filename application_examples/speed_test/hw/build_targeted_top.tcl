####################################################################################
# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 SOLIDKOSMOS S.A.
#
# Builds targeted_top (get_started/hw) for the boards of the multi-board
# speed test, in the PL only, with the same sources and the same flow on
# each board.
#
# Usage (from this folder):
#   vivado -mode batch -source build_targeted_top.tcl -tclargs <board>
#   <board>: basys3, pynqz2, zuboard or te0841
#
# The files go to designs/<board>/targeted_top/: targeted_top.bit, .ebd and
# .ll (the files the speed test uploads), board.xdc, and build_info.json
# (part, clock, utilization, build time). The routed checkpoint and the
# reports go to build/<board>/: targeted_top_routed.dcp, utilization.rpt
# and timing_summary.rpt.
####################################################################################

set script_dir [file dirname [file normalize [info script]]]
set repo_root  [file normalize "$script_dir/../../.."]
set src_dir    "$repo_root/get_started/hw/sources_1/new"
set aux_dir    "$repo_root/auxiliary_components"

# board -> part, the top, the generics, the XDC, and the clock source.
array set boards [list \
    basys3  [dict create part xc7a35tcpg236-1 top targeted_top \
                 generics {g_family="7SERIES" clk_freq=100} \
                 xdc "$repo_root/get_started/hw/xdc/basys3/targeted_top.xdc" \
                 clock "100 MHz oscillator (W5)"] \
    pynqz2  [dict create part xc7z020clg400-1 top targeted_top \
                 generics {g_family="7SERIES" clk_freq=125} \
                 xdc "$script_dir/xdc/pynqz2/targeted_top.xdc" \
                 clock "125 MHz PL clock (H16)"] \
    zuboard [dict create part xczu1cg-sbva484-1-e top targeted_top_zuboard \
                 generics {} \
                 xdc "$script_dir/xdc/zuboard/targeted_top.xdc" \
                 clock "STARTUPE3 CFGMCLK (~50 MHz) -> MMCM -> 100 MHz"] \
    te0841  [dict create part xcku040-sfva784-1-i top targeted_top_te0841 \
                 generics {} \
                 xdc "$script_dir/xdc/te0841/targeted_top.xdc" \
                 clock "200 MHz LVDS oscillator U11 (R25/R26)"] \
]

if { [llength $argv] < 1 || ![info exists boards([lindex $argv 0])] } {
    puts "ERROR: usage: -tclargs <board>, board one of: [lsort [array names boards]]"
    exit 1
}
set board [lindex $argv 0]
set cfg   $boards($board)
set part  [dict get $cfg part]
set top   [dict get $cfg top]
set xdc   [dict get $cfg xdc]

# The same source list as get_started/hw/create_project.tcl.
set vhdl_files {
    adder.vhd bram_sdp_native_wrapper.vhd targeted_top.vhd bscan_adder_top.vhd
    ff_lut_top.vhd brams_top.vhd bram_readback_writeback_top.vhd
    examples_utilities_pkg.vhd heartbeat.vhd lut_memory_array.vhd
    secded_dec8b.vhd secded_enc8b.vhd single_adder.vhd sr_module.vhd
    tmr_adder.vhd vec_tmr_voter.vhd
}
set aux_files {
    bscan/bscan_interface.vhd bscan/bscan_primitive_wrapper.vhd
    bscan/bscan_user_register_io.vhd safe_clk_gen/clk_gen_wrapper.vhd
}

set out_dir  "$script_dir/designs/$board/targeted_top"
set work_dir "$script_dir/build/$board"
file mkdir $out_dir $work_dir

set t0 [clock milliseconds]
create_project -in_memory -part $part
set_property target_language VHDL [current_project]
foreach f $vhdl_files { read_vhdl "$src_dir/$f" }
foreach f $aux_files  { read_vhdl "$aux_dir/$f" }
# The board wrapper of targeted_top (ZUBoard, TE0841), if the board has one.
if { $top ne "targeted_top" } {
    read_vhdl "$script_dir/src/$top.vhd"
}
read_xdc $xdc

set generics [dict get $cfg generics]
if { [llength $generics] > 0 } {
    synth_design -top $top -part $part -generic $generics
} else {
    synth_design -top $top -part $part
}
opt_design
place_design
route_design
# The routed design, to open in Vivado (File > Checkpoint > Open) for the
# schematic and the device view.
write_checkpoint -force "$work_dir/targeted_top_routed.dcp"

report_utilization    -file "$work_dir/utilization.rpt"
report_timing_summary -file "$work_dir/timing_summary.rpt"
set wns [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]

# The .ebd comes from BITSTREAM.SEU.ESSENTIALBITS in the XDC.
write_bitstream -force -logic_location_file "$work_dir/targeted_top.bit"
set build_s [expr {([clock milliseconds] - $t0) / 1000.0}]

foreach ext {bit ebd ll} {
    if { ![file exists "$work_dir/targeted_top.$ext"] } {
        puts "ERROR: $work_dir/targeted_top.$ext was not written"
        exit 1
    }
    file copy -force "$work_dir/targeted_top.$ext" "$out_dir/targeted_top.$ext"
}
file copy -force $xdc "$out_dir/board.xdc"

# The resources the design uses, from the utilization report: "Slice LUTs"
# and "Slice Registers" (7 series), "CLB LUTs" and "CLB Registers"
# (UltraScale+). The primitive groups of the cells differ between the
# families, the report does not.
set util [report_utilization -return_string]
set luts 0; set ffs 0
regexp {\|\s*(?:Slice|CLB) LUTs\s*\|\s*(\d+)} $util -> luts
regexp {\|\s*(?:Slice|CLB) Registers\s*\|\s*(\d+)} $util -> ffs

set fh [open "$out_dir/build_info.json" w]
puts $fh "{"
puts $fh "  \"board\": \"$board\","
puts $fh "  \"part\": \"$part\","
puts $fh "  \"top\": \"$top\","
puts $fh "  \"clock\": \"[dict get $cfg clock]\","
puts $fh "  \"vivado\": \"[version -short]\","
puts $fh "  \"luts\": $luts,"
puts $fh "  \"flip_flops\": $ffs,"
puts $fh "  \"wns_ns\": $wns,"
puts $fh "  \"bit_bytes\": [file size $out_dir/targeted_top.bit],"
puts $fh "  \"build_s\": $build_s"
puts $fh "}"
close $fh

puts "----------------------------------------------------------------------"
puts "BUILD OK $board ($part, top $top): $luts LUTs, $ffs FFs, WNS $wns ns, $build_s s"
puts "Files in [file normalize $out_dir]"
puts "----------------------------------------------------------------------"
