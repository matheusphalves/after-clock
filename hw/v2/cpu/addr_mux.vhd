library ieee;
use ieee.std_logic_1164.all;
use work.bus_sel_v2_pkg.all;

-- Multiplexador do endereço que entra no MAR (combinacional).
entity addr_mux is
    port (
        addr_sel : in  std_logic_vector(1 downto 0); -- ADDR_PC / HL / SP / IMM
        pc       : in  std_logic_vector(15 downto 0);
        hl       : in  std_logic_vector(15 downto 0);
        sp       : in  std_logic_vector(15 downto 0);
        imm16    : in  std_logic_vector(15 downto 0);
        addr_out : out std_logic_vector(15 downto 0)
    );
end entity addr_mux;

architecture rtl of addr_mux is
begin
    with addr_sel select
        addr_out <= pc    when ADDR_PC,
                    hl    when ADDR_HL,
                    sp    when ADDR_SP,
                    imm16 when others; -- ADDR_IMM
end architecture rtl;
