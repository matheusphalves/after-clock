library ieee;
use ieee.std_logic_1164.all;

-- Opcodes da ISA (notes/isa-e-mapa-memoria.md) e códigos de operação da ULA
-- (hw/cpu/alu.vhd). Compartilhado pela unidade de controle e pelos testbenches.
package isa_pkg is
    -- Instruções de 2 bytes: opcode e operando.
    constant OP_NOP   : std_logic_vector(7 downto 0) := x"00";
    constant OP_HLT   : std_logic_vector(7 downto 0) := x"01";
    constant OP_LDI_A : std_logic_vector(7 downto 0) := x"10";
    constant OP_LDI_B : std_logic_vector(7 downto 0) := x"11";
    constant OP_LDA   : std_logic_vector(7 downto 0) := x"12";
    constant OP_STA   : std_logic_vector(7 downto 0) := x"13";
    constant OP_LDB   : std_logic_vector(7 downto 0) := x"14";
    constant OP_ADD   : std_logic_vector(7 downto 0) := x"20";
    constant OP_SUB   : std_logic_vector(7 downto 0) := x"21";
    constant OP_CMP   : std_logic_vector(7 downto 0) := x"22";
    constant OP_AND   : std_logic_vector(7 downto 0) := x"23";
    constant OP_OR    : std_logic_vector(7 downto 0) := x"24";
    constant OP_XOR   : std_logic_vector(7 downto 0) := x"25";
    constant OP_NOTA  : std_logic_vector(7 downto 0) := x"26";
    constant OP_JMP   : std_logic_vector(7 downto 0) := x"30";
    constant OP_JZ    : std_logic_vector(7 downto 0) := x"31";
    constant OP_JNZ   : std_logic_vector(7 downto 0) := x"32";
    constant OP_JC    : std_logic_vector(7 downto 0) := x"33";
    constant OP_JN    : std_logic_vector(7 downto 0) := x"34";

    -- alu_op de alu.vhd.
    constant ALU_ADD  : std_logic_vector(2 downto 0) := "000";
    constant ALU_SUB  : std_logic_vector(2 downto 0) := "001"; -- também usado por CMP
    constant ALU_AND  : std_logic_vector(2 downto 0) := "010";
    constant ALU_OR   : std_logic_vector(2 downto 0) := "011";
    constant ALU_XOR  : std_logic_vector(2 downto 0) := "100";
    constant ALU_NOTA : std_logic_vector(2 downto 0) := "101";

    -- Posições dentro de ALU_FLAGS[3:0] = {Z, C, N, V}.
    constant FLAG_Z : natural := 3;
    constant FLAG_C : natural := 2;
    constant FLAG_N : natural := 1;
    constant FLAG_V : natural := 0;
end package isa_pkg;
