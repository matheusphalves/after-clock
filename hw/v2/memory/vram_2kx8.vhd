library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Memória de vídeo: 2048 x 8 com duas portas e um único clock.
--   Porta A (CPU):  leitura/escrita, leitura registrada (1 ciclo de latência).
--   Porta B (vídeo): somente leitura, leitura registrada.
-- Cada byte é o código de caractere de uma célula do texto 40x30.
entity vram_2kx8 is
    port (
        clk    : in  std_logic;
        -- porta A (CPU)
        a_ce   : in  std_logic;
        a_we   : in  std_logic;
        a_addr : in  std_logic_vector(10 downto 0);
        a_din  : in  std_logic_vector(7 downto 0);
        a_dout : out std_logic_vector(7 downto 0);
        -- porta B (gerador de vídeo)
        b_addr : in  std_logic_vector(10 downto 0);
        b_dout : out std_logic_vector(7 downto 0)
    );
end entity vram_2kx8;

architecture rtl of vram_2kx8 is
    type ram_type is array (0 to 2047) of std_logic_vector(7 downto 0);
    signal ram    : ram_type := (others => x"20"); -- inicia com espaços
    signal a_reg  : std_logic_vector(7 downto 0) := (others => '0');
    signal b_reg  : std_logic_vector(7 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if a_ce = '1' then
                if a_we = '1' then
                    ram(to_integer(unsigned(a_addr))) <= a_din;
                end if;
                a_reg <= ram(to_integer(unsigned(a_addr)));
            end if;
            b_reg <= ram(to_integer(unsigned(b_addr)));
        end if;
    end process;

    a_dout <= a_reg;
    b_dout <= b_reg;
end architecture rtl;
