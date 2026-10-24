library ieee;
use ieee.std_logic_1164.all;
use work.bus_sel_pkg.all;

-- Multiplexador do barramento de dados (BUS_MUX → DBUS).
-- Lógica combinacional: escolhe uma única fonte por vez, sem tri-state interno.
-- Códigos de bus_sel definidos em bus_sel_pkg.
--
-- Observação: pc_bus_out, a_bus_out e alu_bus_out já valem 0x00 quando o
-- respectivo *_out_enable está em '0'. Portanto, para colocar PC, A ou ALU no
-- barramento, a unidade de controle deve ativar bus_sel E o *_out_enable
-- correspondente; senão o DBUS recebe 0x00.
entity bus_mux is
    port (
        -- Entradas:
        -- bus_sel: seleciona a fonte do DBUS (ver bus_sel_pkg).
        -- pc_bus_out, a_bus_out, alu_bus_out: saídas bus_out de PC, A e ALU.
        -- rom_data, ram_data, io_rdata: dados lidos de ROM, RAM e E/S.
        -- ir_operand: operando de 8 bits do registrador de instrução.
        bus_sel    : in  std_logic_vector(2 downto 0);
        pc_bus_out : in  std_logic_vector(7 downto 0);
        a_bus_out  : in  std_logic_vector(7 downto 0);
        alu_bus_out: in  std_logic_vector(7 downto 0);
        rom_data   : in  std_logic_vector(7 downto 0);
        ram_data   : in  std_logic_vector(7 downto 0);
        io_rdata   : in  std_logic_vector(7 downto 0);
        ir_operand : in  std_logic_vector(7 downto 0);

        -- Saída:
        -- dbus: barramento de dados compartilhado.
        dbus       : out std_logic_vector(7 downto 0)
    );
end entity bus_mux;

architecture rtl of bus_mux is
begin
    with bus_sel select
        dbus <= pc_bus_out  when BUS_SEL_PC,
                a_bus_out   when BUS_SEL_A,
                alu_bus_out when BUS_SEL_ALU,
                rom_data    when BUS_SEL_ROM,
                ram_data    when BUS_SEL_RAM,
                io_rdata    when BUS_SEL_IO,
                ir_operand  when BUS_SEL_OPERAND,
                x"00"       when others; -- BUS_SEL_NONE (e valores não binários em simulação)
end architecture rtl;
