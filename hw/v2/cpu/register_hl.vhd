library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Par de registradores HL de 16 bits, usado como ponteiro de memória (CPU v2).
-- Prioridade: reset > load16 > inc > dec.
entity register_hl is
    port (
        clk    : in  std_logic;
        reset  : in  std_logic; -- síncrono, ativo em '1' (HL = 0x0000)
        load16 : in  std_logic; -- HL <- value16
        value16: in  std_logic_vector(15 downto 0);
        inc    : in  std_logic; -- HL <- HL + 1
        dec    : in  std_logic; -- HL <- HL - 1
        hl     : out std_logic_vector(15 downto 0)
    );
end entity register_hl;

architecture rtl of register_hl is
    signal hl_reg : unsigned(15 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                hl_reg <= (others => '0');
            elsif load16 = '1' then
                hl_reg <= unsigned(value16);
            elsif inc = '1' then
                hl_reg <= hl_reg + 1;
            elsif dec = '1' then
                hl_reg <= hl_reg - 1;
            end if;
        end if;
    end process;

    hl <= std_logic_vector(hl_reg);
end architecture rtl;
