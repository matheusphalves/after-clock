library ieee;
use ieee.std_logic_1164.all;

-- Registrador de endereço de memória de 16 bits (CPU v2).
-- Recebe o endereço já escolhido pelo addr_mux e o mantém estável para as memórias.
entity memory_address_register16 is
    port (
        clk      : in  std_logic;
        reset    : in  std_logic; -- síncrono, ativo em '1'
        mar_load : in  std_logic; -- captura mar_in na borda de subida
        mar_in   : in  std_logic_vector(15 downto 0);
        mar_addr : out std_logic_vector(15 downto 0)
    );
end entity memory_address_register16;

architecture rtl of memory_address_register16 is
    signal mar_reg : std_logic_vector(15 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                mar_reg <= (others => '0');
            elsif mar_load = '1' then
                mar_reg <= mar_in;
            end if;
        end if;
    end process;

    mar_addr <= mar_reg;
end architecture rtl;
