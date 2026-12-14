## SPDX-License-Identifier: Apache-2.0
## Copyright (C) 2026 SOLIDKOSMOS S.A.

## Trenz TE0841-02 (xcku040-sfva784-1-i) on the TE0703-06 carrier: constraints
## for targeted_top. Top: targeted_top_te0841 (hw/src/targeted_top_te0841.vhd):
## the 200 MHz LVDS board clock through an IBUFDS, the oscillator enable, and
## targeted_top unchanged (g_family = ULTRASCALE, clk_freq = 200).

## Configuration bank voltage of the TE0841
set_property CFGBVS GND [current_design]
set_property CONFIG_VOLTAGE 1.8 [current_design]

## Clock: 200 MHz oscillator U11, differential, no internal termination.
set_property -dict {PACKAGE_PIN R25 IOSTANDARD LVDS} [get_ports clk_i_p]
set_property -dict {PACKAGE_PIN R26 IOSTANDARD LVDS} [get_ports clk_i_n]
set_property DIFF_TERM_ADV TERM_NONE [get_ports clk_i_p]
set_property DIFF_TERM_ADV TERM_NONE [get_ports clk_i_n]
create_clock -period 5.000 -name sysclk_200 [get_ports clk_i_p]

## Enable of oscillator U11 (EN_OSC, bank 65, 3.3 V). The oscillator operates
## only when this pin is 1.
set_property -dict {PACKAGE_PIN AF24 IOSTANDARD LVCMOS33} [get_ports en_osc]

## Heartbeats (data_o[1] = fast, data_o[0] = slow) on the VG96 connector J1
## of the TE0703-06 carrier:
##
##   data_o[1]  AC13  B64_L13_P  TE0841 JM1-77  TE0703 JB1-78 (B35_L12_P)  J1 pin A6
##   data_o[0]  AC12  B64_L13_N  TE0841 JM1-75  TE0703 JB1-76 (B35_L12_N)  J1 pin A7
##
## From the schematics SCH-TE0841-01-040-1C (bank 64 and B2B pages) and
## SCH-TE0703-06 (B2B and VG connector pages); the B2B connectors swap the
## odd and even pins between module and carrier. Bank 64 (HR) gets its VCCO
## from VCCIOA of the carrier, which also supplies these pins of J1. The
## 3-pin header J5 of the TE0703 sets VCCIOA: jumper on 1-2 = 3.3 V
## (LVCMOS33, below), on 2-3 = 1.8 V (change the IOSTANDARD to LVCMOS18).
set_property -dict {PACKAGE_PIN AC13 IOSTANDARD LVCMOS33} [get_ports {data_o[1]}]
set_property -dict {PACKAGE_PIN AC12 IOSTANDARD LVCMOS33} [get_ports {data_o[0]}]

## Bitstream settings for SK-RAFT: readback is allowed, the EBD file
## (essential bits) is written, and each frame has a CRC.
set_property BITSTREAM.GENERAL.COMPRESS FALSE [current_design]
set_property BITSTREAM.READBACK.SECURITY NONE [current_design]
set_property BITSTREAM.SEU.ESSENTIALBITS YES [current_design]
set_property BITSTREAM.GENERAL.PERFRAMECRC YES [current_design]
set_property BITSTREAM.CONFIG.UNUSEDPIN PULLUP [current_design]

## Pblocks: the same sizes as on the Basys 3 (4 x 9 and 4 x 10 slices), in
## one clock region of the xcku040. The speed test injects into
## pblock_fast_heartbeat and excludes both.
create_pblock pblock_fast_heartbeat
add_cells_to_pblock [get_pblocks pblock_fast_heartbeat] [get_cells -quiet -hier -filter {NAME =~ */fast_heartbeat}]
resize_pblock [get_pblocks pblock_fast_heartbeat] -add {SLICE_X40Y60:SLICE_X43Y68}
set_property EXCLUDE_PLACEMENT 1 [get_pblocks pblock_fast_heartbeat]

create_pblock pblock_slow_heartbeat
add_cells_to_pblock [get_pblocks pblock_slow_heartbeat] [get_cells -quiet -hier -filter {NAME =~ */slow_heartbeat}]
resize_pblock [get_pblocks pblock_slow_heartbeat] -add {SLICE_X40Y75:SLICE_X43Y84}
set_property EXCLUDE_PLACEMENT 1 [get_pblocks pblock_slow_heartbeat]
