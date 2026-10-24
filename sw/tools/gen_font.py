#!/usr/bin/env python3
"""Gera hw/v2/video/font_rom_8x8.vhd: ROM de fonte 8x8 para o gerador de vídeo de texto.

Glifos 0x20-0x7E: font8x8_basic, de Daniel Hepper (domínio público), derivada das fontes VGA
públicas de Marcel Sondaar / IBM. https://github.com/dhepper/font8x8
Glifos 0x80-0x95: gráficos próprios deste projeto (blocos, comida, bordas).

Convenção do original: bit 0 = pixel mais à ESQUERDA. A ROM gerada inverte os bits, de modo
que o bit 7 do byte é o pixel da esquerda (mais natural para o gerador de vídeo).
"""
import os

BASIC = """
0x20: 00 00 00 00 00 00 00 00
0x21: 18 3C 3C 18 18 00 18 00
0x22: 36 36 00 00 00 00 00 00
0x23: 36 36 7F 36 7F 36 36 00
0x24: 0C 3E 03 1E 30 1F 0C 00
0x25: 00 63 33 18 0C 66 63 00
0x26: 1C 36 1C 6E 3B 33 6E 00
0x27: 06 06 03 00 00 00 00 00
0x28: 18 0C 06 06 06 0C 18 00
0x29: 06 0C 18 18 18 0C 06 00
0x2A: 00 66 3C FF 3C 66 00 00
0x2B: 00 0C 0C 3F 0C 0C 00 00
0x2C: 00 00 00 00 00 0C 0C 06
0x2D: 00 00 00 3F 00 00 00 00
0x2E: 00 00 00 00 00 0C 0C 00
0x2F: 60 30 18 0C 06 03 01 00
0x30: 3E 63 73 7B 6F 67 3E 00
0x31: 0C 0E 0C 0C 0C 0C 3F 00
0x32: 1E 33 30 1C 06 33 3F 00
0x33: 1E 33 30 1C 30 33 1E 00
0x34: 38 3C 36 33 7F 30 78 00
0x35: 3F 03 1F 30 30 33 1E 00
0x36: 1C 06 03 1F 33 33 1E 00
0x37: 3F 33 30 18 0C 0C 0C 00
0x38: 1E 33 33 1E 33 33 1E 00
0x39: 1E 33 33 3E 30 18 0E 00
0x3A: 00 0C 0C 00 00 0C 0C 00
0x3B: 00 0C 0C 00 00 0C 0C 06
0x3C: 18 0C 06 03 06 0C 18 00
0x3D: 00 00 3F 00 00 3F 00 00
0x3E: 06 0C 18 30 18 0C 06 00
0x3F: 1E 33 30 18 0C 00 0C 00
0x40: 3E 63 7B 7B 7B 03 1E 00
0x41: 0C 1E 33 33 3F 33 33 00
0x42: 3F 66 66 3E 66 66 3F 00
0x43: 3C 66 03 03 03 66 3C 00
0x44: 1F 36 66 66 66 36 1F 00
0x45: 7F 46 16 1E 16 46 7F 00
0x46: 7F 46 16 1E 16 06 0F 00
0x47: 3C 66 03 03 73 66 7C 00
0x48: 33 33 33 3F 33 33 33 00
0x49: 1E 0C 0C 0C 0C 0C 1E 00
0x4A: 78 30 30 30 33 33 1E 00
0x4B: 67 66 36 1E 36 66 67 00
0x4C: 0F 06 06 06 46 66 7F 00
0x4D: 63 77 7F 7F 6B 63 63 00
0x4E: 63 67 6F 7B 73 63 63 00
0x4F: 1C 36 63 63 63 36 1C 00
0x50: 3F 66 66 3E 06 06 0F 00
0x51: 1E 33 33 33 3B 1E 38 00
0x52: 3F 66 66 3E 36 66 67 00
0x53: 1E 33 07 0E 38 33 1E 00
0x54: 3F 2D 0C 0C 0C 0C 1E 00
0x55: 33 33 33 33 33 33 3F 00
0x56: 33 33 33 33 33 1E 0C 00
0x57: 63 63 63 6B 7F 77 63 00
0x58: 63 63 36 1C 1C 36 63 00
0x59: 33 33 33 1E 0C 0C 1E 00
0x5A: 7F 63 31 18 4C 66 7F 00
0x5B: 1E 06 06 06 06 06 1E 00
0x5C: 03 06 0C 18 30 60 40 00
0x5D: 1E 18 18 18 18 18 1E 00
0x5E: 08 1C 36 63 00 00 00 00
0x5F: 00 00 00 00 00 00 00 FF
0x60: 0C 0C 18 00 00 00 00 00
0x61: 00 00 1E 30 3E 33 6E 00
0x62: 07 06 06 3E 66 66 3B 00
0x63: 00 00 1E 33 03 33 1E 00
0x64: 38 30 30 3E 33 33 6E 00
0x65: 00 00 1E 33 3F 03 1E 00
0x66: 1C 36 06 0F 06 06 0F 00
0x67: 00 00 6E 33 33 3E 30 1F
0x68: 07 06 36 6E 66 66 67 00
0x69: 0C 00 0E 0C 0C 0C 1E 00
0x6A: 30 00 30 30 30 33 33 1E
0x6B: 07 06 66 36 1E 36 67 00
0x6C: 0E 0C 0C 0C 0C 0C 1E 00
0x6D: 00 00 33 7F 7F 6B 63 00
0x6E: 00 00 1F 33 33 33 33 00
0x6F: 00 00 1E 33 33 33 1E 00
0x70: 00 00 3B 66 66 3E 06 0F
0x71: 00 00 6E 33 33 3E 30 78
0x72: 00 00 3B 6E 66 06 0F 00
0x73: 00 00 3E 03 1E 30 1F 00
0x74: 08 0C 3E 0C 0C 2C 18 00
0x75: 00 00 33 33 33 33 6E 00
0x76: 00 00 33 33 33 1E 0C 00
0x77: 00 00 63 6B 7F 7F 36 00
0x78: 00 00 63 36 1C 36 63 00
0x79: 00 00 33 33 33 3E 30 1F
0x7A: 00 00 3F 19 0C 26 3F 00
0x7B: 38 0C 0C 07 0C 0C 38 00
0x7C: 18 18 18 00 18 18 18 00
0x7D: 07 0C 0C 38 0C 0C 07 00
0x7E: 6E 3B 00 00 00 00 00 00
"""

# Gráficos próprios (aqui o bit 7 já é o pixel da ESQUERDA).
GRAPHICS = {
    0x80: "FF FF FF FF FF FF FF FF",   # bloco cheio
    0x81: "AA 55 AA 55 AA 55 AA 55",   # sombra (xadrez)
    0x82: "FF FF FF FF 00 00 00 00",   # metade superior
    0x83: "00 00 00 00 FF FF FF FF",   # metade inferior
    0x84: "F0 F0 F0 F0 F0 F0 F0 F0",   # metade esquerda
    0x85: "0F 0F 0F 0F 0F 0F 0F 0F",   # metade direita
    0x86: "00 3C 7E 7E 7E 7E 3C 00",   # comida (círculo)
    0x87: "00 7E 7E 7E 7E 7E 7E 00",   # corpo da cobra (quadrado com folga)
    0x88: "FF 81 81 81 81 81 81 FF",   # cabeça da cobra (quadrado vazado)
    0x90: "00 00 00 FF FF 00 00 00",   # linha horizontal
    0x91: "18 18 18 18 18 18 18 18",   # linha vertical
    0x92: "00 00 00 1F 1F 18 18 18",   # canto superior esquerdo
    0x93: "00 00 00 F8 F8 18 18 18",   # canto superior direito
    0x94: "18 18 18 1F 1F 00 00 00",   # canto inferior esquerdo
    0x95: "18 18 18 F8 F8 00 00 00",   # canto inferior direito
}


def reverse_bits(b):
    return int(f"{b:08b}"[::-1], 2)


def build():
    rom = [[0] * 8 for _ in range(256)]
    for line in BASIC.strip().splitlines():
        code, data = line.split(":")
        rom[int(code, 16)] = [reverse_bits(int(x, 16)) for x in data.split()]
    for code, data in GRAPHICS.items():
        rom[code] = [int(x, 16) for x in data.split()]
    return rom


def main():
    rom = build()
    out = os.path.join(os.path.dirname(__file__), "..", "..", "hw", "v2", "video", "font_rom_8x8.vhd")
    lines = []
    for code in range(256):
        for row in range(8):
            lines.append(f'        {code * 8 + row} => x"{rom[code][row]:02X}"')
    body = ",\n".join(lines)
    vhdl = f'''library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- GERADO por sw/tools/gen_font.py — não edite à mão.
-- ROM de fonte 8x8 para 256 caracteres (2048 bytes). Cada caractere ocupa 8 linhas;
-- em cada byte o bit 7 é o pixel mais à ESQUERDA.
-- Glifos 0x20-0x7E: font8x8_basic, de Daniel Hepper (domínio público), derivada das fontes VGA
-- públicas de Marcel Sondaar / IBM (https://github.com/dhepper/font8x8).
-- Glifos 0x80-0x95: gráficos próprios do projeto (blocos, comida, corpo/cabeça da cobra, bordas).
entity font_rom_8x8 is
    port (
        clk  : in  std_logic;
        addr : in  std_logic_vector(10 downto 0); -- {{código do caractere (8), linha (3)}}
        data : out std_logic_vector(7 downto 0)   -- leitura registrada (1 ciclo)
    );
end entity font_rom_8x8;

architecture rtl of font_rom_8x8 is
    type rom_t is array (0 to 2047) of std_logic_vector(7 downto 0);
    constant FONT : rom_t := (
{body}
    );
    signal data_reg : std_logic_vector(7 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            data_reg <= FONT(to_integer(unsigned(addr)));
        end if;
    end process;
    data <= data_reg;
end architecture rtl;
'''
    with open(out, "w", encoding="utf-8") as f:
        f.write(vhdl)
    print("gerado", os.path.normpath(out))


if __name__ == "__main__":
    main()
