## SPDX-License-Identifier: Apache-2.0
## Copyright (C) 2026 SOLIDKOSMOS S.A.

## Trenz TE0841-02 (xcku040-sfva784-1-i) constraints for brams_top:
## BRAM with byte-lane Hamming SEC, driven over BSCAN.

## The top is the board wrapper brams_top_te0841
## (sources_1/boards/te0841/). The brams_top cells are in brams_inst, thus
## the cell queries below use -hierarchical.

## Configuration bank voltage of the TE0841
set_property CFGBVS GND [current_design]
set_property CONFIG_VOLTAGE 1.8 [current_design]

## Clock: 200 MHz oscillator U11, differential, no internal termination.
## brams_top makes its design clock from it with the PLL of clk_gen_wrapper.
set_property -dict {PACKAGE_PIN R25 IOSTANDARD LVDS} [get_ports clk_i_p]
set_property -dict {PACKAGE_PIN R26 IOSTANDARD LVDS} [get_ports clk_i_n]
set_property DIFF_TERM_ADV TERM_NONE [get_ports clk_i_p]
set_property DIFF_TERM_ADV TERM_NONE [get_ports clk_i_n]
create_clock -period 5.000 -name sysclk_200 [get_ports clk_i_p]

## Enable of oscillator U11 (EN_OSC). The oscillator operates only when this
## pin is 1.
set_property -dict {PACKAGE_PIN AF24 IOSTANDARD LVCMOS33} [get_ports en_osc]

## TCK goes through a BUFG and is a separate clock domain (JTAG rate of about
## 15 MHz)
create_clock -add -name bscan_clk_u1 -period 66.667 -waveform {0 33.333} \
  [get_pins -of_objects [get_cells -hierarchical -filter {NAME =~ */bscan_u1*/tck_BUFG_inst}] -filter {REF_PIN_NAME==O}]
create_clock -add -name bscan_clk_u2 -period 66.667 -waveform {0 33.333} \
  [get_pins -of_objects [get_cells -hierarchical -filter {NAME =~ */bscan_u2*/tck_BUFG_inst}] -filter {REF_PIN_NAME==O}]
create_clock -add -name bscan_clk_u3 -period 66.667 -waveform {0 33.333} \
  [get_pins -of_objects [get_cells -hierarchical -filter {NAME =~ */bscan_u3*/tck_BUFG_inst}] -filter {REF_PIN_NAME==O}]
create_clock -add -name bscan_clk_u4 -period 66.667 -waveform {0 33.333} \
  [get_pins -of_objects [get_cells -hierarchical -filter {NAME =~ */bscan_u4*/tck_BUFG_inst}] -filter {REF_PIN_NAME==O}]

## The board clock and the PLL clock that comes from it are asynchronous to
## the TCK domains
set_clock_groups -asynchronous \
  -group [get_clocks -include_generated_clocks sysclk_200] \
  -group [get_clocks {bscan_clk_u1 bscan_clk_u2 bscan_clk_u3 bscan_clk_u4}]

## Bitstream settings for SK-RAFT: readback is allowed, the EBD file
## (essential bits) is written, and each frame has a CRC.
set_property BITSTREAM.GENERAL.COMPRESS FALSE [current_design]
set_property BITSTREAM.READBACK.SECURITY NONE [current_design]
set_property BITSTREAM.SEU.ESSENTIALBITS YES [current_design]
set_property BITSTREAM.GENERAL.PERFRAMECRC YES [current_design]
set_property BITSTREAM.CONFIG.UNUSEDPIN PULLUP [current_design]

## Note: This file does not use the Basys 3 or ZedBoard pblocks, because
## their ranges are specific to those devices. The pblock below uses a
## range of the xcku040.

## Pblock: isolate the BRAM (soft_sec_bram) for pblock-confined fault injection
create_pblock pblock_soft_sec_bram
add_cells_to_pblock [get_pblocks pblock_soft_sec_bram] \
  [get_cells -quiet -hierarchical -filter {NAME =~ */soft_sec_bram}]
resize_pblock [get_pblocks pblock_soft_sec_bram] -add {RAMB18_X4Y40:RAMB18_X4Y41 \
                                                    RAMB36_X4Y20:RAMB36_X4Y20 \
}
set_property EXCLUDE_PLACEMENT 1 [get_pblocks pblock_soft_sec_bram]

## Exclude the BRAMs from power optimization. Otherwise, Vivado adds
## gating logic to the BRAM enables.
set_power_opt -exclude_cells [get_cells -hierarchical -filter {REF_NAME =~ RAMB*}]
