library ieee;
use ieee.std_logic_1164.all;

-- Codificação do seletor do barramento (BUS_SEL) compartilhada pelo BUS_MUX
-- e pela unidade de controle. Os 8 códigos de 3 bits estão todos definidos:
-- não existe código inválido.
package bus_sel_pkg is
    constant BUS_SEL_NONE    : std_logic_vector(2 downto 0) := "000"; -- nenhuma fonte: DBUS = 0x00
    constant BUS_SEL_PC      : std_logic_vector(2 downto 0) := "001"; -- PC_BUS_OUT
    constant BUS_SEL_A       : std_logic_vector(2 downto 0) := "010"; -- A_BUS_OUT
    constant BUS_SEL_ALU     : std_logic_vector(2 downto 0) := "011"; -- ALU_BUS_OUT
    constant BUS_SEL_ROM     : std_logic_vector(2 downto 0) := "100"; -- ROM_DATA
    constant BUS_SEL_RAM     : std_logic_vector(2 downto 0) := "101"; -- RAM_DATA
    constant BUS_SEL_IO      : std_logic_vector(2 downto 0) := "110"; -- IO_RDATA
    constant BUS_SEL_OPERAND : std_logic_vector(2 downto 0) := "111"; -- IR_OPERAND
end package bus_sel_pkg;
