library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- ROM síncrona de 128 posições por 8 bits (endereços 0x00-0x7F do mapa).
-- Mesma temporização da RAM (ram_256x8): leitura registrada, com 1 ciclo de
-- latência. Assim a unidade de controle espera um ciclo para qualquer memória.
--
-- O conteúdo é a constante ROM_CONTENT abaixo (opcodes em notes/isa-e-mapa-memoria.md).
entity rom_128x8 is
    port (
        -- Entradas:
        -- clk: clock; a leitura é aceita na borda de subida.
        -- rom_ce: habilita a leitura (vem do decodificador de endereços).
        -- mar_addr: endereço de 8 bits do MAR; só os 7 bits baixos são usados,
        --           pois o decodificador só habilita a ROM em 0x00-0x7F.
        clk      : in  std_logic;
        rom_ce   : in  std_logic;
        mar_addr : in  std_logic_vector(7 downto 0);

        -- Saída:
        -- rom_data: byte lido; atualiza na borda de uma leitura aceita e mantém
        --           o último valor quando rom_ce='0'.
        rom_data : out std_logic_vector(7 downto 0)
    );
end entity rom_128x8;

architecture rtl of rom_128x8 is
    type rom_type is array (0 to 127) of std_logic_vector(7 downto 0);

    -- Autoteste da CPU (gerado de assembly; substituir pelo bootloader/monitor).
    -- Cada etapa que passa grava um marcador em GPIO_OUT (0xE3): 01, 02, 03, 04.
    -- Ao final, envia 'J' (0x4A) pela UART e grava 0xA5. Se alguma checagem falhar,
    -- a CPU para (HLT) no rótulo fail (0x76) sem gravar 0xA5. Espera GPIO_IN = 0x25.
    -- Posições não listadas valem 0x00 (NOP).
    constant ROM_CONTENT : rom_type := (
        0   => x"10", 1   => x"05",   -- 0x00: LDI A,0x05
        2   => x"11", 3   => x"03",   -- 0x02: LDI B,0x03
        4   => x"20", 5   => x"00",   -- 0x04: ADD
        6   => x"13", 7   => x"C0",   -- 0x06: STA 0xC0
        8   => x"10", 9   => x"00",   -- 0x08: LDI A,0x00
        10  => x"12", 11  => x"C0",   -- 0x0A: LDA 0xC0
        12  => x"11", 13  => x"08",   -- 0x0C: LDI B,0x08
        14  => x"22", 15  => x"00",   -- 0x0E: CMP
        16  => x"31", 17  => x"14",   -- 0x10: JZ t1a
        18  => x"30", 19  => x"76",   -- 0x12: JMP fail
        20  => x"34", 21  => x"76",   -- 0x14: JN fail
        22  => x"10", 23  => x"01",   -- 0x16: LDI A,0x01
        24  => x"13", 25  => x"E3",   -- 0x18: STA 0xE3
        26  => x"10", 27  => x"03",   -- 0x1A: LDI A,0x03
        28  => x"11", 29  => x"05",   -- 0x1C: LDI B,0x05
        30  => x"21", 31  => x"00",   -- 0x1E: SUB
        32  => x"33", 33  => x"76",   -- 0x20: JC fail
        34  => x"32", 35  => x"26",   -- 0x22: JNZ t2a
        36  => x"30", 37  => x"76",   -- 0x24: JMP fail
        38  => x"34", 39  => x"2A",   -- 0x26: JN t2b
        40  => x"30", 41  => x"76",   -- 0x28: JMP fail
        42  => x"11", 43  => x"FE",   -- 0x2A: LDI B,0xFE
        44  => x"22", 45  => x"00",   -- 0x2C: CMP
        46  => x"32", 47  => x"76",   -- 0x2E: JNZ fail
        48  => x"10", 49  => x"02",   -- 0x30: LDI A,0x02
        50  => x"13", 51  => x"E3",   -- 0x32: STA 0xE3
        52  => x"10", 53  => x"FF",   -- 0x34: LDI A,0xFF
        54  => x"11", 55  => x"02",   -- 0x36: LDI B,0x02
        56  => x"20", 57  => x"00",   -- 0x38: ADD
        58  => x"33", 59  => x"3E",   -- 0x3A: JC t3a
        60  => x"30", 61  => x"76",   -- 0x3C: JMP fail
        62  => x"31", 63  => x"76",   -- 0x3E: JZ fail
        64  => x"10", 65  => x"03",   -- 0x40: LDI A,0x03
        66  => x"13", 67  => x"E3",   -- 0x42: STA 0xE3
        68  => x"10", 69  => x"F0",   -- 0x44: LDI A,0xF0
        70  => x"11", 71  => x"3C",   -- 0x46: LDI B,0x3C
        72  => x"23", 73  => x"00",   -- 0x48: AND
        74  => x"24", 75  => x"00",   -- 0x4A: OR
        76  => x"25", 77  => x"00",   -- 0x4C: XOR
        78  => x"26", 79  => x"00",   -- 0x4E: NOTA
        80  => x"11", 81  => x"FF",   -- 0x50: LDI B,0xFF
        82  => x"22", 83  => x"00",   -- 0x52: CMP
        84  => x"32", 85  => x"76",   -- 0x54: JNZ fail
        86  => x"10", 87  => x"04",   -- 0x56: LDI A,0x04
        88  => x"13", 89  => x"E3",   -- 0x58: STA 0xE3
        90  => x"10", 91  => x"77",   -- 0x5A: LDI A,0x77
        92  => x"13", 93  => x"C3",   -- 0x5C: STA 0xC3
        94  => x"10", 95  => x"00",   -- 0x5E: LDI A,0x00
        96  => x"14", 97  => x"C3",   -- 0x60: LDB 0xC3
        98  => x"10", 99  => x"77",   -- 0x62: LDI A,0x77
        100 => x"22", 101 => x"00",   -- 0x64: CMP
        102 => x"32", 103 => x"76",   -- 0x66: JNZ fail
        104 => x"12", 105 => x"E2",   -- 0x68: LDA 0xE2
        106 => x"11", 107 => x"25",   -- 0x6A: LDI B,0x25
        108 => x"22", 109 => x"00",   -- 0x6C: CMP
        110 => x"32", 111 => x"76",   -- 0x6E: JNZ fail
        112 => x"20", 113 => x"00",   -- 0x70: ADD
        114 => x"13", 115 => x"E0",   -- 0x72: STA 0xE0
        116 => x"30", 117 => x"78",   -- 0x74: JMP pass
        118 => x"01", 119 => x"00",   -- 0x76: HLT
        120 => x"10", 121 => x"A5",   -- 0x78: LDI A,0xA5
        122 => x"13", 123 => x"E3",   -- 0x7A: STA 0xE3
        124 => x"01", 125 => x"00",   -- 0x7C: HLT
        others => x"00"
    );

    signal data_reg : std_logic_vector(7 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if rom_ce = '1' then
                data_reg <= ROM_CONTENT(to_integer(unsigned(mar_addr(6 downto 0))));
            end if;
        end if;
    end process;

    rom_data <= data_reg;
end architecture rtl;
