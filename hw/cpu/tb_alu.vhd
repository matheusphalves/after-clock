library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.isa_pkg.all;

entity tb_alu is
end entity tb_alu;

architecture simulation of tb_alu is
    constant CLK_PERIOD : time := 10 ns;

    signal clk            : std_logic := '0';
    signal clear          : std_logic := '0';
    signal flags_write    : std_logic := '0';
    signal alu_out_enable : std_logic := '0';
    signal alu_op         : std_logic_vector(2 downto 0) := ALU_ADD;
    signal a_value        : std_logic_vector(7 downto 0) := (others => '0');
    signal b_value        : std_logic_vector(7 downto 0) := (others => '0');
    signal result         : std_logic_vector(7 downto 0);
    signal bus_out        : std_logic_vector(7 downto 0);
    signal flag_zero, flag_carry, flag_negative, flag_overflow : std_logic;
begin
    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.alu
        port map (
            a_value => a_value, b_value => b_value, alu_op => alu_op, clk => clk,
            clear => clear, flags_write => flags_write, alu_out_enable => alu_out_enable,
            result => result, bus_out => bus_out,
            flag_zero => flag_zero, flag_carry => flag_carry,
            flag_negative => flag_negative, flag_overflow => flag_overflow
        );

    stimulus : process
        -- Executa uma operação, grava as flags na borda e confere resultado e Z/C/N/V.
        procedure check(op : std_logic_vector(2 downto 0);
                        a, b : std_logic_vector(7 downto 0);
                        exp_res : std_logic_vector(7 downto 0);
                        exp_z, exp_c, exp_n, exp_v : std_logic;
                        name : string) is
        begin
            alu_op <= op; a_value <= a; b_value <= b;
            flags_write <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            flags_write <= '0';
            assert result = exp_res
                report name & ": resultado errado, obtido 0x" & to_hstring(result)
                severity failure;
            assert flag_zero = exp_z     report name & ": flag Z errada" severity failure;
            assert flag_carry = exp_c    report name & ": flag C errada" severity failure;
            assert flag_negative = exp_n report name & ": flag N errada" severity failure;
            assert flag_overflow = exp_v report name & ": flag V errada" severity failure;
        end procedure;
    begin
        clear <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        clear <= '0';

        --                    op        A       B       resultado  Z    C    N    V
        check(ALU_ADD,  x"05", x"03", x"08", '0', '0', '0', '0', "ADD simples");
        check(ALU_ADD,  x"FF", x"01", x"00", '1', '1', '0', '0', "ADD com carry");
        check(ALU_ADD,  x"7F", x"01", x"80", '0', '0', '1', '1', "ADD com overflow");

        -- C=1 significa SEM borrow (A >= B), conforme isa-e-mapa-memoria.md.
        check(ALU_SUB,  x"05", x"03", x"02", '0', '1', '0', '0', "SUB A>B");
        check(ALU_SUB,  x"05", x"05", x"00", '1', '1', '0', '0', "SUB A=B");
        check(ALU_SUB,  x"03", x"05", x"FE", '0', '0', '1', '0', "SUB A<B (borrow)");
        check(ALU_SUB,  x"00", x"01", x"FF", '0', '0', '1', '0', "SUB 0-1");
        check(ALU_SUB,  x"80", x"01", x"7F", '0', '1', '0', '1', "SUB com overflow");
        check(ALU_SUB,  x"00", x"00", x"00", '1', '1', '0', '0', "SUB 0-0");

        check(ALU_AND,  x"F0", x"3C", x"30", '0', '0', '0', '0', "AND");
        check(ALU_OR,   x"30", x"3C", x"3C", '0', '0', '0', '0', "OR");
        check(ALU_XOR,  x"3C", x"3C", x"00", '1', '0', '0', '0', "XOR iguais");
        check(ALU_NOTA, x"00", x"AA", x"FF", '0', '0', '1', '0', "NOT A");

        -- bus_out só mostra o resultado com alu_out_enable.
        alu_op <= ALU_ADD; a_value <= x"10"; b_value <= x"01";
        alu_out_enable <= '0';
        wait for 1 ns;
        assert bus_out = x"00" report "bus_out deveria ser 0 sem alu_out_enable" severity failure;
        alu_out_enable <= '1';
        wait for 1 ns;
        assert bus_out = x"11" report "bus_out deveria mostrar o resultado" severity failure;

        -- flags_write='0' mantém as flags; clear as zera.
        -- Antes: Z=0 (do NOT A). 0+0 daria Z=1 se as flags fossem gravadas.
        flags_write <= '0';
        alu_op <= ALU_ADD; a_value <= x"00"; b_value <= x"00";
        wait until rising_edge(clk);
        wait for 1 ns;
        assert flag_zero = '0' report "flags nao deveriam mudar sem flags_write" severity failure;
        flags_write <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        flags_write <= '0';
        assert flag_zero = '1' report "flags deveriam ser gravadas com flags_write" severity failure;
        clear <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert flag_zero = '0' and flag_carry = '0' and flag_negative = '0' and flag_overflow = '0'
            report "clear deveria zerar as flags" severity failure;

        report "Todos os testes de alu passaram" severity note;
        finish;
    end process;
end architecture simulation;
