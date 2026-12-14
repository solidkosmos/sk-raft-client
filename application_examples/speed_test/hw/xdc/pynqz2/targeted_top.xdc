## SPDX-License-Identifier: Apache-2.0
## Copyright (C) 2026 SOLIDKOSMOS S.A.

## PYNQ-Z2 (xc7z020clg400-1) constraints for targeted_top, PL only.

## Clock: the 125 MHz PL clock (sysclk, H16). Build with clk_freq = 125.
set_property -dict { PACKAGE_PIN H16 IOSTANDARD LVCMOS33 } [get_ports clk_i]
create_clock -add -name sys_clk_pin -period 8.000 -waveform {0 4} [get_ports clk_i]

## Heartbeat LEDs (data_o[1]=fast, data_o[0]=slow): LD1 and LD0
set_property -dict { PACKAGE_PIN P14 IOSTANDARD LVCMOS33 } [get_ports {data_o[1]}]
set_property -dict { PACKAGE_PIN R14 IOSTANDARD LVCMOS33 } [get_ports {data_o[0]}]

## Configuration options. The PS or JTAG configures the PL: no CONFIG_MODE
## or CONFIGRATE.
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
set_property BITSTREAM.GENERAL.COMPRESS FALSE [current_design]
set_property BITSTREAM.READBACK.SECURITY NONE [current_design]

## Write the EBD file
set_property BITSTREAM.SEU.ESSENTIALBITS YES [current_design]
## Add a CRC to each configuration frame.
set_property BITSTREAM.GENERAL.PERFRAMECRC YES [current_design]

## Pblocks: the same ranges as on the Basys 3. They exist on the xc7z020
## (clock region X1Y1).
create_pblock pblock_fast_heartbeat
add_cells_to_pblock [get_pblocks pblock_fast_heartbeat] [get_cells -quiet [list fast_heartbeat]]
resize_pblock [get_pblocks pblock_fast_heartbeat] -add {SLICE_X54Y91:SLICE_X57Y99}
set_property EXCLUDE_PLACEMENT 1 [get_pblocks pblock_fast_heartbeat]

create_pblock pblock_slow_heartbeat
add_cells_to_pblock [get_pblocks pblock_slow_heartbeat] [get_cells -quiet [list slow_heartbeat]]
resize_pblock [get_pblocks pblock_slow_heartbeat] -add {SLICE_X62Y56:SLICE_X65Y65}
set_property EXCLUDE_PLACEMENT 1 [get_pblocks pblock_slow_heartbeat]
