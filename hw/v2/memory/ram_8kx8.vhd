library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- RAM síncrona de 8192 x 8 (endereços 0x4000-0x5FFF no mapa). Sem reset:
-- o conteúdo sobrevive ao reset da CPU. Leitura registrada (1 ciclo de latência).
entity ram_8kx8 is
    port (
        clk           : in  std_logic;
        enable        : in  std_logic;
        write_enabled : in  std_logic; -- '1' grava data_in; '0' lê
        mar_addr_in   : in  std_logic_vector(15 downto 0); -- só os 13 bits baixos contam
        data_in       : in  std_logic_vector(7 downto 0);
        data_out      : out std_logic_vector(7 downto 0)
    );
end entity ram_8kx8;

architecture rtl of ram_8kx8 is
    type ram_type is array (0 to 8191) of std_logic_vector(7 downto 0);
    signal ram      : ram_type;
    signal data_reg : std_logic_vector(7 downto 0) := (others => '0');
begin
    process (clk)
        variable idx : integer range 0 to 8191;
    begin
        if rising_edge(clk) then
            if enable = '1' then
                idx := to_integer(unsigned(mar_addr_in(12 downto 0)));
                if write_enabled = '1' then
                    ram(idx) <= data_in;
                else
                    data_reg <= ram(idx);
                end if;
            end if;
        end if;
    end process;

    data_out <= data_reg;
end architecture rtl;
