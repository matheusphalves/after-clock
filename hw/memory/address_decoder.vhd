library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Decodificador de endereços (lógica combinacional).
-- Seleciona exatamente um alvo (ROM, RAM ou E/S) conforme o mapa de
-- notes/isa-e-mapa-memoria.md e só ativa o alvo quando há requisição de
-- leitura ou escrita.
--
-- Mapa de memória:
--   0x00-0x7F  ROM  (boot/monitor em 0x00-0x3F; imagens de aplicação em 0x40-0x7F)
--   0x80-0xDF  RAM  (código 0x80-0xBF; dados 0xC0-0xDF)
--   0xE0-0xE3  E/S  (UART 0xE0-0xE1; GPIO 0xE2-0xE3)
--   0xE4-0xFF  reservado: nenhum alvo é selecionado
entity address_decoder is
    port (
        -- Entradas:
        -- mar_addr: endereço de 8 bits vindo do MAR.
        -- mem_read: requisição de leitura (grupo MEM_CTRL da unidade de controle).
        -- mem_write: requisição de escrita (grupo MEM_CTRL da unidade de controle).
        mar_addr  : in  std_logic_vector(7 downto 0);
        mem_read  : in  std_logic;
        mem_write : in  std_logic;

        -- Saídas (no máximo uma ativa por vez):
        -- rom_ce: habilita a ROM. Somente leitura: escrita em ROM é ignorada.
        -- ram_ce: habilita a RAM (ram_256x8.enable) em leitura ou escrita.
        -- io_sel: habilita os registradores de E/S em leitura ou escrita.
        rom_ce    : out std_logic;
        ram_ce    : out std_logic;
        io_sel    : out std_logic
    );
end entity address_decoder;

architecture rtl of address_decoder is
    constant ROM_LAST  : unsigned(7 downto 0) := x"7F";
    constant RAM_FIRST : unsigned(7 downto 0) := x"80";
    constant RAM_LAST  : unsigned(7 downto 0) := x"DF";
    constant IO_FIRST  : unsigned(7 downto 0) := x"E0";
    constant IO_LAST   : unsigned(7 downto 0) := x"E3";

    signal addr    : unsigned(7 downto 0);
    signal request : std_logic;
begin
    addr    <= unsigned(mar_addr);
    request <= mem_read or mem_write;

    -- A ROM só responde a leitura; uma escrita no intervalo da ROM não ativa alvo algum.
    rom_ce <= '1' when addr <= ROM_LAST and mem_read = '1' else '0';

    ram_ce <= '1' when addr >= RAM_FIRST and addr <= RAM_LAST and request = '1' else '0';

    io_sel <= '1' when addr >= IO_FIRST and addr <= IO_LAST and request = '1' else '0';
end architecture rtl;
