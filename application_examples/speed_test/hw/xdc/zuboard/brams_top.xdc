## SPDX-License-Identifier: Apache-2.0
## Copyright (C) 2026 SOLIDKOSMOS S.A.

## ZUBoard 1CG (xczu1cg-sbva484-1-e) constraints for brams_top, PL only.
## Top: brams_top_zuboard (hw/src/brams_top_zuboard.vhd). The clock is the
## internal configuration oscillator (STARTUPE3.CFGMCLK, about 50 MHz),
## multiplied to 100 MHz by an MMCM. The ZUBoard has no PL oscillator.

## CFGMCLK: about 50 MHz. The MMCM and the PLL of brams_top derive their
## clocks from it.
create_clock -name cfgmclk -period 20.000 [get_pins startup_inst/CFGMCLK]

## ECC correction LED: RGB LED 1, green (HD bank, 1.8 V). Pin from the
## Avnet board files (zub1cg/1.2).
set_property -dict { PACKAGE_PIN B5 IOSTANDARD LVCMOS18 } [get_ports led_o]

## The BSCAN TCK clocks (JTAG at up to 15 MHz).
create_clock -add -name bscan_clk_u1 -period 66.667 -waveform {0 33.333} \
  [get_pins -of_objects [get_cells -hierarchical -filter {NAME =~ */bscan_u1*/tck_BUFG_inst}] -filter {REF_PIN_NAME==O}]
create_clock -add -name bscan_clk_u2 -period 66.667 -waveform {0 33.333} \
  [get_pins -of_objects [get_cells -hierarchical -filter {NAME =~ */bscan_u2*/tck_BUFG_inst}] -filter {REF_PIN_NAME==O}]
create_clock -add -name bscan_clk_u3 -period 66.667 -waveform {0 33.333} \
  [get_pins -of_objects [get_cells -hierarchical -filter {NAME =~ */bscan_u3*/tck_BUFG_inst}] -filter {REF_PIN_NAME==O}]
create_clock -add -name bscan_clk_u4 -period 66.667 -waveform {0 33.333} \
  [get_pins -of_objects [get_cells -hierarchical -filter {NAME =~ */bscan_u4*/tck_BUFG_inst}] -filter {REF_PIN_NAME==O}]
set_clock_groups -asynchronous \
  -group [get_clocks -include_generated_clocks cfgmclk] \
  -group [get_clocks {bscan_clk_u1 bscan_clk_u2 bscan_clk_u3 bscan_clk_u4}]

## Configuration options. The PS or JTAG configures the PL: no CONFIG_MODE
## or CONFIGRATE.
set_property BITSTREAM.GENERAL.COMPRESS FALSE [current_design]
set_property BITSTREAM.READBACK.SECURITY NONE [current_design]

## Write the EBD file
set_property BITSTREAM.SEU.ESSENTIALBITS YES [current_design]
## Add a CRC to each configuration frame.
set_property BITSTREAM.GENERAL.PERFRAMECRC YES [current_design]

## Pblock: the BRAM of the design on one RAMB36 site, as on the other boards.
create_pblock pblock_soft_sec_bram
add_cells_to_pblock [get_pblocks pblock_soft_sec_bram] \
  [get_cells -quiet -hierarchical -filter {NAME =~ */soft_sec_bram}]
resize_pblock [get_pblocks pblock_soft_sec_bram] -add {RAMB18_X1Y20:RAMB18_X1Y21 \
                                                    RAMB36_X1Y10:RAMB36_X1Y10 \
}
set_property EXCLUDE_PLACEMENT 1 [get_pblocks pblock_soft_sec_bram]

## Exclude the BRAMs from power optimization (BRAM hold pass, requirement 4).
set_power_opt -exclude_cells [get_cells -hierarchical -filter {REF_NAME =~ RAMB*}]
