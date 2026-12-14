-- SPDX-License-Identifier: Apache-2.0
-- Copyright (C) 2026 SOLIDKOSMOS S.A.
--
-- targeted_top for the Trenz TE0841-02 (xcku040) on the TE0703-06 carrier.
--
-- The board clock of the TE0841 is a 200 MHz LVDS oscillator (U11) that runs
-- only while EN_OSC is 1. This wrapper gives targeted_top that clock:
--
--   clk_i_p/clk_i_n (200 MHz LVDS) -> IBUFDS
--     -> targeted_top.clk_i (clk_freq = 200, g_family = ULTRASCALE)
--
-- targeted_top itself is the design of get_started/hw, unchanged. The
-- heartbeats go to the VG96 connector J1 of the TE0703, pins A6 and A7
-- (hw/xdc/te0841).

library ieee;
use ieee.std_logic_1164.all;

library unisim;
use unisim.vcomponents.all;

entity targeted_top_te0841 is
  Port (
    clk_i_p : in  std_ulogic;  -- 200 MHz board clock, LVDS (U11)
    clk_i_n : in  std_ulogic;
    en_osc  : out std_ulogic;  -- enable of oscillator U11
    -- J1 of the TE0703: data_o(1) = fast heartbeat (A6), data_o(0) = slow (A7)
    data_o  : out std_ulogic_vector(1 downto 0)
  );
end targeted_top_te0841;

architecture Structure of targeted_top_te0841 is

    component targeted_top is
      Generic (
        g_family : string := "7SERIES";
        clk_freq : integer range 1 to 400 := 100
      );
      Port (
        clk_i  : in  std_ulogic;
        data_o : out std_ulogic_vector(1 downto 0)
      );
    end component;

    signal sys_clk : std_ulogic;

begin

    en_osc <= '1';

    clk_ibufds : IBUFDS
      port map (
        I  => clk_i_p,
        IB => clk_i_n,
        O  => sys_clk
      );

    targeted_inst : targeted_top
      generic map (g_family => "ULTRASCALE", clk_freq => 200)
      port map (clk_i => sys_clk, data_o => data_o);

end Structure;
