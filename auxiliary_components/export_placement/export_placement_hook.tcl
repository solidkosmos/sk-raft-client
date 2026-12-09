# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 SOLIDKOSMOS S.A.
#
# STEPS.WRITE_BITSTREAM.TCL.PRE hook: writes the placement export of the
# routed design, before write_bitstream. The file is
# <top>_placement.json in the implementation run directory, next to the
# <top>.bit that write_bitstream writes. The export only reads the design,
# so the bitstream does not change.
#
# An error in the export stops the run before write_bitstream. Thus, each
# bitstream of the flow has its placement export.
source [file join [file dirname [file normalize [info script]]] \
            export_placement.tcl]
export_placement::write [file join [pwd] \
    "[get_property TOP [current_design]]_placement.json"]
