# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 SOLIDKOSMOS S.A.
#
# Writes the placement and the routing of an implemented design as JSON, for
# the SK-RAFT GUI (the floorplan modules and module-targeted injection):
#
#   - the module tree of the design, as Vivado has it: every hierarchical
#     cell with its full name, its module (REF_NAME) and the module it was
#     made from (ORIG_REF_NAME, without the __parameterizedN suffix);
#   - in each module, its placed leaf cells (LUT, FF, carry, LUTRAM, BRAM,
#     DSP, ...) with their site, BEL and tile. A cell sits in its real parent
#     (the PARENT property), also when its own name holds a "/", as the
#     cells synthesis infers do (cpu/alu/_inferred__4/i__carry is in alu).
#     LUTRAM macros are written as their leaves (RAMD32, ...), in the
#     macro's module;
#   - in each module, its routed nets with their type and the number of
#     routing switches (PIPs) they use in each interconnect tile;
#   - every BRAM and DSP column of the device, used or not: its tile X, the
#     kind, and the first and last CLB row of its tiles (a tile spans 5 rows).
#
#   {"format": "sk-raft-placement", "version": 1,
#    "part": "xc7a35tcpg236-1", "design": "<top>",
#    "columns": [{"x": 6, "kind": "BRAM", "first_row": 0, "last_row": 149}],
#    "top": {"name": "", "ref": "<top>", "orig_ref": "<top>",
#            "cells": [{"name", "ref", "site", "bel", "tile"}, ...],
#            "nets": [{"name", "type", "pips": {"INT_L_X10Y20": 3}}, ...],
#            "children": [<module>, ...]}}
#
# A module's "name" is its full hierarchical name ("" for the top).
#
# Two ways to use it. Both only read the design. They do not change the
# netlist, the placement, the routing or the bitstream.
#
#   1. On a routed checkpoint (Vivado opens the checkpoint):
#
#        vivado -mode batch -nojournal -nolog -source export_placement.tcl \
#               -tclargs <design_routed.dcp> <placement.json>
#
#   2. On the design that is open in Vivado (for example in a build flow,
#      after route_design; see export_placement_hook.tcl):
#
#        source export_placement.tcl
#        export_placement::write <placement.json>

namespace eval export_placement {
    # The parts of the export, by module. write fills them again on each
    # call.
    variable kids [dict create]
    variable refs [dict create]
    variable leaves [dict create]
    variable routed [dict create]
}

# A JSON string. Vivado names can hold backslashes and brackets.
proc export_placement::json_str {s} {
    return "\"[string map [list "\\" "\\\\" "\"" "\\\"" "\n" "\\n" "\r" "\\r" "\t" "\\t"] $s]\""
}

# One module and its submodules.
proc export_placement::emit {f name ref orig indent} {
    variable kids
    variable leaves
    variable routed
    variable refs
    set pad [string repeat " " $indent]
    puts $f "$pad{\"name\":[json_str $name],\"ref\":[json_str $ref],\"orig_ref\":[json_str $orig],"
    set items [expr {[dict exists $leaves $name] ? [lsort [dict get $leaves $name]] : {}}]
    puts $f "$pad \"cells\":\[[join $items ",\n$pad  "]\],"
    set items [expr {[dict exists $routed $name] ? [lsort [dict get $routed $name]] : {}}]
    puts $f "$pad \"nets\":\[[join $items ",\n$pad  "]\],"
    puts -nonewline $f "$pad \"children\":\["
    set children [expr {[dict exists $kids $name] ? [lsort [dict get $kids $name]] : {}}]
    set first 1
    foreach h $children {
        puts $f [expr {$first ? "" : ","}]
        set first 0
        lassign [dict get $refs $h] r o
        emit $f $h $r $o [expr {$indent + 2}]
    }
    puts -nonewline $f "\]}"
}

# Writes the export of the current design to the file out. The file is
# written to out.part first and renamed when it is complete, so a failed
# export leaves no partial file with the name out.
proc export_placement::write {out} {
    variable kids
    variable refs
    variable leaves
    variable routed
    set kids [dict create]
    set refs [dict create]
    set leaves [dict create]
    set routed [dict create]

    if {[current_design -quiet] eq ""} {
        error "export_placement: no design is open. Open the implemented\
            (routed) design first."
    }

    # The BRAM and DSP columns. The tiles are BRAM_L_X6Y0 and DSP_R_X9Y5 on
    # 7-series devices, and BRAM_X16Y0 and DSP_X11Y0 on UltraScale and
    # UltraScale+ devices. The pattern skips other tiles such as BRAM_TERM_*.
    set cols [dict create]
    foreach t [get_tiles -quiet {BRAM_L_* BRAM_R_* DSP_L_* DSP_R_* BRAM_X* DSP_X*}] {
        if {[regexp {^(BRAM|DSP)(?:_[LR])?_X([0-9]+)Y([0-9]+)$} $t -> kind x y]} {
            set k [list $x $kind]
            if {[dict exists $cols $k]} {
                lassign [dict get $cols $k] lo hi
                dict set cols $k [list [expr {min($lo, $y)}] [expr {max($hi, $y)}]]
            } else {
                dict set cols $k [list $y $y]
            }
        }
    }
    set columns {}
    dict for {k r} $cols {
        lassign $k x kind
        lassign $r lo hi
        lappend columns "{\"x\":$x,\"kind\":\"$kind\",\"first_row\":$lo,\"last_row\":[expr {$hi + 4}]}"
    }

    # The module tree: parent -> child modules, module -> (ref, orig_ref).
    set hier [get_cells -quiet -hierarchical -filter {!IS_PRIMITIVE}]
    if {[llength $hier]} {
        foreach h $hier p [get_property PARENT $hier] r [get_property REF_NAME $hier] \
                o [get_property ORIG_REF_NAME $hier] {
            if {$o eq ""} { set o $r }
            dict lappend kids $p $h
            dict set refs $h [list $r $o]
        }
    }

    # The placed leaf cells, by module. A primitive macro (RAM32M, RAM64M,
    # ...) is placed as a whole and as its leaves (RAMD32, ...): only the
    # leaves are written, each with the macro's module, so no LUT counts
    # twice.
    set tile_of [dict create]
    set n 0
    set cells [get_cells -quiet -hierarchical -filter {IS_PRIMITIVE}]
    if {[llength $cells]} {
        set parents [get_property PARENT $cells]
        set prim_parent [dict create]
        foreach c $cells p $parents { dict set prim_parent $c $p }
        foreach c $cells site [get_property LOC $cells] ref [get_property REF_NAME $cells] \
                bel [get_property BEL $cells] p $parents \
                level [get_property PRIMITIVE_LEVEL $cells] {
            if {$site eq "" || $level eq "MACRO"} { continue }
            while {$p ne "" && ![dict exists $refs $p] && [dict exists $prim_parent $p]} {
                set p [dict get $prim_parent $p]
            }
            if {![dict exists $tile_of $site]} {
                dict set tile_of $site [get_tiles -of_objects [get_sites $site]]
            }
            set tile [dict get $tile_of $site]
            dict lappend leaves $p "{\"name\":[json_str $c],\"ref\":[json_str $ref],\"site\":[json_str $site],\"bel\":[json_str $bel],\"tile\":[json_str $tile]}"
            incr n
        }
    }

    # The routing: the PIPs of each net, counted per interconnect tile. A
    # PIP name is <tile>/<tile type>.<from>-><to>. The power and ground nets
    # belong to no module, so they are left out.
    set r 0
    set nets [get_nets -quiet -hierarchical -top_net_of_hierarchical_group \
        -filter {TYPE != POWER && TYPE != GROUND}]
    if {[llength $nets]} {
        foreach net $nets type [get_property TYPE $nets] p [get_property PARENT_CELL $nets] {
            set pips [get_pips -quiet -of_objects $net]
            if {[llength $pips] == 0} { continue }
            set count [dict create]
            foreach pip $pips {
                set tile [lindex [split $pip /] 0]
                if {![string match INT_* $tile]} { continue }
                dict incr count $tile
            }
            if {[dict size $count] == 0} { continue }
            set tiles {}
            dict for {t c} $count { lappend tiles "\"$t\":$c" }
            dict lappend routed $p "{\"name\":[json_str $net],\"type\":[json_str $type],\"pips\":{[join $tiles ,]}}"
            incr r
        }
    }

    # A synthesized design has no placement, and a placed design has no
    # routing. The GUI needs both.
    if {$n == 0} {
        error "export_placement: the design has no placed cells. Open the\
            implemented (routed) design, not the synthesized design."
    }
    if {$r == 0} {
        error "export_placement: the design has no routed nets. Run\
            route_design, or open the routed design."
    }

    set top [get_property TOP [current_design]]
    set part "$out.part"
    set f [open $part w]
    if {[catch {
        fconfigure $f -encoding utf-8
        puts $f "{\"format\":\"sk-raft-placement\",\"version\":1,"
        puts $f " \"part\":[json_str [get_property PART [current_design]]],"
        puts $f " \"design\":[json_str $top],"
        puts $f " \"columns\":\[[join $columns ,]\],"
        puts -nonewline $f " \"top\":"
        emit $f "" $top $top 1
        puts $f "}"
    } message options]} {
        close $f
        file delete -force $part
        return -options $options $message
    }
    close $f
    file rename -force $part $out
    puts "SK-RAFT placement export: [dict size $refs] modules, $n placed cells and $r routed nets written to $out"
}

# Mode 1: run with -tclargs <design_routed.dcp> <placement.json>. When the
# script is sourced without these two arguments (mode 2), it only defines
# export_placement::write.
if {[info exists argv] && [llength $argv] == 2 \
        && [string match -nocase *.dcp [lindex $argv 0]]} {
    lassign $argv dcp out
    open_checkpoint $dcp
    export_placement::write $out
}
