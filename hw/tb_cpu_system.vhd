library ieee;
use ieee.std_logic_1164.all;
use std.env.all;

-- Teste de sistema: roda o autoteste gravado na ROM no computador completo
-- (CPU + memórias + E/S) e confere o que ele produz nos pinos.
entity tb_cpu_system is
end entity tb_cpu_system;

architecture simulation of tb_cpu_system is
    constant CLK_PERIOD : time := 10 ns;
    constant CPB        : positive := 8;
    constant BIT_T      : time := CPB * CLK_PERIOD;

    type seq_t is array (0 to 4) of std_logic_vector(7 downto 0);
    constant EXPECTED : seq_t := (x"01", x"02", x"03", x"04", x"A5");

    signal clk      : std_logic := '0';
    signal reset    : std_logic := '1';
    signal uart_rx  : std_logic := '1';
    signal uart_tx  : std_logic;
    signal gpio_in  : std_logic_vector(7 downto 0) := x"25";
    signal gpio_out : std_logic_vector(7 downto 0);

    signal step     : natural := 0;
    signal rx_char  : std_logic_vector(7 downto 0) := (others => '0');
    signal rx_ok    : boolean := false;
begin
    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.cpu_system
        generic map (CLKS_PER_BIT => CPB)
        port map (
            clk => clk, reset => reset,
            uart_rx => uart_rx, uart_tx => uart_tx,
            gpio_in => gpio_in, gpio_out => gpio_out
        );

    -- Os marcadores de progresso têm de aparecer em GPIO_OUT na ordem prevista.
    progress : process (gpio_out)
    begin
        if gpio_out'event and now > 0 ns then
            assert step < EXPECTED'length
                report "GPIO_OUT mudou depois do fim do autoteste: 0x" & to_hstring(gpio_out) &
                       " (a CPU deveria estar parada em HLT)"
                severity failure;
            assert gpio_out = EXPECTED(step)
                report "marcador fora de ordem: esperado 0x" & to_hstring(EXPECTED(step)) &
                       ", obtido 0x" & to_hstring(gpio_out)
                severity failure;
            step <= step + 1;
        end if;
    end process;

    -- Captura o caractere enviado pela UART, medindo os bits de forma independente.
    uart_capture : process
        variable cap : std_logic_vector(7 downto 0);
    begin
        wait until uart_tx = '0';
        wait for BIT_T / 2;
        assert uart_tx = '0' report "start bit invalido na UART" severity failure;
        for i in 0 to 7 loop
            wait for BIT_T;
            cap(i) := uart_tx;
        end loop;
        wait for BIT_T;
        assert uart_tx = '1' report "stop bit invalido na UART" severity failure;
        rx_char <= cap;
        rx_ok   <= true;
        wait;
    end process;

    main : process
    begin
        reset <= '1';
        wait for 5 * CLK_PERIOD;
        reset <= '0';

        wait until step = EXPECTED'length for 6000 * CLK_PERIOD;
        assert step = EXPECTED'length
            report "autoteste nao terminou: marcadores recebidos = " & integer'image(step) &
                   " (a CPU parou na etapa " & integer'image(step + 1) & ")"
            severity failure;

        if not rx_ok then
            wait until rx_ok for 20 * BIT_T;
        end if;
        assert rx_ok report "a UART nao enviou o caractere" severity failure;
        assert rx_char = x"4A"
            report "UART enviou 0x" & to_hstring(rx_char) & ", esperado 'J' (0x4A = 0x25 + 0x25)"
            severity failure;

        -- HLT: se a CPU continuasse, reexecutaria o autoteste e o progress acusaria.
        wait for 3000 * CLK_PERIOD;

        report "Autoteste da CPU passou: marcadores 01 02 03 04 A5 e 'J' na UART" severity note;
        finish;
    end process;
end architecture simulation;
