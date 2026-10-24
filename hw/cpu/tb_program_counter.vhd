library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity tb_program_counter is
end entity tb_program_counter;

architecture simulation of tb_program_counter is
    constant CLK_PERIOD : time := 10 ns;

    signal clk           : std_logic := '0';
    signal reset         : std_logic := '0';
    signal enable        : std_logic := '0';
    signal increment     : std_logic := '0';
    signal pc_load       : std_logic := '0';
    signal load_value    : std_logic_vector(7 downto 0) := (others => '0');
    signal pc_out_enable : std_logic := '0';
    signal pc_value      : std_logic_vector(7 downto 0);
    signal bus_out       : std_logic_vector(7 downto 0);
begin
    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.program_counter
        port map (
            clk            => clk,
            reset          => reset,
            enable         => enable,
            increment      => increment,
            pc_load        => pc_load,
            load_value     => load_value,
            pc_out_enable  => pc_out_enable,
            pc_value       => pc_value,
            bus_out        => bus_out
        );

    stimulus : process
        procedure tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns; -- deixa os sinais registrados se estabilizarem
        end procedure;
    begin
        -- Reset síncrono: PC deve ir para 0x00 na borda de subida.
        reset <= '1';
        tick;
        assert pc_value = x"00" report "Reset nao limpou o PC" severity failure;
        reset <= '0';

        -- Incremento normal: 0x00 -> 0x01.
        enable <= '1';
        increment <= '1';
        tick;
        assert pc_value = x"01" report "Incremento 0x00 -> 0x01 falhou" severity failure;

        -- Sem enable, o valor deve ser mantido mesmo com increment ativo.
        enable <= '0';
        tick;
        assert pc_value = x"01" report "PC mudou com enable desativado" severity failure;

        -- Carga de destino.
        enable <= '1';
        increment <= '0';
        pc_load <= '1';
        load_value <= x"40";
        tick;
        assert pc_value = x"40" report "Carga de destino falhou" severity failure;

        -- Quando carga e incremento são solicitados juntos, carga tem prioridade.
        increment <= '1';
        load_value <= x"A5";
        tick;
        assert pc_value = x"A5" report "pc_load nao teve prioridade sobre increment" severity failure;

        -- Overflow de 8 bits: 0xFF + 1 -> 0x00.
        pc_load <= '1';
        increment <= '0';
        load_value <= x"FF";
        tick;
        pc_load <= '0';
        increment <= '1';
        tick;
        assert pc_value = x"00" report "Overflow 0xFF -> 0x00 falhou" severity failure;

        -- Saída do barramento: habilitada mostra PC; desabilitada mostra zero.
        pc_out_enable <= '1';
        wait for 1 ns;
        assert bus_out = pc_value report "bus_out nao mostrou o PC habilitado" severity failure;
        pc_out_enable <= '0';
        wait for 1 ns;
        assert bus_out = x"00" report "bus_out nao foi zerado quando desabilitado" severity failure;

        report "Todos os testes de program_counter passaram" severity note;
        finish;
    end process;
end architecture simulation;
