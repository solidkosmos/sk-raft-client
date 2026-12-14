-- SPDX-License-Identifier: Apache-2.0
-- Copyright (C) 2026 SOLIDKOSMOS S.A.
--
-- brams_top for the ZUBoard 1CG, in the PL only.
--
-- The ZUBoard 1CG has no oscillator on a PL pin: its clocks go to the PS.
-- This wrapper gives brams_top a clock without the PS:
--
--   STARTUPE3.CFGMCLK (internal configuration oscillator, about 50 MHz)
--     -> MMCME4_BASE (50 MHz x 24 / 12 = 100 MHz, VCO 1200 MHz)
--     -> brams_top.clk_i (clk_freq = 100, g_family = ULTRASCALEPLUS)
--
-- The MMCM is needed because the PLL of brams_top (clk_gen_wrapper, PLLE4)
-- needs an input of at least 70 MHz on UltraScale+. brams_top itself is the
-- design of get_started/hw, unchanged.

library ieee;
use ieee.std_logic_1164.all;

library unisim;
use unisim.vcomponents.all;

entity brams_top_zuboard is
  Port (
    -- RGB LED 1 of the ZUBoard (green): on if the ECC decoder corrected a
    -- bit in one of the 3 bytes of the word that the design reads.
    led_o : out std_ulogic
  );
end brams_top_zuboard;

architecture Structure of brams_top_zuboard is

    component brams_top is
      Generic (
        g_family : string := "7SERIES";
        clk_freq : integer range 1 to 400 := 100
      );
      Port (
        clk_i  : in  std_ulogic;
        data_o : out std_ulogic_vector(3 downto 0)
      );
    end component;

    signal cfgmclk, clk_fb, clk_100_unbuf, clk_100 : std_logic;
    signal flags : std_ulogic_vector(3 downto 0);

begin

    -- The internal configuration oscillator. The other ports keep the
    -- configuration logic as it is (no GSR, no GTS, no user CCLK or DONE).
    startup_inst : STARTUPE3
      generic map (PROG_USR => "FALSE", SIM_CCLK_FREQ => 0.0)
      port map (
        CFGCLK    => open,
        CFGMCLK   => cfgmclk,
        DI        => open,
        EOS       => open,
        PREQ      => open,
        DO        => "0000",
        DTS       => "1111",
        FCSBO     => '1',
        FCSBTS    => '1',
        GSR       => '0',
        GTS       => '0',
        KEYCLEARB => '1',
        PACK      => '0',
        USRCCLKO  => '0',
        USRCCLKTS => '1',
        USRDONEO  => '1',
        USRDONETS => '1'
      );

    mmcm_inst : MMCME4_BASE
      generic map (
        CLKIN1_PERIOD    => 20.0,   -- 50 MHz
        DIVCLK_DIVIDE    => 1,
        CLKFBOUT_MULT_F  => 24.0,   -- VCO 1200 MHz
        CLKOUT0_DIVIDE_F => 12.0    -- 100 MHz
      )
      port map (
        CLKIN1   => cfgmclk,
        CLKFBIN  => clk_fb,
        CLKFBOUT => clk_fb,
        CLKOUT0  => clk_100_unbuf,
        RST      => '0',
        PWRDWN   => '0',
        LOCKED   => open
      );

    bufg_inst : BUFG port map (I => clk_100_unbuf, O => clk_100);

    brams_inst : brams_top
      generic map (g_family => "ULTRASCALEPLUS", clk_freq => 100)
      port map (clk_i => clk_100, data_o => flags);

    -- One LED for the 3 correction flags (flags(3) is always 0).
    led_o <= flags(0) or flags(1) or flags(2);

end Structure;
