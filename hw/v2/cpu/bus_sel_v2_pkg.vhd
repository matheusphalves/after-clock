library ieee;
use ieee.std_logic_1164.all;

-- Códigos de seleção do barramento de dados (DBUS) e do barramento de endereços
-- na CPU v2. Compartilhado pelos multiplexadores, pela unidade de controle e pelos testes.
package bus_sel_v2_pkg is
    -- Fonte do DBUS (8 bits): 4 bits de seleção.
    constant BUS_NONE   : std_logic_vector(3 downto 0) := "0000"; -- DBUS = 0x00
    constant BUS_PC_LO  : std_logic_vector(3 downto 0) := "0001"; -- byte baixo do PC
    constant BUS_PC_HI  : std_logic_vector(3 downto 0) := "0010"; -- byte alto do PC
    constant BUS_A      : std_logic_vector(3 downto 0) := "0011";
    constant BUS_ALU    : std_logic_vector(3 downto 0) := "0100";
    constant BUS_ROM    : std_logic_vector(3 downto 0) := "0101";
    constant BUS_RAM    : std_logic_vector(3 downto 0) := "0110";
    constant BUS_VRAM   : std_logic_vector(3 downto 0) := "0111";
    constant BUS_IO     : std_logic_vector(3 downto 0) := "1000";
    constant BUS_IMM_LO : std_logic_vector(3 downto 0) := "1001"; -- operando de 8 bits do IR

    -- Fonte do endereço que entra no MAR (16 bits): 2 bits.
    constant ADDR_PC  : std_logic_vector(1 downto 0) := "00";
    constant ADDR_HL  : std_logic_vector(1 downto 0) := "01";
    constant ADDR_SP  : std_logic_vector(1 downto 0) := "10";
    constant ADDR_IMM : std_logic_vector(1 downto 0) := "11"; -- operando de 16 bits do IR
end package bus_sel_v2_pkg;
