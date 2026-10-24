library ieee;
use ieee.std_logic_1164.all;
use std.env.all;

entity tb_memory_address_register is
end entity tb_memory_address_register;

architecture simulation of tb_memory_address_register is
    constant CLK_PERIOD : time := 10 ns;

    signal clk      : std_logic := '0';
    signal reset    : std_logic := '0';
    signal mar_load : std_logic := '0';
    signal bus_in   : std_logic_vector(7 downto 0) := (others => '0');
    signal mar_addr : std_logic_vector(7 downto 0);
begin
    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.memory_address_register
        port map (
            clk      => clk,
            reset    => reset,
            mar_load => mar_load,
            bus_in   => bus_in,
            mar_addr => mar_addr
        );

    stimulus : process
        procedure tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns; -- aguarda a atualização do registrador
        end procedure;
    begin
        -- Reset síncrono limpa o endereço armazenado.
        reset <= '1';
        tick;
        assert mar_addr = x"00"
            report "Reset nao limpou o MAR para 0x00"
            severity failure;
        reset <= '0';

        -- MAR_LOAD captura o endereço do barramento na borda de subida.
        bus_in <= x"3A";
        mar_load <= '1';
        tick;
        assert mar_addr = x"3A"
            report "MAR nao capturou bus_in quando mar_load estava ativo"
            severity failure;

        -- Sem MAR_LOAD, mudanças no barramento não alteram o endereço guardado.
        mar_load <= '0';
        bus_in <= x"C7";
        tick;
        assert mar_addr = x"3A"
            report "MAR mudou com mar_load desativado"
            severity failure;

        -- Reset tem prioridade mesmo se MAR_LOAD estiver ativo.
        bus_in <= x"55";
        mar_load <= '1';
        reset <= '1';
        tick;
        assert mar_addr = x"00"
            report "Reset nao teve prioridade sobre mar_load"
            severity failure;

        report "Todos os testes de memory_address_register passaram"
            severity note;
        finish;
    end process;
end architecture simulation;
