library ieee;
use ieee.std_logic_1164.all;

-- ISA da CPU v2: dados de 8 bits, endereços de 16 bits, instruções de 1 a 3 bytes.
--
-- O comprimento da instrução está nos 2 bits altos do opcode:
--   opcode[7:6] = "00" -> 1 byte  (sem operando)
--   opcode[7:6] = "01" -> 2 bytes (operando imediato de 8 bits)
--   opcode[7:6] = "10" -> 3 bytes (operando de 16 bits, little-endian: baixo, alto)
--   opcode[7:6] = "11" -> reservado (age como NOP de 1 byte)
package isa_v2_pkg is
    -- 1 byte
    constant OP_NOP     : std_logic_vector(7 downto 0) := x"00";
    constant OP_HLT     : std_logic_vector(7 downto 0) := x"01";
    constant OP_LDA_HL  : std_logic_vector(7 downto 0) := x"02"; -- A <- [HL]
    constant OP_STA_HL  : std_logic_vector(7 downto 0) := x"03"; -- [HL] <- A
    constant OP_LDB_HL  : std_logic_vector(7 downto 0) := x"04"; -- B <- [HL]
    constant OP_INC_HL  : std_logic_vector(7 downto 0) := x"05"; -- HL <- HL + 1
    constant OP_DEC_HL  : std_logic_vector(7 downto 0) := x"06"; -- HL <- HL - 1
    constant OP_PUSH_A  : std_logic_vector(7 downto 0) := x"07"; -- SP <- SP-1; [SP] <- A
    constant OP_POP_A   : std_logic_vector(7 downto 0) := x"08"; -- A <- [SP]; SP <- SP+1
    constant OP_RET     : std_logic_vector(7 downto 0) := x"09"; -- PC <- pop16
    constant OP_MOV_BA  : std_logic_vector(7 downto 0) := x"0A"; -- B <- A
    constant OP_ADD     : std_logic_vector(7 downto 0) := x"20";
    constant OP_SUB     : std_logic_vector(7 downto 0) := x"21";
    constant OP_CMP     : std_logic_vector(7 downto 0) := x"22";
    constant OP_AND     : std_logic_vector(7 downto 0) := x"23";
    constant OP_OR      : std_logic_vector(7 downto 0) := x"24";
    constant OP_XOR     : std_logic_vector(7 downto 0) := x"25";
    constant OP_NOT     : std_logic_vector(7 downto 0) := x"26";
    constant OP_SHL     : std_logic_vector(7 downto 0) := x"27"; -- A <- A << 1, C = bit 7 antigo
    constant OP_SHR     : std_logic_vector(7 downto 0) := x"28"; -- A <- A >> 1, C = bit 0 antigo
    -- 2 bytes
    constant OP_LDI_A   : std_logic_vector(7 downto 0) := x"40";
    constant OP_LDI_B   : std_logic_vector(7 downto 0) := x"41";
    -- 3 bytes
    constant OP_LDA     : std_logic_vector(7 downto 0) := x"80"; -- A <- [addr16]
    constant OP_STA     : std_logic_vector(7 downto 0) := x"81"; -- [addr16] <- A
    constant OP_LDB     : std_logic_vector(7 downto 0) := x"82"; -- B <- [addr16]
    constant OP_LDI_HL  : std_logic_vector(7 downto 0) := x"83"; -- HL <- imm16
    constant OP_LDI_SP  : std_logic_vector(7 downto 0) := x"84"; -- SP <- imm16
    constant OP_JMP     : std_logic_vector(7 downto 0) := x"90";
    constant OP_JZ      : std_logic_vector(7 downto 0) := x"91";
    constant OP_JNZ     : std_logic_vector(7 downto 0) := x"92";
    constant OP_JC      : std_logic_vector(7 downto 0) := x"93";
    constant OP_JN      : std_logic_vector(7 downto 0) := x"94";
    constant OP_CALL    : std_logic_vector(7 downto 0) := x"98"; -- push16(PC); PC <- addr16

    -- alu_op de alu_v2.vhd
    constant ALU_ADD : std_logic_vector(2 downto 0) := "000";
    constant ALU_SUB : std_logic_vector(2 downto 0) := "001"; -- também CMP
    constant ALU_AND : std_logic_vector(2 downto 0) := "010";
    constant ALU_OR  : std_logic_vector(2 downto 0) := "011";
    constant ALU_XOR : std_logic_vector(2 downto 0) := "100";
    constant ALU_NOT : std_logic_vector(2 downto 0) := "101";
    constant ALU_SHL : std_logic_vector(2 downto 0) := "110";
    constant ALU_SHR : std_logic_vector(2 downto 0) := "111";

    -- Posições em ALU_FLAGS[3:0] = {Z, C, N, V}.
    constant FLAG_Z : natural := 3;
    constant FLAG_C : natural := 2;
    constant FLAG_N : natural := 1;
    constant FLAG_V : natural := 0;

    -- Quantos bytes de operando a instrução tem (0, 1 ou 2).
    function operand_bytes(opcode : std_logic_vector(7 downto 0)) return natural;
end package isa_v2_pkg;

package body isa_v2_pkg is
    function operand_bytes(opcode : std_logic_vector(7 downto 0)) return natural is
    begin
        case opcode(7 downto 6) is
            when "01"   => return 1;
            when "10"   => return 2;
            when others => return 0;
        end case;
    end function;
end package body isa_v2_pkg;
