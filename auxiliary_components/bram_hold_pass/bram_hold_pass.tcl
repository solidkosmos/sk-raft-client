# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 SOLIDKOSMOS S.A.
#
# BRAM hold register netlist pass (7-series and UltraScale).
#
# A configuration access to BRAM content frames (SK-RAFT readback, inject,
# revert) overwrites the BRAM output latch. This pass puts a hold register
# behind every output: a flip-flop on the opposite clock edge of the BRAM
# read clock that copies the output in the half cycle after each read. The
# loads of the output are moved to the hold register.
#
# The output register (DO_REG = 1) does not protect the port: it keeps its
# word while the clock is stopped, but at the first edge after the clock
# starts it loads the overwritten latch. On RAMB18E1/RAMB36E1,
# synchronous FIFO18E1/FIFO36E1 (EN_SYN = TRUE) and RAMB18E2/RAMB36E2
# (UltraScale and UltraScale+), the pass sets DO_REG to 0 and puts a
# flip-flop on the BRAM edge behind the hold register, in place of the
# output register: CE = REGCE, synchronous reset to SRVAL = RSTREG (AND
# REGCE for RSTREG_PRIORITY = REGCE), INIT = INIT_A/INIT_B or INIT. The
# read latency does not change. On RAMB18E2/RAMB36E2, the REGCE pin of the
# converted port is then tied on and its RSTREG pin tied off, as synthesis
# does for a port without the output register (DRC REQP-1765/REQP-1766).
# -keep_doreg skips these ports.
# Asynchronous and FWFT 7-series FIFOs (EN_SYN = FALSE need DO_REG = 1),
# UltraScale FIFOs with the output register, UltraScale ECC reads with the
# output register, and cascades with the output register cannot be
# converted: the pass reports them as NOT PROTECTED.
#
# Per BRAM port:
#   - converted as above when the output register is on (DO_REG = 1)
#   - skipped when no output pin of the port has a load
#   - skipped when every load of an output pin is already a hold in the
#     source: a flip-flop on the opposite edge of the same clock whose CE
#     is the port enable registered on the BRAM edge (CE tied on when the
#     enable is tied on). An opposite-edge flip-flop with any other CE
#     (for example CE = 1, loading every cycle) is not a hold: after a
#     freeze it loads the overwritten output, so a hold is inserted in
#     front of it. -trust_existing accepts any opposite-edge flip-flop.
#   - skipped when the cell matches an -exclude pattern
#   - skipped when the port is never enabled (enable tied off)
#   - UltraScale RAMB36E2/RAMB18E2: SDP when READ_WIDTH_A is the full
#     width (72/36), else per port. In SDP mode both output halves come
#     from the port A output register (RSTREGARSTREG, RSTREG_PRIORITY_A),
#     the lower half with SRVAL_A/INIT_A and the upper half with
#     SRVAL_B/INIT_B (AMD unisim model RAMB36E2.v, Vivado 2025.2).
#     FIFO36E2/FIFO18E2 with REGISTER_MODE = UNREGISTERED. RAMB*E2
#     cascades (CASCADE_ORDER), FWFT FIFOs without the output register and
#     URAM are reported, not changed
# Cascaded RAMB36E1 (64K x 1, RAM_EXTENSION = UPPER/LOWER): the output of
# the pair is the UPPER output, which gets the hold; its enable covers
# both halves. The LOWER outputs have no loads and are skipped.
# Hold clock enable: the OR of the port enables (both halves of a
# cascade), registered on the BRAM clock edge. The output latch changes only
# on an edge with the enable on (a read, a write in WRITE_FIRST or
# READ_FIRST mode, or a latch reset: RSTRAM acts only with the enable on,
# measured on a Basys 3); a write in NO_CHANGE mode does not change it,
# unless RSTRAM is on too.
# Earlier versions also loaded the hold after RSTRAM with the enable off,
# and then copied the latch that an SK-RAFT access had changed. One enable
# flip-flop is shared by every port with the same clock and terms.
# With the enable tied on, the hold loads every cycle (no enable FF).
# Inverted BRAM pins (IS_*_INVERTED) are followed.
# Loads that sample on the BRAM edge (directly, or through logic) move to
# the hold output: it holds the word half a cycle before they sample, so
# their timing does not change. Loads that sample on the opposite edge get
# a LUT3 mux, registered enable ? DO : hold, per bit: they take DO in the
# half cycle after a read, as before (the hold would be one cycle late
# for them, since it loads on that same edge), and the hold otherwise.
# A load whose logic reaches registers on both edges gets the mux and a
# warning.
#
# The clock of a held BRAM must stop so that the BRAM read edge is
# followed by the hold edge before the freeze (a BUFGCE, which stops
# low, for a non-inverted BRAM clock). The pass warns when the BRAM clock
# comes from a buffer that stops on the wrong level.
#
# Usage, on a synthesized netlist (before opt_design):
#   source bram_hold_pass.tcl
#   bram_hold::run                    ;# change the netlist
#   bram_hold::run -dry_run           ;# only report
#   bram_hold::run -report file.rpt   ;# report file name
#   bram_hold::run -exclude {u_a/* u_b}  ;# leave these BRAM cells alone
#   bram_hold::run -trust_existing    ;# any opposite-edge FF is a hold
#   bram_hold::run -keep_doreg        ;# do not convert DO_REG = 1 ports
# In a project, bram_hold_hook.tcl is the STEPS.OPT_DESIGN.TCL.PRE hook.
# See README.md for the rules and how to read the report.

namespace eval bram_hold {
    variable uid 0
    variable consts
    variable enables
    variable dry_run 0
    variable trust_existing 0
    variable keep_doreg 0
    variable dcache
    variable ecache
    variable cstats
    variable counts
    # Nets with at least this many pins have their driver remembered
    variable cache_min_pins 64
}

# ---------------------------------------------------------------- helpers

# A new number for the name of an added cell or net
proc bram_hold::next_id {} {
    variable uid
    return [incr uid]
}

# The full name of base in the hierarchy level parent ("" = the top)
proc bram_hold::name_in {parent base} {
    if {$parent eq ""} { return $base }
    return "$parent/$base"
}

# Property value, or default when the property is missing or empty
proc bram_hold::prop {obj name {default ""}} {
    if {[catch {get_property -quiet $name $obj} value] || $value eq ""} {
        return $default
    }
    return $value
}

# 1 for 1'b1, 1 or TRUE
proc bram_hold::is_one {value} {
    return [expr {[string match "*1" $value] ||
                  [string equal -nocase $value TRUE]}]
}

# The net on a pin, "" for no pin
proc bram_hold::pin_net {pin} {
    if {$pin eq ""} { return "" }
    return [get_nets -quiet -of_objects $pin]
}

# The leaf driver pin(s) of net. Vivado lists every pin of the net to find
# the driver, which takes long on nets with a large fan-out (clocks,
# enables, resets), and the pass asks for the same nets very often. So the
# answer is remembered for nets with cache_min_pins pins or more. The pass
# changes the driver only of block RAM / FIFO output nets: these are never
# remembered, and each net that the pass edits is forgotten (forget). At
# the end of an editing run, cache_audit lists each remembered net again
# and stops the run on a difference.
proc bram_hold::driver_pin {net} {
    variable dcache
    variable cstats
    variable cache_min_pins
    if {$net eq ""} { return "" }
    set key [get_property NAME $net]
    if {[info exists dcache($key)]} {
        dict incr cstats hits
        return [lindex $dcache($key) 1]
    }
    dict incr cstats misses
    set r [get_pins -quiet -leaf -of_objects $net -filter {DIRECTION == OUT}]
    if {[get_property FLAT_PIN_COUNT $net] >= $cache_min_pins} {
        set bram 0
        foreach c [get_cells -quiet -of_objects $r] {
            if {[string match RAMB* [get_property REF_NAME $c]] ||
                [string match FIFO* [get_property REF_NAME $c]]} {
                set bram 1
            }
        }
        if {!$bram} {
            set dcache($key) [list $net $r]
            dict incr cstats remembered
        }
    }
    return $r
}

# Forget the remembered driver of each net in nets (the pass edits them)
proc bram_hold::forget {nets} {
    variable dcache
    foreach n $nets {
        if {$n eq ""} { continue }
        set key [get_property NAME $n]
        if {[info exists dcache($key)]} { unset dcache($key) }
    }
}

# List each remembered net again: the number of nets whose driver is not
# the remembered one (0 when the memory was correct)
proc bram_hold::cache_audit {} {
    variable dcache
    set bad 0
    foreach key [array names dcache] {
        lassign $dcache($key) net r
        set fresh [get_pins -quiet -leaf -of_objects $net \
                       -filter {DIRECTION == OUT}]
        # A net from a top-level port has no driver pin (empty lists)
        set now [expr {[llength $fresh] ? [lsort [get_property NAME $fresh]] : {}}]
        set was [expr {[llength $r] ? [lsort [get_property NAME $r]] : {}}]
        if {$now ne $was} {
            puts "bram_hold: CACHE AUDIT: net $key: remembered\
                  [llength $r] driver(s), now [llength $fresh]"
            incr bad
        }
    }
    return $bad
}

# What drives net, for comparing nets: the leaf driver pin, or the
# top-level port when the net comes straight from a port (out-of-context
# netlists have no input buffers)
proc bram_hold::driver_id {net} {
    set d [driver_pin $net]
    if {$d ne ""} { return $d }
    if {$net eq ""} { return "" }
    return [get_ports -quiet -of_objects $net]
}

# The leaf input pins on a net (its loads)
proc bram_hold::loads {net} {
    if {$net eq ""} { return {} }
    return [get_pins -quiet -leaf -of_objects $net -filter {DIRECTION == IN}]
}

# 0 or 1 for a constant net (no net = 0), "" for a signal
proc bram_hold::const_value {net} {
    if {$net eq ""} { return 0 }
    set type [prop $net TYPE]
    if {$type in {GND GROUND}} { return 0 }
    if {$type in {VCC POWER}} { return 1 }
    set drv [driver_pin $net]
    if {[llength $drv] == 1} {
        set ref [get_property REF_NAME [get_cells -of_objects $drv]]
        if {$ref eq "GND"} { return 0 }
        if {$ref eq "VCC"} { return 1 }
    }
    return ""
}

# Output pins of a cell by bus or pin name
proc bram_hold::pins_of {cell names} {
    set result {}
    set cname [get_property NAME $cell]
    foreach name $names {
        set p [get_pins -quiet -of_objects $cell -filter "BUS_NAME == $name"]
        if {![llength $p]} {
            set p [get_pins -quiet "$cname/${name}\[*\]"]
        }
        if {![llength $p]} {
            set p [get_pins -quiet -of_objects $cell \
                       -filter "REF_PIN_NAME == $name"]
        }
        foreach q $p { lappend result $q }
    }
    return $result
}

# A GND or VCC net in the hierarchy level parent (one per level)
proc bram_hold::const_net {parent value} {
    variable consts
    set key "$parent|$value"
    if {[info exists consts($key)]} { return $consts($key) }
    set id [next_id]
    if {$value} { set ref VCC; set out P } else { set ref GND; set out G }
    set cname [name_in $parent "bram_hold_${ref}_$id"]
    set nname [name_in $parent "bram_hold_${ref}_net_$id"]
    create_cell -reference $ref $cname
    create_net $nname
    set net [get_nets $nname]
    connect_net -net $net -objects [get_pins "$cname/$out"]
    set consts($key) $net
    return $net
}

# Bit i of a constant property value (36'h0_0000_0001, 4'b0101, 7, ...)
proc bram_hold::const_bit {value i} {
    set v 0
    if {[regexp {'[sS]?([hHbBdD])([0-9a-fA-F_]+)} $value -> base digits]} {
        set digits [string map {_ ""} $digits]
        switch -nocase -- $base {
            h { set v [expr "0x$digits"] }
            b { set v [expr "0b$digits"] }
            d { set v [expr {[scan $digits %d]}] }
        }
    } elseif {[string is wideinteger -strict $value]} {
        set v $value
    }
    return [expr {($v >> $i) & 1}]
}

# Net that is 1 while pin of cell is active (its IS_<pin>_INVERTED
# followed): the pin net, a constant net, or an inverter (LUT1) output
proc bram_hold::active_net {parent cell pin} {
    variable counts
    set net [pin_net [lindex [pins_of $cell $pin] 0]]
    set inv [is_one [prop $cell IS_${pin}_INVERTED 0]]
    set c [const_value $net]
    if {$c ne ""} { return [const_net $parent [expr {$c ^ $inv}]] }
    if {!$inv} { return $net }
    set id [next_id]
    set lname [name_in $parent "bram_hold_inv_$id"]
    set nname [name_in $parent "bram_hold_inv_net_$id"]
    create_cell -reference LUT1 $lname
    set_property INIT "2'h1" [get_cells $lname]
    connect_net -net $net -objects [get_pins "$lname/I0"]
    create_net $nname
    set out [get_nets $nname]
    connect_net -net $out -objects [get_pins "$lname/O"]
    dict incr counts luts
    return $out
}

# Net a AND b; a and b are nets, constant nets are folded
proc bram_hold::and_net {parent a b} {
    variable counts
    set ca [const_value $a]
    set cb [const_value $b]
    if {$ca eq "0" || $cb eq "0"} { return [const_net $parent 0] }
    if {$ca eq "1"} { return $b }
    if {$cb eq "1"} { return $a }
    set id [next_id]
    set lname [name_in $parent "bram_hold_and_$id"]
    set nname [name_in $parent "bram_hold_and_net_$id"]
    create_cell -reference LUT2 $lname
    set_property INIT "4'h8" [get_cells $lname]
    connect_net -net $a -objects [get_pins "$lname/I0"]
    connect_net -net $b -objects [get_pins "$lname/I1"]
    create_net $nname
    set out [get_nets $nname]
    connect_net -net $out -objects [get_pins "$lname/O"]
    dict incr counts luts
    return $out
}

# 1 when the BRAM clock, as seen by the BRAM, stops high after a freeze:
# the gating buffer stops on the level that leaves no hold edge after
# the last BRAM edge
proc bram_hold::stops_wrong {clk_drv clk_inv} {
    if {$clk_drv eq ""} { return 0 }
    set c [get_cells -quiet -of_objects $clk_drv]
    if {$c eq ""} { return 0 }
    set ref [get_property REF_NAME $c]
    if {$ref in {BUFGCE_1 BUFGMUX_1}} {
        set high 1
    } elseif {$ref in {BUFGCTRL BUFHCE BUFGCE BUFGMUX BUFMRCE}} {
        set high [is_one [prop $c INIT_OUT 0]]
    } else {
        return 0
    }
    return [expr {$high != $clk_inv}]
}

# 1 when ff's CE makes it a hold: CE driven by a flip-flop on the BRAM
# edge (same clock) whose D is the port enable (en_drv: the driver of the
# enable net), or CE tied on when the port enable is tied on (en_always)
proc bram_hold::is_hold_ce {ff clk_drv clk_inv en_drv en_always} {
    set ce_net [pin_net [get_pins -quiet -of_objects $ff \
                             -filter {REF_PIN_NAME == CE}]]
    set c [const_value $ce_net]
    if {$c ne ""} { return [expr {$c == 1 && $en_always}] }
    if {$en_drv eq ""} { return 0 }
    set drv [driver_pin $ce_net]
    if {[llength $drv] != 1 || [get_property REF_PIN_NAME $drv] ne "Q"} {
        return 0
    }
    set r [get_cells -of_objects $drv]
    if {[get_property REF_NAME $r] ni {FDRE FDCE FDPE FDSE}} { return 0 }
    set rc [get_pins -quiet -of_objects $r -filter {REF_PIN_NAME == C}]
    if {[driver_id [pin_net $rc]] ne $clk_drv} { return 0 }
    if {[is_one [prop $r IS_C_INVERTED 0]] != $clk_inv} { return 0 }
    if {[is_one [prop $r IS_D_INVERTED 0]]} { return 0 }
    set rd [get_pins -quiet -of_objects $r -filter {REF_PIN_NAME == D}]
    return [expr {[driver_id [pin_net $rd]] eq $en_drv}]
}

# What the loads of net are:
#   hold    every load is a hold flip-flop (opposite edge, hold CE)
#   opposite  every load is an opposite-edge flip-flop, but at least one
#             has another CE (not a hold)
#   other     anything else
proc bram_hold::load_kind {net clk_drv clk_inv en_drv en_always} {
    set lds [loads $net]
    if {![llength $lds]} { return other }
    set kind hold
    foreach p $lds {
        if {[get_property REF_PIN_NAME $p] ne "D"} { return other }
        set c [get_cells -of_objects $p]
        if {[get_property REF_NAME $c] ni {FDRE FDCE FDPE FDSE}} {
            return other
        }
        set cpin [get_pins -quiet -of_objects $c -filter {REF_PIN_NAME == C}]
        if {[driver_id [pin_net $cpin]] ne $clk_drv} { return other }
        if {[is_one [prop $c IS_C_INVERTED 0]] == $clk_inv} { return other }
        if {![is_hold_ce $c $clk_drv $clk_inv $en_drv $en_always]} {
            set kind opposite
        }
    }
    return $kind
}

# ------------------------------------------------------------ load edges

# 1 for a cell with a clock pin (a register, a BRAM, ...)
proc bram_hold::is_sequential {cell} {
    return [llength [get_pins -quiet -of_objects $cell -filter {IS_CLOCK}]]
}

# Edge on which a sequential cell samples, relative to the BRAM clock:
# same, opposite, mixed, or none (not clocked by the BRAM clock)
proc bram_hold::cell_edge {cell clk_drv clk_inv} {
    set result none
    foreach cp [get_pins -quiet -of_objects $cell -filter {IS_CLOCK}] {
        if {[driver_id [pin_net $cp]] ne $clk_drv} { continue }
        set inv [is_one [prop $cell \
                    "IS_[get_property REF_PIN_NAME $cp]_INVERTED" 0]]
        set e [expr {$inv == $clk_inv ? "same" : "opposite"}]
        if {$result eq "none"} {
            set result $e
        } elseif {$result ne $e} {
            return mixed
        }
    }
    return $result
}

# Edge on which a load of a BRAM output samples the word: the load's own
# edge for a sequential cell, else the edges of the registers its logic
# reaches (all_fanout endpoints). same, opposite, mixed or none.
# The answer is remembered for each combinational cell with one output
# (all its input pins reach the same endpoints). The
# pass adds cells in front of the loads, so the endpoints that a load
# reaches do not change, with one exception: when logic from a block RAM
# output reaches the enable of another block RAM, the pass adds an enable
# flip-flop there on the BRAM edge. The remembered answer is then the one
# before that flip-flop was added. For an opposite-edge load this changes
# only the report (mixed adds a warning); both get the DO/hold mux.
proc bram_hold::load_edge {pin clk_drv clk_inv} {
    variable ecache
    set cell [get_cells -of_objects $pin]
    if {[is_sequential $cell]} { return [cell_edge $cell $clk_drv $clk_inv] }
    set key ""
    if {[llength [get_pins -quiet -of_objects $cell \
                                -filter {DIRECTION == OUT}]] == 1} {
        set key "[get_property NAME $cell]|$clk_drv|$clk_inv"
        if {[info exists ecache($key)]} { return $ecache($key) }
    }
    set result [load_edge_of $pin $clk_drv $clk_inv]
    if {$key ne ""} { set ecache($key) $result }
    return $result
}

# load_edge for a load in logic: the edges of the registers that its
# logic reaches (all_fanout endpoints)
proc bram_hold::load_edge_of {pin clk_drv clk_inv} {
    if {[catch {all_fanout -quiet -from $pin -endpoints_only -flat} ends]} {
        return mixed
    }
    set result none
    foreach e $ends {
        set c [get_cells -quiet -of_objects $e]
        if {$c eq "" || ![is_sequential $c]} { continue }
        set k [cell_edge $c $clk_drv $clk_inv]
        if {$k eq "none"} { continue }
        if {$result eq "none"} {
            set result $k
        } elseif {$result ne $k} {
            return mixed
        }
    }
    return $result
}

# ---------------------------------------------------------------- enables

# Read terms of a port: list of {net inverted}. The hold loads when any
# term is active.
proc bram_hold::terms_of {spec} {
    set terms {}
    foreach t $spec {
        if {[lindex $t 0] eq "net"} {
            # A term that is already a net (active high)
            lappend terms [list [lindex $t 1] 0]
            continue
        }
        lassign $t cell pin invprop
        set p [lindex [pins_of $cell $pin] 0]
        lappend terms [list [pin_net $p] [is_one [prop $cell $invprop 0]]]
    }
    return $terms
}

# always, never, or the list of distinct signal terms
proc bram_hold::terms_state {terms} {
    set sig {}
    foreach t $terms {
        lassign $t net inv
        set c [const_value $net]
        if {$c ne ""} {
            if {$c ^ $inv} { return always }
            continue
        }
        if {$t ni $sig} { lappend sig $t }
    }
    if {![llength $sig]} { return never }
    return [lsort $sig]
}

# ------------------------------------------------------- netlist changes

# Net for the hold CE: VCC net, or an enable FF output (the OR of the
# signal terms, registered on the BRAM clock edge)
proc bram_hold::hold_ce {parent clk_net clk_inv sig} {
    variable enables
    variable counts
    if {$sig eq "always"} { return [const_net $parent 1] }
    set key [join [list $parent [driver_id $clk_net] $clk_inv $sig] |]
    if {[info exists enables($key)]} { return $enables($key) }

    set id [next_id]
    set n [llength $sig]
    if {$n == 1 && ![lindex $sig 0 1]} {
        set d_net [lindex $sig 0 0]
    } else {
        if {$n > 6} { error "more than 6 enable terms" }
        set lname [name_in $parent "bram_hold_en_lut_$id"]
        set d_name [name_in $parent "bram_hold_en_d_$id"]
        create_cell -reference "LUT$n" $lname
        set init 0
        for {set idx 0} {$idx < (1 << $n)} {incr idx} {
            set out 0
            for {set k 0} {$k < $n} {incr k} {
                if {(($idx >> $k) & 1) ^ [lindex $sig $k 1]} { set out 1 }
            }
            if {$out} { set init [expr {$init | (1 << $idx)}] }
        }
        set_property INIT [format "%d'h%X" [expr {1 << $n}] $init] \
            [get_cells $lname]
        for {set k 0} {$k < $n} {incr k} {
            connect_net -net [lindex $sig $k 0] -objects [get_pins "$lname/I$k"]
        }
        create_net $d_name
        set d_net [get_nets $d_name]
        connect_net -net $d_net -objects [get_pins "$lname/O"]
        dict incr counts luts
    }

    set fname [name_in $parent "bram_hold_en_reg_$id"]
    set qname [name_in $parent "bram_hold_en_$id"]
    create_cell -reference FDRE $fname
    set ff [get_cells $fname]
    set_property INIT "1'b0" $ff
    set_property IS_C_INVERTED [expr {$clk_inv ? "1'b1" : "1'b0"}] $ff
    create_net $qname
    set q_net [get_nets $qname]
    connect_net -net $d_net -objects [get_pins "$fname/D"]
    connect_net -net $q_net -objects [get_pins "$fname/Q"]
    connect_net -net $clk_net -objects [get_pins "$fname/C"]
    connect_net -net [const_net $parent 1] -objects [get_pins "$fname/CE"]
    connect_net -net [const_net $parent 0] -objects [get_pins "$fname/R"]
    set_property DONT_TOUCH true $ff
    dict incr counts enable_ffs
    set enables($key) $q_net
    return $q_net
}

# Hold one BRAM output pin. The loads on the BRAM edge move to the
# hold output. The loads in mux_loads (opposite edge) get
# sel ? DO : hold, so they take the BRAM output directly in the half
# cycle after a read, as before, and the hold at other times. With sel
# "" (port always enabled) they stay on DO.
# pipe: {} or {ce_net r_net srval init}, for a port whose output register
# was removed: a flip-flop on the BRAM edge between the hold and the loads
# takes the place of the output register (CE, synchronous reset to srval,
# initial value init).
# hinit: the initial value of the hold, the value of the output pin after
# configuration (INIT_A, INIT_B or INIT), so that the loads see the same
# value before the first read.
proc bram_hold::hold_pin {parent pin clk_net clk_inv ce_net mux_loads sel
                          {pipe {}} {hinit 0}} {
    variable counts
    set net [pin_net $pin]
    forget [list $net]
    set id [next_id]
    set fname [name_in $parent "bram_hold_reg_$id"]
    set rname [name_in $parent "bram_hold_raw_$id"]
    create_cell -reference FDRE $fname
    set ff [get_cells $fname]
    set_property INIT "1'b$hinit" $ff
    set_property IS_C_INVERTED [expr {$clk_inv ? "1'b0" : "1'b1"}] $ff
    create_net $rname
    set raw [get_nets $rname]
    disconnect_net -net $net -objects $pin
    connect_net -net $raw -objects [list $pin [get_pins "$fname/D"]]
    connect_net -net $clk_net -objects [get_pins "$fname/C"]
    connect_net -net $ce_net -objects [get_pins "$fname/CE"]
    connect_net -net [const_net $parent 0] -objects [get_pins "$fname/R"]
    set_property DONT_TOUCH true $ff
    dict incr counts hold_ffs

    if {[llength $pipe]} {
        lassign $pipe p_ce p_r p_srval p_init
        set hname [name_in $parent "bram_hold_held_$id"]
        set pname [name_in $parent "bram_hold_pipe_$id"]
        create_net $hname
        set held [get_nets $hname]
        connect_net -net $held -objects [get_pins "$fname/Q"]
        if {$p_srval} {
            create_cell -reference FDSE $pname
            set rpin S
        } else {
            create_cell -reference FDRE $pname
            set rpin R
        }
        set pff [get_cells $pname]
        set_property INIT "1'b$p_init" $pff
        set_property IS_C_INVERTED [expr {$clk_inv ? "1'b1" : "1'b0"}] $pff
        connect_net -net $held -objects [get_pins "$pname/D"]
        connect_net -net $net -objects [get_pins "$pname/Q"]
        connect_net -net $clk_net -objects [get_pins "$pname/C"]
        connect_net -net $p_ce -objects [get_pins "$pname/CE"]
        connect_net -net $p_r -objects [get_pins "$pname/$rpin"]
        set_property DONT_TOUCH true $pff
        dict incr counts pipe_ffs
        return
    }
    connect_net -net $net -objects [get_pins "$fname/Q"]

    if {![llength $mux_loads]} { return }
    if {$sel eq ""} {
        set m_net $raw
    } else {
        set lname [name_in $parent "bram_hold_mux_$id"]
        set mname [name_in $parent "bram_hold_mux_net_$id"]
        create_cell -reference LUT3 $lname
        set lut [get_cells $lname]
        # O = I2 ? I0 : I1 (I0 = DO, I1 = hold, I2 = registered enable)
        set_property INIT "8'hAC" $lut
        connect_net -net $raw -objects [get_pins "$lname/I0"]
        connect_net -net $net -objects [get_pins "$lname/I1"]
        connect_net -net $sel -objects [get_pins "$lname/I2"]
        create_net $mname
        set m_net [get_nets $mname]
        connect_net -net $m_net -objects [get_pins "$lname/O"]
        set_property DONT_TOUCH true $lut
        dict incr counts mux_luts
    }
    foreach l $mux_loads {
        disconnect_net -net [get_nets -of_objects $l] -objects $l
        connect_net -hierarchical -net $m_net -objects $l
    }
}

# hold_pin for all the pins of one port that have no DO/hold mux, with the
# edits batched: the same cells, nets, names, properties and connections,
# but one Vivado command for each kind of edit, not one for each pin. Each
# Vivado edit command takes about the same time, whatever its size.
# items: list of {pin pipe hinit}, pipe and hinit as for hold_pin.
proc bram_hold::hold_pins {parent items clk_net clk_inv ce_net} {
    variable counts
    set pins {}
    set nets {}
    set ids {}
    set gnd ""
    foreach item $items {
        lassign $item p pipe
        set net [pin_net $p]
        lappend pins $p
        lappend nets $net
        # The order of next_id and const_net as in hold_pin, so that the
        # names are the same
        lappend ids [next_id]
        set gnd [const_net $parent 0]
    }
    forget $nets

    set fnames {}
    set rnames {}
    foreach id $ids {
        lappend fnames [name_in $parent "bram_hold_reg_$id"]
        lappend rnames [name_in $parent "bram_hold_raw_$id"]
    }
    create_cell -reference FDRE $fnames
    set ffs [get_cells $fnames]
    set h1 {}
    set h0 {}
    foreach item $items f $fnames {
        if {[lindex $item 2]} { lappend h1 $f } else { lappend h0 $f }
    }
    if {[llength $h1]} { set_property INIT "1'b1" [get_cells $h1] }
    if {[llength $h0]} { set_property INIT "1'b0" [get_cells $h0] }
    set_property IS_C_INVERTED [expr {$clk_inv ? "1'b0" : "1'b1"}] $ffs
    create_net $rnames
    disconnect_net -objects $pins

    set nol {}
    set cpins {}
    set cepins {}
    set rpins {}
    # Output register FFs (converted ports): by kind, INIT and enables
    set hnames {}
    set fdre {}
    set fdse {}
    set init1 {}
    set init0 {}
    set pipe_c {}
    set pipe_ce [dict create]
    set pipe_r [dict create]
    foreach item $items id $ids f $fnames r $rnames net $nets {
        lassign $item p pipe
        lappend nol [get_nets $r] [list $p [get_pins "$f/D"]]
        lappend cpins [get_pins "$f/C"]
        lappend cepins [get_pins "$f/CE"]
        lappend rpins [get_pins "$f/R"]
        if {![llength $pipe]} {
            lappend nol $net [list [get_pins "$f/Q"]]
            continue
        }
        lassign $pipe p_ce p_r p_srval p_init
        set h [name_in $parent "bram_hold_held_$id"]
        set pf [name_in $parent "bram_hold_pipe_$id"]
        lappend hnames $h
        if {$p_srval} { lappend fdse $pf } else { lappend fdre $pf }
        if {$p_init} { lappend init1 $pf } else { lappend init0 $pf }
        lappend pipe_c $pf
        dict lappend pipe_ce $p_ce $pf
        dict lappend pipe_r $p_r [list $pf [expr {$p_srval ? "S" : "R"}]]
    }
    if {[llength $fdre]} { create_cell -reference FDRE $fdre }
    if {[llength $fdse]} { create_cell -reference FDSE $fdse }
    if {[llength $hnames]} {
        create_net $hnames
        if {[llength $init1]} { set_property INIT "1'b1" [get_cells $init1] }
        if {[llength $init0]} { set_property INIT "1'b0" [get_cells $init0] }
        set_property IS_C_INVERTED [expr {$clk_inv ? "1'b1" : "1'b0"}] \
            [get_cells $pipe_c]
        foreach item $items id $ids f $fnames net $nets {
            if {![llength [lindex $item 1]]} { continue }
            set pf [name_in $parent "bram_hold_pipe_$id"]
            lappend nol [get_nets [name_in $parent "bram_hold_held_$id"]] \
                [list [get_pins "$f/Q"] [get_pins "$pf/D"]]
            lappend nol $net [list [get_pins "$pf/Q"]]
            lappend cpins [get_pins "$pf/C"]
        }
        dict for {ce cells} $pipe_ce {
            set l {}
            foreach c $cells { lappend l [get_pins "$c/CE"] }
            lappend nol [get_nets $ce] $l
        }
        dict for {rn cps} $pipe_r {
            set l {}
            foreach cp $cps { lappend l [get_pins "[lindex $cp 0]/[lindex $cp 1]"] }
            lappend nol [get_nets $rn] $l
        }
    }
    lappend nol $clk_net $cpins $ce_net $cepins $gnd $rpins
    connect_net -net_object_list $nol
    set_property DONT_TOUCH true $ffs
    if {[llength $pipe_c]} {
        set_property DONT_TOUCH true [get_cells $pipe_c]
        dict incr counts pipe_ffs [llength $pipe_c]
    }
    dict incr counts hold_ffs [llength $fnames]
}

# One BRAM read port. spec: list of {cell pin inverted-property}, the
# enables that can change the output.
# conv: {} for a port without the output register, or, for a port with
# the output register (DO_REG = 1) to convert, a dict:
#   props  the DO_REG properties to set to 0
#   ce     the output register clock enable pin (REGCE)
#   rst    the output register reset pin (RSTREG)
#   prio   the RSTREG_PRIORITY property of the port, or ""
#   map    output bus -> {SRVAL property, INIT property, bit offset,
#          RSTREG_PRIORITY property or ""}
# Returns a report line.
proc bram_hold::port {cell label outs clk inv_clk spec {conv {}}} {
    variable dry_run
    variable trust_existing
    variable counts
    set parent [prop $cell PARENT]

    # 1. The output pins that have loads
    set used {}
    foreach p [pins_of $cell $outs] {
        if {[llength [loads [pin_net $p]]]} { lappend used $p }
    }
    if {![llength $used]} {
        dict incr counts skipped_unused
        return "$label: no loads"
    }

    # 2. The enable of the port, and its clock
    set sig [terms_state [terms_of $spec]]
    if {$sig eq "never"} {
        dict incr counts skipped_disabled
        return "$label: port never enabled"
    }

    set clk_pin [lindex [pins_of $cell $clk] 0]
    set clk_net [pin_net $clk_pin]
    set clk_inv [is_one [prop $cell $inv_clk 0]]
    set clk_drv [driver_id $clk_net]

    # A source hold is recognised only for a single, non-inverted enable
    # term, or an enable tied on
    set en_always [expr {$sig eq "always"}]
    set en_drv ""
    if {!$en_always && [llength $sig] == 1 && ![lindex $sig 0 1]} {
        set en_drv [driver_id [lindex $sig 0 0]]
    }

    # 3. The pins to hold: all, less those that the source already holds
    set todo {}
    set not_hold 0
    foreach p $used {
        if {[llength $conv]} {
            # The loads sampled the output register: no load is a hold
            lappend todo $p
            continue
        }
        set kind [load_kind [pin_net $p] $clk_drv $clk_inv $en_drv $en_always]
        if {$kind eq "hold" || ($kind eq "opposite" && $trust_existing)} {
            continue
        }
        if {$kind eq "opposite"} { incr not_hold }
        lappend todo $p
    }
    if {![llength $todo]} {
        dict incr counts skipped_held
        return "$label: already held ([llength $used] pins)"
    }

    set note ""
    if {$not_hold} {
        set note " ($not_hold of these pins feed only opposite-edge flip-flops\
                  that are not hold registers: CE is not the registered enable)"
        dict incr counts not_hold_pins $not_hold
    }
    set warn ""
    if {[stops_wrong $clk_drv $clk_inv]} {
        set warn " WARNING: clock buffer [get_cells -of_objects $clk_drv]\
                  stops on the wrong level for the hold"
        dict incr counts warnings
    }

    # 4. The plan for each pin. Loads on the opposite edge (or reaching
    # both edges) keep taking DO right after a read: they get the DO/hold
    # mux. Behind a converted output register, every load takes the new
    # register, which changes on the BRAM edge as the output register did.
    set plan {}
    set n_mux 0
    set n_mixed 0
    foreach p $todo {
        set ml {}
        if {[llength $conv]} {
            lappend plan [list $p $ml]
            continue
        }
        foreach l [loads [pin_net $p]] {
            set e [load_edge $l $clk_drv $clk_inv]
            if {$e in {opposite mixed}} { lappend ml $l; incr n_mux }
            if {$e eq "mixed"} { incr n_mixed }
        }
        lappend plan [list $p $ml]
    }
    if {$n_mux} {
        if {$en_always} {
            append note " ($n_mux opposite-edge loads stay on DO: the port\
                         reads every cycle)"
        } else {
            append note " ($n_mux opposite-edge loads get DO in the half\
                         cycle after a read, the hold otherwise)"
        }
        dict incr counts mux_loads $n_mux
    }
    if {$n_mixed} {
        append warn " WARNING: $n_mixed loads reach registers on both clock\
                     edges; they get the DO/hold mux, so a register on the\
                     BRAM edge behind them is not protected when a read is\
                     on the last edge before a freeze (fix by hand)"
        dict incr counts warnings
    }

    # 5. A dry run stops here, with the report line
    set n [llength $todo]
    set what "held $n pins"
    set would "would hold $n pins"
    if {[llength $conv]} {
        set what "DO_REG = 1 converted: output register moved to the\
                  fabric behind the hold, held $n pins"
        set would "would convert DO_REG = 1: output register to the\
                   fabric behind the hold, hold $n pins"
    }
    if {$dry_run} {
        dict incr counts hold_ffs $n
        dict incr counts held_ports
        if {[llength $conv]} {
            dict incr counts pipe_ffs $n
            dict incr counts converted_ports
        }
        return "$label: $would$note$warn"
    }

    # 6. The edits: remove the output register (converted ports), make the
    # hold enable, then the holds of all pins (batched when no pin needs
    # the DO/hold mux)
    set pipe_ce ""
    set rst_net ""
    set rst_and ""
    if {[llength $conv]} {
        foreach pr [dict get $conv props] { set_property $pr 0 $cell }
        set pipe_ce [active_net $parent $cell [dict get $conv ce]]
        set rst_net [active_net $parent $cell [dict get $conv rst]]
        # UltraScale: the BRAM's own REGCE on, RSTREG off. The new
        # register keeps the REGCE and RSTREG signals (pipe_ce, rst_net).
        if {[dict exists $conv ties]} {
            foreach {tp tv} [dict get $conv ties] {
                tie_pin $parent $cell $tp $tv
            }
        }
        dict incr counts converted_ports
    }

    set ce [hold_ce $parent $clk_net $clk_inv $sig]
    set sel [expr {$en_always ? "" : $ce}]
    set items {}
    set any_mux 0
    set pvals [dict create]
    foreach item $plan {
        lassign $item p ml
        if {[llength $ml]} { set any_mux 1 }
        set pipe {}
        if {[llength $conv]} {
            # Reset value, initial value and reset priority of this bit of
            # the output register. Pins that are not in the map (ECC
            # outputs) reset to 0 with the priority of the port.
            set srval 0
            set init 0
            set pp [dict get $conv prio]
            if {[regexp {^([A-Za-z_]+)\[(\d+)\]$} \
                     [get_property REF_PIN_NAME $p] -> bus bit] &&
                [dict exists [dict get $conv map] $bus]} {
                lassign [dict get [dict get $conv map] $bus] sp ip off pp
                foreach pr [list $sp $ip] {
                    if {![dict exists $pvals $pr]} {
                        dict set pvals $pr [prop $cell $pr 0]
                    }
                }
                set srval [const_bit [dict get $pvals $sp] [expr {$bit + $off}]]
                set init [const_bit [dict get $pvals $ip] [expr {$bit + $off}]]
            }
            # RSTREG_PRIORITY = REGCE: the register resets only with REGCE
            set r $rst_net
            if {$pp ne "" && [prop $cell $pp RSTREG] eq "REGCE"} {
                if {$rst_and eq ""} {
                    set rst_and [and_net $parent $rst_net $pipe_ce]
                }
                set r $rst_and
            }
            set pipe [list $pipe_ce $r $srval $init]
        }
        lappend items [list $p $ml $pipe [pin_init $cell $p pvals]]
    }
    if {!$any_mux} {
        set hp {}
        foreach it $items {
            lappend hp [list [lindex $it 0] [lindex $it 2] [lindex $it 3]]
        }
        hold_pins $parent $hp $clk_net $clk_inv $ce
    } else {
        foreach it $items {
            lassign $it p ml pipe hinit
            hold_pin $parent $p $clk_net $clk_inv $ce $ml $sel $pipe $hinit
        }
    }
    dict incr counts held_ports
    return "$label: $what$note$warn"
}

# The value of an output pin after configuration: its bit of INIT_A,
# INIT_B (block RAMs) or INIT (FIFOs), 0 for other pins. pvals_var names a
# dict of property values of the cell (filled as needed).
proc bram_hold::pin_init {cell pin pvals_var} {
    upvar $pvals_var pvals
    if {![regexp {^([A-Za-z_]+)\[(\d+)\]$} [get_property REF_PIN_NAME $pin] \
              -> bus bit]} {
        return 0
    }
    set ref [get_property REF_NAME $cell]
    switch -- $ref {
        RAMB36E1 - RAMB36E2 - RAMB18E1 - RAMB18E2 { set w "" }
        FIFO36E1 - FIFO36E2 { set w 64 }
        FIFO18E1 - FIFO18E2 { set w 32 }
        default             { return 0 }
    }
    switch -- $bus {
        DOADO - DOUTADOUT     { set ip INIT_A; set off 0 }
        DOPADOP - DOUTPADOUTP { set ip INIT_A; set off [data_bits $cell A] }
        DOBDO - DOUTBDOUT     { set ip INIT_B; set off 0 }
        DOPBDOP - DOUTPBDOUTP { set ip INIT_B; set off [data_bits $cell B] }
        DO - DOUT             { set ip INIT; set off 0 }
        DOP - DOUTP           { set ip INIT; set off $w }
        default               { return 0 }
    }
    if {$off eq ""} { return 0 }
    if {![dict exists $pvals $ip]} { dict set pvals $ip [prop $cell $ip 0] }
    return [const_bit [dict get $pvals $ip] [expr {$bit + $off}]]
}

# "NOT PROTECTED" report line for a port whose output register the pass
# cannot remove
proc bram_hold::unprotected {label reason} {
    variable counts
    dict incr counts unprotected
    return "$label: NOT PROTECTED, $reason"
}

# The number of data bits of the output bus of a block RAM port ("A" or
# "B"): the parity bits of INIT_x/SRVAL_x follow them. 32 (RAMB36) or 16
# (RAMB18) in SDP mode and at the full TDP width; 16, 8 at the narrower
# widths with parity; the width itself below 9 (no parity bits).
proc bram_hold::data_bits {cell port} {
    set ref [get_property REF_NAME $cell]
    set half [expr {[string match RAMB36* $ref] ? 32 : 16}]
    set full [expr {2 * $half + $half / 4}]
    if {[prop $cell RAM_MODE TDP] eq "SDP" ||
        [prop $cell READ_WIDTH_A 0] == $full} {
        return $half
    }
    set rw [prop $cell READ_WIDTH_$port 0]
    if {$rw == 0} { return $half }
    set d [expr {$rw >= 9 ? $rw / 9 * 8 : $rw}]
    return [expr {min($d, $half)}]
}

# Tie input pin of cell to value (0 or 1), after its IS_<pin>_INVERTED:
# the pin is moved to a constant net and the inversion cleared. Nothing
# changes when the pin is already at that level.
proc bram_hold::tie_pin {parent cell pin value} {
    set p [lindex [pins_of $cell $pin] 0]
    if {$p eq ""} { return }
    set inv [is_one [prop $cell IS_${pin}_INVERTED 0]]
    set net [pin_net $p]
    set c [const_value $net]
    if {$c ne "" && ($c ^ $inv) == $value} { return }
    if {$net ne ""} { disconnect_net -objects $p }
    connect_net -net [const_net $parent $value] -objects $p
    if {$inv} { set_property IS_${pin}_INVERTED 0 $cell }
}

# The conversion dict of a RAMB18E1/RAMB36E1 or RAMB18E2/RAMB36E2 port
# ("A", "B" or "SDP"). In SDP mode, the read port has both outputs: the
# lower half (DOADO/DOUTADOUT, DOPADOP/DOUTPADOUTP) resets to SRVAL_A, the
# upper half (DOBDO/DOUTBDOUT, DOPBDOP/DOUTPBDOUTP) to SRVAL_B, both with
# RSTREGARSTREG. The upper half follows RSTREG_PRIORITY_B on 7-series
# (measured on a Basys 3) and RSTREG_PRIORITY_A on UltraScale (both halves
# are the port A register in the AMD unisim model). On UltraScale, ties
# lists the BRAM pins to tie after the conversion: REGCE on, RSTREG off.
proc bram_hold::ramb_conv {cell port} {
    set e2 [string match *E2 [get_property REF_NAME $cell]]
    if {$e2} {
        lassign {DOUTADOUT DOUTPADOUTP DOUTBDOUT DOUTPBDOUTP} oa opa ob opb
    } else {
        lassign {DOADO DOPADOP DOBDO DOPBDOP} oa opa ob opb
    }
    set wa [data_bits $cell A]
    set wb [data_bits $cell B]
    set pb [expr {$e2 && $port eq "SDP" ? "RSTREG_PRIORITY_A" \
                                        : "RSTREG_PRIORITY_B"}]
    set a [dict create $oa [list SRVAL_A INIT_A 0 RSTREG_PRIORITY_A] \
               $opa [list SRVAL_A INIT_A $wa RSTREG_PRIORITY_A]]
    set b [dict create $ob [list SRVAL_B INIT_B 0 $pb] \
               $opb [list SRVAL_B INIT_B $wb $pb]]
    set tie_a [expr {$e2 ? {REGCEAREGCE 1 RSTREGARSTREG 0} : {}}]
    set tie_b [expr {$e2 ? {REGCEB 1 RSTREGB 0} : {}}]
    switch -- $port {
        A   { return [dict create props DOA_REG ce REGCEAREGCE \
                          rst RSTREGARSTREG prio RSTREG_PRIORITY_A map $a \
                          ties $tie_a] }
        B   { return [dict create props DOB_REG ce REGCEB \
                          rst RSTREGB prio RSTREG_PRIORITY_B map $b \
                          ties $tie_b] }
        SDP { return [dict create props {DOA_REG DOB_REG} ce REGCEAREGCE \
                          rst RSTREGARSTREG prio RSTREG_PRIORITY_A \
                          map [dict merge $a $b] \
                          ties [concat $tie_a $tie_b]] }
    }
}

# The LOWER RAMB36E1 of a cascade: the driver of CASCADEIN<port>
proc bram_hold::cascade_lower {cell port} {
    set pin [lindex [pins_of $cell "CASCADEIN$port"] 0]
    set drv [driver_pin [pin_net $pin]]
    if {[llength $drv] != 1} { error "no LOWER driving CASCADEIN$port" }
    return [get_cells -of_objects $drv]
}

# Enable term of the hold of a NO_CHANGE port: EN AND (RSTRAM OR NOT (any
# WE bit)). A write in NO_CHANGE mode leaves the output latch as it is, so
# the hold must not load after a write: after a freeze the latch still
# holds the word of the configuration access. A latch reset (RSTRAM) also
# acts during a write (measured on a Basys 3). Returns "" when the port
# never writes (the enable term stays as it is), or a net.
proc bram_hold::nochange_read {cell en rst we} {
    variable counts
    set parent [prop $cell PARENT]
    set wes {}
    set always_writes 0
    foreach p [pins_of $cell $we] {
        set n [pin_net $p]
        set c [const_value $n]
        if {$c eq "0"} { continue }
        if {$c eq "1"} { set always_writes 1; break }
        if {$n ni $wes} { lappend wes $n }
    }
    if {!$always_writes && ![llength $wes]} { return "" }
    set en_net [active_net $parent $cell $en]
    set rst_net [active_net $parent $cell $rst]
    if {$always_writes} {
        # Only a latch reset changes the latch
        return [and_net $parent $en_net $rst_net]
    }
    set n [llength $wes]
    if {$n > 4} { error "more than 4 write enable nets on a NO_CHANGE port" }
    set id [next_id]
    set lname [name_in $parent "bram_hold_rd_lut_$id"]
    set nname [name_in $parent "bram_hold_rd_$id"]
    create_cell -reference "LUT[expr {$n + 2}]" $lname
    # O = I0 AND (I1 OR NOT (I2 OR ... OR I(n+1))), I0 = EN, I1 = RSTRAM
    set init 0
    for {set v 0} {$v < (1 << ($n + 2))} {incr v} {
        if {($v & 1) && (($v & 2) || ($v >> 2) == 0)} {
            set init [expr {$init | (1 << $v)}]
        }
    }
    set_property INIT [format "%d'h%X" [expr {1 << ($n + 2)}] $init] \
        [get_cells $lname]
    connect_net -net $en_net -objects [get_pins "$lname/I0"]
    connect_net -net $rst_net -objects [get_pins "$lname/I1"]
    for {set k 0} {$k < $n} {incr k} {
        connect_net -net [lindex $wes $k] -objects [get_pins "$lname/I[expr {$k + 2}]"]
    }
    create_net $nname
    set out [get_nets $nname]
    connect_net -net $out -objects [get_pins "$lname/O"]
    dict incr counts luts
    return $out
}

# One TDP port of a RAMB18E1/RAMB36E1 (or RAMB18E2/RAMB36E2 with e2)
proc bram_hold::tdp_port {cell port {e2 0}} {
    variable counts
    variable keep_doreg
    if {$port eq "A"} {
        set outs [expr {$e2 ? {DOUTADOUT DOUTPADOUTP} : {DOADO DOPADOP}}]
        set clk CLKARDCLK; set en ENARDEN
    } else {
        set outs [expr {$e2 ? {DOUTBDOUT DOUTPBDOUTP} : {DOBDO DOPBDOP}}]
        set clk CLKBWRCLK; set en ENBWREN
    }
    set en_term [list $cell $en IS_${en}_INVERTED]
    set ext [prop $cell RAM_EXTENSION_$port NONE]
    set nochange [expr {[prop $cell WRITE_MODE_$port WRITE_FIRST] eq "NO_CHANGE"}]
    set conv {}
    if {[prop $cell DO${port}_REG 0] == 1} {
        if {$keep_doreg} {
            dict incr counts skipped_doreg
            return [unprotected "port $port" "DO_REG = 1 kept (-keep_doreg)"]
        }
        if {$ext ne "NONE"} {
            dict incr counts skipped_doreg
            return [unprotected "port $port" "DO_REG = 1 in a cascade\
                                 (RAM_EXTENSION $ext): not converted"]
        }
        set conv [ramb_conv $cell $port]
    }
    set label "port $port"
    if {$nochange && $ext eq "NONE"} {
        # The hold loads only after a read or a latch reset, not after a
        # write
        variable dry_run
        set we [expr {$port eq "A" ? "WEA" : "WEBWE"}]
        set rst [expr {$port eq "A" ? "RSTRAMARSTRAM" : "RSTRAMB"}]
        if {!$dry_run} {
            set rd [nochange_read $cell $en $rst $we]
            if {$rd ne ""} { set en_term [list net $rd] }
        }
        append label " (NO_CHANGE: hold loads on reads only)"
    } elseif {$nochange} {
        append label " (WARNING: NO_CHANGE in a cascade: the hold also\
                       loads after writes; check this port by hand)"
        dict incr counts warnings
    }
    set spec [list $en_term]
    if {$ext eq "UPPER"} {
        # The output mixes both latches of the cascade: the hold loads
        # when either half is enabled
        set lower [cascade_lower $cell $port]
        lappend spec [list $lower $en IS_${en}_INVERTED]
        set label "port $port (cascade UPPER, LOWER $lower)"
    } elseif {$ext eq "LOWER"} {
        set label "port $port (cascade LOWER)"
    }
    return [port $cell $label $outs $clk IS_${clk}_INVERTED $spec $conv]
}

# ------------------------------------------------------------------ pass

# The pass: the options are in the usage at the top of this file. Writes
# the report and returns the counts.
proc bram_hold::run {args} {
    # Start from an empty state: names, shared nets, memories, counts
    variable uid 0
    variable consts
    variable enables
    variable dry_run 0
    variable trust_existing 0
    variable keep_doreg 0
    variable dcache
    variable ecache
    variable cstats
    variable counts
    array unset consts
    array unset enables
    array unset dcache
    array set dcache {}
    array unset ecache
    array set ecache {}
    set cstats [dict create hits 0 misses 0 remembered 0]
    set t0 [clock milliseconds]
    set counts [dict create held_ports 0 hold_ffs 0 enable_ffs 0 \
                    luts 0 converted_ports 0 pipe_ffs 0 unprotected 0 \
                    skipped_doreg 0 skipped_unused 0 \
                    skipped_held 0 skipped_disabled 0 \
                    skipped_other 0 excluded 0 not_hold_pins 0 \
                    mux_loads 0 mux_luts 0 \
                    warnings 0 errors 0]
    # Options
    set report_file bram_hold_pass.rpt
    set exclude {}
    for {set i 0} {$i < [llength $args]} {incr i} {
        switch -- [lindex $args $i] {
            -dry_run        { set dry_run 1 }
            -trust_existing { set trust_existing 1 }
            -keep_doreg     { set keep_doreg 1 }
            -report         { set report_file [lindex $args [incr i]] }
            -exclude        { set exclude [lindex $args [incr i]] }
            default  { error "bram_hold::run: unknown option\
                              [lindex $args $i]" }
        }
    }

    # Each block RAM, FIFO and URAM cell: decide what to do with each of its
    # read ports (one report line for each cell)
    set lines {}
    set cells [get_cells -quiet -hierarchical -filter \
        {IS_PRIMITIVE && (REF_NAME =~ RAMB* || REF_NAME =~ FIFO* || \
         REF_NAME =~ URAM*)}]
    foreach cell $cells {
        set ref [get_property REF_NAME $cell]
        set skip 0
        foreach pattern $exclude {
            if {[string match $pattern [get_property NAME $cell]]} {
                set skip 1
            }
        }
        if {$skip} {
            dict incr counts excluded
            lappend lines "$cell ($ref): excluded"
            continue
        }
        if {[catch {
            set out {}
            switch -- $ref {
                RAMB36E1 - RAMB18E1 {
                    if {[prop $cell RAM_MODE TDP] eq "SDP"} {
                        set conv {}
                        if {[prop $cell DOA_REG 0] == 1} {
                            set conv [ramb_conv $cell SDP]
                        }
                        if {[llength $conv] && $keep_doreg} {
                            dict incr counts skipped_doreg
                            lappend out [unprotected "SDP read port" \
                                "DO_REG = 1 kept (-keep_doreg)"]
                        } else {
                            lappend out [port $cell "SDP read port" \
                                {DOADO DOPADOP DOBDO DOPBDOP SBITERR \
                                 DBITERR RDADDRECC} \
                                CLKARDCLK IS_CLKARDCLK_INVERTED \
                                [list [list $cell ENARDEN \
                                           IS_ENARDEN_INVERTED]] \
                                $conv]
                        }
                    } else {
                        lappend out [tdp_port $cell A]
                        lappend out [tdp_port $cell B]
                    }
                }
                RAMB36E2 - RAMB18E2 {
                    set full [expr {$ref eq "RAMB36E2" ? 72 : 36}]
                    set order "[prop $cell CASCADE_ORDER_A NONE]\
                               [prop $cell CASCADE_ORDER_B NONE]"
                    if {$order ne "NONE NONE"} {
                        dict incr counts skipped_other
                        lappend out "cascade (CASCADE_ORDER $order),\
                                     not changed"
                    } elseif {[prop $cell READ_WIDTH_A 0] == $full} {
                        # Full-width read: both outputs belong to port A
                        set conv {}
                        set why ""
                        if {[prop $cell DOA_REG 0] == 1} {
                            if {$keep_doreg} {
                                set why "DO_REG = 1 kept (-keep_doreg)"
                            } elseif {[is_one [prop $cell EN_ECC_READ \
                                                   FALSE]]} {
                                # The ECC flags have their own register
                                # and reset, and EN_ECC_PIPE adds a stage
                                set why "DO_REG = 1 with ECC read\
                                         (UltraScale: not converted)"
                            } else {
                                set conv [ramb_conv $cell SDP]
                            }
                        }
                        if {$why ne ""} {
                            dict incr counts skipped_doreg
                            lappend out [unprotected "SDP read port" $why]
                        } else {
                            lappend out [port $cell "SDP read port" \
                                {DOUTADOUT DOUTPADOUTP DOUTBDOUT \
                                 DOUTPBDOUTP SBITERR DBITERR RDADDRECC} \
                                CLKARDCLK IS_CLKARDCLK_INVERTED \
                                [list [list $cell ENARDEN \
                                           IS_ENARDEN_INVERTED]] \
                                $conv]
                        }
                    } else {
                        lappend out [tdp_port $cell A 1]
                        lappend out [tdp_port $cell B 1]
                    }
                }
                FIFO36E2 - FIFO18E2 {
                    set mode [prop $cell REGISTER_MODE UNREGISTERED]
                    if {$mode ne "UNREGISTERED"} {
                        dict incr counts skipped_doreg
                        lappend out [unprotected "read port" \
                            "REGISTER_MODE = $mode (UltraScale: not\
                             converted)"]
                    } elseif {[is_one [prop $cell FIRST_WORD_FALL_THROUGH \
                                           FALSE]]} {
                        dict incr counts skipped_other
                        lappend out "read port: FWFT without output\
                                     register, not supported"
                    } else {
                        lappend out [port $cell "read port" \
                            {DOUT DOUTP SBITERR DBITERR} \
                            RDCLK IS_RDCLK_INVERTED \
                            [list [list $cell RDEN IS_RDEN_INVERTED]]]
                    }
                }
                FIFO36E1 - FIFO18E1 {
                    set conv {}
                    if {![is_one [prop $cell EN_SYN FALSE]]} {
                        # Asynchronous and FWFT FIFOs need DO_REG = 1
                        dict incr counts skipped_doreg
                        set fwft [expr {[is_one [prop $cell \
                            FIRST_WORD_FALL_THROUGH FALSE]] ? " FWFT" : ""}]
                        lappend out [unprotected "read port" \
                            "EN_SYN = FALSE$fwft (needs DO_REG = 1): an\
                             SK-RAFT access to its content frames loses one\
                             word while the FIFO holds data"]
                    } elseif {[prop $cell DO_REG 1] == 1 && $keep_doreg} {
                        dict incr counts skipped_doreg
                        lappend out [unprotected "read port" \
                            "DO_REG = 1 kept (-keep_doreg)"]
                    } else {
                        if {[prop $cell DO_REG 1] == 1} {
                            set w [expr {$ref eq "FIFO36E1" ? 64 : 32}]
                            set conv [dict create props DO_REG ce REGCE \
                                rst RSTREG prio "" \
                                map [dict create DO {SRVAL INIT 0 ""} \
                                         DOP [list SRVAL INIT $w ""]]]
                        }
                        lappend out [port $cell "read port" \
                            {DO DOP SBITERR DBITERR} \
                            RDCLK IS_RDCLK_INVERTED \
                            [list [list $cell RDEN IS_RDEN_INVERTED]] \
                            $conv]
                    }
                }
                default {
                    dict incr counts skipped_other
                    lappend out "$ref not supported, not changed"
                }
            }
            lappend lines "$cell ($ref): [join $out {; }]"
        } msg]} {
            dict incr counts errors
            lappend lines "$cell ($ref): ERROR $msg"
        }
    }

    # The report: the counts, then one line for each cell
    set mode [expr {$dry_run ? { (dry run)} : {}}]
    if {$trust_existing} { append mode " (trust existing)" }
    if {$keep_doreg} { append mode " (keep DO_REG)" }
    set head [list "BRAM hold pass$mode" \
        "  block RAM cells:          [llength $cells]" \
        "  ports held:               [dict get $counts held_ports]" \
        "  hold FFs:                 [dict get $counts hold_ffs]" \
        "  enable FFs / LUTs:        [dict get $counts enable_ffs] /\
                                     [dict get $counts luts]" \
        "  ports converted, DO_REG 1 to 0: [dict get $counts converted_ports]\
           ([dict get $counts pipe_ffs] output register FFs)" \
        "  ports NOT PROTECTED:      [dict get $counts unprotected]" \
        "  ports skipped, DO_REG = 1: [dict get $counts skipped_doreg]" \
        "  ports skipped, no loads:  [dict get $counts skipped_unused]" \
        "  ports skipped, held:      [dict get $counts skipped_held]" \
        "  ports skipped, disabled:  [dict get $counts skipped_disabled]" \
        "  cells not changed:        [dict get $counts skipped_other]" \
        "  cells excluded:           [dict get $counts excluded]" \
        "  pins on non-hold opposite-edge FFs (protected):\
                                     [dict get $counts not_hold_pins]" \
        "  opposite-edge loads / DO-hold mux LUTs:\
                                     [dict get $counts mux_loads] /\
                                     [dict get $counts mux_luts]" \
        "  clock level warnings:     [dict get $counts warnings]" \
        "  errors:                   [dict get $counts errors]" ""]
    set text [join [concat $head $lines] "\n"]
    set f [open $report_file w]
    puts $f $text
    close $f
    puts $text
    puts "bram_hold: [expr {([clock milliseconds] - $t0) / 1000.0}] s,\
          driver lookups $cstats"
    # After the edits, check that each remembered driver is still correct
    if {!$dry_run} {
        set bad [cache_audit]
        puts "bram_hold: cache audit: [array size dcache] remembered nets,\
              $bad differ"
        if {$bad} {
            error "bram_hold: $bad remembered net drivers changed during the\
                   pass. The netlist may be wrong: do not use it, and\
                   report this error"
        }
    }
    return $counts
}
