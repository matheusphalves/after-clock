library ieee;
use ieee.std_logic_1164.all;

-- Decodificador de endereços da CPU v2 (combinacional, endereços de 16 bits).
-- Liga no máximo um alvo, e só quando há pedido de leitura ou escrita.
--
--   0x0000-0x0FFF  ROM  (4 KB; somente leitura: escrita não liga nada)
--   0x4000-0x5FFF  RAM  (8 KB)
--   0x8000-0x87FF  VRAM (janela de 2 KB; o texto 40x30 usa os primeiros 1200 bytes)
--   0xF000-0xF007  E/S  (UART, GPIO, PS/2, áudio, vídeo)
--   demais         nenhum alvo (leitura devolve 0x00)
entity address_decoder_v2 is
    port (
        mar_addr  : in  std_logic_vector(15 downto 0);
        mem_read  : in  std_logic;
        mem_write : in  std_logic;
        rom_ce    : out std_logic;
        ram_ce    : out std_logic;
        vram_ce   : out std_logic;
        io_sel    : out std_logic
    );
end entity address_decoder_v2;

architecture rtl of address_decoder_v2 is
    signal request : std_logic;
begin
    request <= mem_read or mem_write;

    rom_ce  <= '1' when mar_addr(15 downto 12) = "0000" and mem_read = '1' else '0';
    ram_ce  <= '1' when mar_addr(15 downto 13) = "010" and request = '1' else '0';
    vram_ce <= '1' when mar_addr(15 downto 11) = "10000" and request = '1' else '0';
    io_sel  <= '1' when mar_addr(15 downto 3) = "1111000000000" and request = '1' else '0';
end architecture rtl;
