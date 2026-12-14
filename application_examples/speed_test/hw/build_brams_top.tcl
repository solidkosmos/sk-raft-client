####################################################################################
# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 SOLIDKOSMOS S.A.
#
# Builds brams_top (get_started/hw) for the boards of the multi-board speed
# test, in the PL only, with the same sources and the same flow on each
# board. brams_top has CRAM, flip-flops and one BRAM, so the speed test
# measures all the injection targets except LUTRAM. A LUTRAM injection is a
# CRAM access with no special routine.
#
# The BRAM hold pass (auxiliary_components/bram_hold_pass) runs after
# synthesis, as in the get_started project.
#
# Usage (from this folder):
#   vivado -mode batch -source build_brams_top.tcl -tclargs <board>
#   <board>: basys3, pynqz2, zuboard or te0841
#
# The files go to designs/<board>/brams_top/: brams_top.bit, .ebd and .ll
# (the files the speed test uploads), board.xdc, and build_info.json (part,
# clock, utilization, build time). The routed checkpoint and the reports go
# to build/<board>/brams_top/: brams_top_routed.dcp, utilization.rpt,
# timing_summary.rpt and bram_hold_pass.rpt.
####################################################################################

set script_dir [file dirname [file normalize [info script]]]
set repo_root  [file normalize "$script_dir/../../.."]
set gs_hw      "$repo_root/get_started/hw"
set src_dir    "$gs_hw/sources_1/new"
set aux_dir    "$repo_root/auxiliary_components"
set design     brams_top

# board -> part, the top, the board wrapper (if the board needs one), the
# generics, the XDC, and the clock source.
array set boards [list \
    basys3  [dict create part xc7a35tcpg236-1 top brams_top wrapper {} \
                 generics {g_family="7SERIES" clk_freq=100} \
                 xdc "$gs_hw/xdc/basys3/brams_top.xdc" \
                 clock "100 MHz oscillator (W5)"] \
    pynqz2  [dict create part xc7z020clg400-1 top brams_top wrapper {} \
                 generics {g_family="7SERIES" clk_freq=125} \
                 xdc "$gs_hw/xdc/pynqz2/brams_top.xdc" \
                 clock "125 MHz PL clock (H16)"] \
    zuboard [dict create part xczu1cg-sbva484-1-e top brams_top_zuboard \
                 wrapper "$script_dir/src/brams_top_zuboard.vhd" \
                 generics {} \
                 xdc "$script_dir/xdc/zuboard/brams_top.xdc" \
                 clock "STARTUPE3 CFGMCLK (~50 MHz) -> MMCM -> 100 MHz"] \
    te0841  [dict create part xcku040-sfva784-1-i top brams_top_te0841 \
                 wrapper "$gs_hw/sources_1/boards/te0841/brams_top_te0841.vhd" \
                 generics {} \
                 xdc "$gs_hw/xdc/te0841/brams_top.xdc" \
                 clock "200 MHz LVDS oscillator U11 (R25/R26)"] \
]

if { [llength $argv] < 1 || ![info exists boards([lindex $argv 0])] } {
    puts "ERROR: usage: -tclargs <board>, board one of: [lsort [array names boards]]"
    exit 1
}
set board   [lindex $argv 0]
set cfg     $boards($board)
set part    [dict get $cfg part]
set top     [dict get $cfg top]
set wrapper [dict get $cfg wrapper]
set xdc     [dict get $cfg xdc]

# The sources of brams_top in get_started/hw.
set vhdl_files {
    examples_utilities_pkg.vhd brams_top.vhd bram_sdp_native_wrapper.vhd
    secded_enc8b.vhd secded_dec8b.vhd
}
set aux_files {
    bscan/bscan_interface.vhd bscan/bscan_primitive_wrapper.vhd
    bscan/bscan_user_register_io.vhd safe_clk_gen/clk_gen_wrapper.vhd
}

set out_dir  "$script_dir/designs/$board/$design"
set work_dir "$script_dir/build/$board/$design"
file mkdir $out_dir $work_dir

set t0 [clock milliseconds]
create_project -in_memory -part $part
set_property target_language VHDL [current_project]
foreach f $vhdl_files { read_vhdl "$src_dir/$f" }
foreach f $aux_files  { read_vhdl "$aux_dir/$f" }
if { $wrapper ne "" } {
    read_vhdl $wrapper
}
read_xdc $xdc

set generics [dict get $cfg generics]
if { [llength $generics] > 0 } {
    synth_design -top $top -part $part -generic $generics
} else {
    synth_design -top $top -part $part
}

# The BRAM hold pass, before opt_design (as the hook in the get_started
# project).
source "$aux_dir/bram_hold_pass/bram_hold_pass.tcl"
bram_hold::run -report "$work_dir/bram_hold_pass.rpt"

opt_design
place_design
route_design
# The routed design, to open in Vivado (File > Checkpoint > Open) for the
# schematic and the device view.
write_checkpoint -force "$work_dir/${design}_routed.dcp"

report_utilization    -file "$work_dir/utilization.rpt"
report_timing_summary -file "$work_dir/timing_summary.rpt"
set wns [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]

# The .ebd comes from BITSTREAM.SEU.ESSENTIALBITS in the XDC.
write_bitstream -force -logic_location_file "$work_dir/$design.bit"
set build_s [expr {([clock milliseconds] - $t0) / 1000.0}]

foreach ext {bit ebd ll} {
    if { ![file exists "$work_dir/$design.$ext"] } {
        puts "ERROR: $work_dir/$design.$ext was not written"
        exit 1
    }
    file copy -force "$work_dir/$design.$ext" "$out_dir/$design.$ext"
}
file copy -force $xdc "$out_dir/board.xdc"

# The resources the design uses, from the utilization report: "Slice LUTs"
# and "Slice Registers" (7 series), "CLB LUTs" and "CLB Registers"
# (UltraScale+), and "Block RAM Tile" (all). The primitive groups of the
# cells differ between the families, the report does not.
set util [report_utilization -return_string]
set luts 0; set ffs 0; set brams 0
regexp {\|\s*(?:Slice|CLB) LUTs\s*\|\s*(\d+)} $util -> luts
regexp {\|\s*(?:Slice|CLB) Registers\s*\|\s*(\d+)} $util -> ffs
regexp {\|\s*Block RAM Tile\s*\|\s*([\d.]+)} $util -> brams

set fh [open "$out_dir/build_info.json" w]
puts $fh "{"
puts $fh "  \"board\": \"$board\","
puts $fh "  \"part\": \"$part\","
puts $fh "  \"design\": \"$design\","
puts $fh "  \"top\": \"$top\","
puts $fh "  \"clock\": \"[dict get $cfg clock]\","
puts $fh "  \"vivado\": \"[version -short]\","
puts $fh "  \"luts\": $luts,"
puts $fh "  \"flip_flops\": $ffs,"
puts $fh "  \"brams\": $brams,"
puts $fh "  \"wns_ns\": $wns,"
puts $fh "  \"bit_bytes\": [file size $out_dir/$design.bit],"
puts $fh "  \"build_s\": $build_s"
puts $fh "}"
close $fh

puts "----------------------------------------------------------------------"
puts "BUILD OK $board ($part, top $top): $luts LUTs, $ffs FFs, $brams BRAM tiles, WNS $wns ns, $build_s s"
puts "Files in [file normalize $out_dir]"
puts "----------------------------------------------------------------------"
