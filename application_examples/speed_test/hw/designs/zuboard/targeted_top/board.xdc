## SPDX-License-Identifier: Apache-2.0
## Copyright (C) 2026 SOLIDKOSMOS S.A.

## ZUBoard 1CG (xczu1cg-sbva484-1-e) constraints for targeted_top, PL only.
## Top: targeted_top_zuboard (hw/src/targeted_top_zuboard.vhd). The clock is
## the internal configuration oscillator (STARTUPE3.CFGMCLK, about 50 MHz),
## multiplied to 100 MHz by an MMCM. The ZUBoard has no PL oscillator.

## CFGMCLK: about 50 MHz. The MMCM and the PLL of targeted_top derive their
## clocks from it.
create_clock -name cfgmclk -period 20.000 [get_pins startup_inst/CFGMCLK]

## Heartbeat LEDs (data_o[1]=fast, data_o[0]=slow): RGB LED 1, blue and
## green (HD bank, 1.8 V). Pins from the Avnet board files (zub1cg/1.2).
set_property -dict { PACKAGE_PIN B6 IOSTANDARD LVCMOS18 } [get_ports {data_o[1]}]
set_property -dict { PACKAGE_PIN B5 IOSTANDARD LVCMOS18 } [get_ports {data_o[0]}]

## Configuration options. The PS or JTAG configures the PL: no CONFIG_MODE
## or CONFIGRATE.
set_property BITSTREAM.GENERAL.COMPRESS FALSE [current_design]
set_property BITSTREAM.READBACK.SECURITY NONE [current_design]

## Write the EBD file
set_property BITSTREAM.SEU.ESSENTIALBITS YES [current_design]
## Add a CRC to each configuration frame.
set_property BITSTREAM.GENERAL.PERFRAMECRC YES [current_design]

## Pblocks: the same sizes as on the Basys 3 (4 x 9 and 4 x 10 slices),
## inside the 26 slice columns of the xczu1cg.
create_pblock pblock_fast_heartbeat
add_cells_to_pblock [get_pblocks pblock_fast_heartbeat] [get_cells -quiet -hier -filter {NAME =~ */fast_heartbeat}]
resize_pblock [get_pblocks pblock_fast_heartbeat] -add {SLICE_X14Y50:SLICE_X17Y58}
set_property EXCLUDE_PLACEMENT 1 [get_pblocks pblock_fast_heartbeat]

create_pblock pblock_slow_heartbeat
add_cells_to_pblock [get_pblocks pblock_slow_heartbeat] [get_cells -quiet -hier -filter {NAME =~ */slow_heartbeat}]
resize_pblock [get_pblocks pblock_slow_heartbeat] -add {SLICE_X20Y60:SLICE_X23Y69}
set_property EXCLUDE_PLACEMENT 1 [get_pblocks pblock_slow_heartbeat]
