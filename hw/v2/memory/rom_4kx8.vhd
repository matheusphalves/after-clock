library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.rom_image_pkg.all;

-- ROM síncrona de 4096 x 8 (endereços 0x0000-0x0FFF). Mesma temporização da RAM:
-- leitura registrada (dado disponível 1 ciclo depois). Conteúdo: ROM_IMAGE, gerado
-- pelo montador (sw/tools/asm.py) em rom_image_pkg.vhd.
entity rom_4kx8 is
    port (
        clk      : in  std_logic;
        rom_ce   : in  std_logic;
        mar_addr : in  std_logic_vector(15 downto 0); -- só os 12 bits baixos contam
        rom_data : out std_logic_vector(7 downto 0)
    );
end entity rom_4kx8;

architecture rtl of rom_4kx8 is
    signal data_reg : std_logic_vector(7 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if rom_ce = '1' then
                data_reg <= ROM_IMAGE(to_integer(unsigned(mar_addr(11 downto 0))));
            end if;
        end if;
    end process;

    rom_data <= data_reg;
end architecture rtl;
