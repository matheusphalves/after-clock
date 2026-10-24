library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.bus_sel_pkg.all;

entity tb_bus_mux is
end entity tb_bus_mux;

architecture simulation of tb_bus_mux is
    signal bus_sel     : std_logic_vector(2 downto 0) := (others => '0');
    signal pc_bus_out  : std_logic_vector(7 downto 0) := x"11";
    signal a_bus_out   : std_logic_vector(7 downto 0) := x"22";
    signal alu_bus_out : std_logic_vector(7 downto 0) := x"33";
    signal rom_data    : std_logic_vector(7 downto 0) := x"44";
    signal ram_data    : std_logic_vector(7 downto 0) := x"55";
    signal io_rdata    : std_logic_vector(7 downto 0) := x"66";
    signal ir_operand  : std_logic_vector(7 downto 0) := x"77";
    signal dbus        : std_logic_vector(7 downto 0);
begin
    dut : entity work.bus_mux
        port map (
            bus_sel     => bus_sel,
            pc_bus_out  => pc_bus_out,
            a_bus_out   => a_bus_out,
            alu_bus_out => alu_bus_out,
            rom_data    => rom_data,
            ram_data    => ram_data,
            io_rdata    => io_rdata,
            ir_operand  => ir_operand,
            dbus        => dbus
        );

    stimulus : process
        procedure check(sel : std_logic_vector(2 downto 0);
                        expected : std_logic_vector(7 downto 0);
                        name : string) is
        begin
            bus_sel <= sel;
            wait for 1 ns;
            assert dbus = expected
                report "DBUS incorreto para a fonte " & name
                severity failure;
        end procedure;
    begin
        -- Cada código seleciona exatamente a fonte correspondente.
        check(BUS_SEL_NONE,    x"00", "NONE");
        check(BUS_SEL_PC,      x"11", "PC");
        check(BUS_SEL_A,       x"22", "A");
        check(BUS_SEL_ALU,     x"33", "ALU");
        check(BUS_SEL_ROM,     x"44", "ROM");
        check(BUS_SEL_RAM,     x"55", "RAM");
        check(BUS_SEL_IO,      x"66", "IO");
        check(BUS_SEL_OPERAND, x"77", "OPERAND");

        -- As 8 combinações de bus_sel são válidas e as fontes não selecionadas não vazam.
        -- Altera cada fonte isoladamente e confirma que só afeta o DBUS quando selecionada.
        for s in 0 to 7 loop
            bus_sel <= std_logic_vector(to_unsigned(s, 3));
            pc_bus_out  <= x"A1"; a_bus_out <= x"A2"; alu_bus_out <= x"A3";
            rom_data    <= x"A4"; ram_data  <= x"A5"; io_rdata    <= x"A6";
            ir_operand  <= x"A7";
            wait for 1 ns;
            if s = 0 then
                assert dbus = x"00" report "NONE deveria zerar o DBUS" severity failure;
            else
                assert dbus = std_logic_vector(to_unsigned(16#A0# + s, 8))
                    report "fonte errada para bus_sel=" & integer'image(s)
                    severity failure;
            end if;
        end loop;

        -- Mudança na entrada selecionada propaga imediatamente (lógica combinacional).
        bus_sel <= BUS_SEL_RAM;
        ram_data <= x"5A";
        wait for 1 ns;
        assert dbus = x"5A" report "DBUS nao acompanhou ram_data" severity failure;

        -- Mudança numa entrada não selecionada não afeta o DBUS.
        rom_data <= x"FF";
        wait for 1 ns;
        assert dbus = x"5A" report "DBUS mudou por fonte nao selecionada" severity failure;

        report "Todos os testes de bus_mux passaram" severity note;
        finish;
    end process;
end architecture simulation;
