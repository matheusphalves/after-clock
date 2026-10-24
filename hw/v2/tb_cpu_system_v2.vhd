library ieee;
use ieee.std_logic_1164.all;
use std.env.all;

-- Teste de sistema da CPU v2: roda o autoteste (sw/selftest/selftest_v2.asm, gravado na ROM por
-- rom_image_pkg) no computador completo e confere o que ele produz nos pinos. Depois testa o
-- painel frontal: passo a passo por ciclo e por instrução.
entity tb_cpu_system_v2 is
end entity tb_cpu_system_v2;

architecture simulation of tb_cpu_system_v2 is
    constant CLK_PERIOD : time := 20 ns;       -- 50 MHz
    constant CPB        : positive := 8;
    constant BIT_T      : time := CPB * CLK_PERIOD;

    type seq_t is array (0 to 10) of std_logic_vector(7 downto 0);
    constant EXPECTED : seq_t := (x"01", x"02", x"03", x"04", x"05", x"06", x"07", x"08",
                                  x"09", x"0A", x"A5");

    signal clk      : std_logic := '0';
    signal reset    : std_logic := '1';
    signal uart_rx  : std_logic := '1';
    signal uart_tx  : std_logic;
    signal gpio_in  : std_logic_vector(7 downto 0) := x"25";
    signal gpio_out : std_logic_vector(7 downto 0);
    signal ps2_clk, ps2_data : std_logic := '1';
    signal audio_out : std_logic_vector(7 downto 0);
    signal vga_hsync, vga_vsync : std_logic;
    signal vga_rgb : std_logic_vector(2 downto 0);
    signal run_sw   : std_logic := '1';
    signal instr_sw : std_logic := '0';
    signal step_btn : std_logic := '0';
    signal panel_addr : std_logic_vector(15 downto 0);
    signal panel_data : std_logic_vector(7 downto 0);
    signal panel_state : std_logic_vector(3 downto 0);
    signal panel_halt : std_logic;

    signal step     : natural := 0;
    signal rx_char  : std_logic_vector(7 downto 0) := (others => '0');
    signal rx_ok    : boolean := false;
    signal hs_falls : natural := 0;
    signal check_markers : boolean := true;
begin
    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.cpu_system_v2
        generic map (CLKS_PER_BIT => CPB, PS2_TIMEOUT => 1000, DEBOUNCE_CYCLES => 20)
        port map (clk => clk, reset => reset, uart_rx => uart_rx, uart_tx => uart_tx,
                  gpio_in => gpio_in, gpio_out => gpio_out, ps2_clk => ps2_clk, ps2_data => ps2_data,
                  audio_out => audio_out, vga_hsync => vga_hsync, vga_vsync => vga_vsync, vga_rgb => vga_rgb,
                  run_sw => run_sw, instr_sw => instr_sw, step_btn => step_btn,
                  panel_addr => panel_addr, panel_data => panel_data, panel_state => panel_state,
                  panel_halt => panel_halt);

    -- Os marcadores de progresso têm de aparecer em GPIO_OUT na ordem prevista.
    progress : process (gpio_out)
    begin
        if gpio_out'event and now > 0 ns and check_markers then
            assert step < EXPECTED'length
                report "GPIO_OUT mudou depois do fim do autoteste: 0x" & to_hstring(gpio_out)
                severity failure;
            assert gpio_out = EXPECTED(step)
                report "marcador fora de ordem: esperado 0x" & to_hstring(EXPECTED(step)) &
                       ", obtido 0x" & to_hstring(gpio_out)
                severity failure;
            step <= step + 1;
        end if;
    end process;

    -- Caractere enviado pela UART (medindo os bits de forma independente).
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

    -- O vídeo roda o tempo todo: hsync deve pulsar com o período de uma linha (800 pixels = 1600 clks).
    video_watch : process (vga_hsync)
        variable last : time := 0 ns;
    begin
        if falling_edge(vga_hsync) then
            hs_falls <= hs_falls + 1;
            if last /= 0 ns and check_markers then   -- só na fase 1 (reset reinicia a varredura)
                assert (now - last) = 1600 * CLK_PERIOD
                    report "periodo de linha do VGA errado: " & time'image(now - last) severity failure;
            end if;
            last := now;
        end if;
    end process;

    main : process
        variable base : std_logic_vector(15 downto 0);

        procedure press_button is
        begin
            step_btn <= '1'; wait for 1 us; step_btn <= '0'; wait for 1 us;
        end procedure;
    begin
        -- ----------------------------------------------------- fase 1: execução livre
        reset <= '1';
        wait for 5 * CLK_PERIOD;
        reset <= '0';

        wait until step = EXPECTED'length for 60000 * CLK_PERIOD;
        assert step = EXPECTED'length
            report "autoteste nao terminou: marcadores recebidos = " & integer'image(step) &
                   " (a CPU parou na etapa " & integer'image(step + 1) & ")"
            severity failure;
        if not rx_ok then
            wait until rx_ok for 20 * BIT_T;
        end if;
        assert rx_ok report "a UART nao enviou o caractere" severity failure;
        assert rx_char = x"4A"
            report "UART enviou 0x" & to_hstring(rx_char) & ", esperado 'J' (0x4A)" severity failure;
        assert audio_out = x"80" report "o autoteste deveria ter deixado 0x80 no DAC de audio" severity failure;
        wait for 20 * CLK_PERIOD;
        assert panel_halt = '1' report "o LED de HALT deveria acender depois do HLT" severity failure;
        -- HLT: nada mais pode mudar (o marcador de GPIO_OUT é vigiado pelo processo "progress").
        -- Enquanto isso o vídeo segue rodando: espera mais de 10 linhas (cada uma dura 32 us).
        wait for 20000 * CLK_PERIOD;
        assert hs_falls > 10 report "o VGA nao gerou hsync" severity failure;

        -- ----------------------------------------------------- fase 2: painel frontal
        check_markers <= false;
        run_sw <= '0'; instr_sw <= '0';
        reset <= '1'; wait for 5 * CLK_PERIOD; reset <= '0';
        wait for 100 * CLK_PERIOD;
        assert panel_state = x"0" and panel_addr = x"0000"
            report "apos o reset a CPU deveria estar no inicio da primeira instrucao" severity failure;
        wait for 2000 * CLK_PERIOD;
        assert panel_state = x"0" and panel_addr = x"0000"
            report "com RUN desligado a CPU deveria ficar congelada" severity failure;

        -- passo por CICLO: cada aperto avança exatamente um estado da FSM (0 -> 1 -> 2 -> 3)
        press_button;
        wait for 20 * CLK_PERIOD;
        assert panel_state = x"1" report "1o aperto: esperava S_RD, obtido " & to_hstring(panel_state) severity failure;
        press_button;
        wait for 20 * CLK_PERIOD;
        assert panel_state = x"2" report "2o aperto: esperava S_LD" severity failure;
        press_button;
        wait for 20 * CLK_PERIOD;
        assert panel_state = x"3" report "3o aperto: esperava S_DEC" severity failure;

        -- um aperto com repique (glitches curtos antes do nível estável) vale como UM passo
        step_btn <= '1'; wait for 3 * CLK_PERIOD; step_btn <= '0'; wait for 2 * CLK_PERIOD;
        step_btn <= '1'; wait for 4 * CLK_PERIOD; step_btn <= '0'; wait for 30 * CLK_PERIOD;
        assert panel_state = x"3" report "repique curto nao deveria contar como aperto" severity failure;
        press_button;
        wait for 20 * CLK_PERIOD;
        assert panel_state = x"1" or panel_state = x"4"
            report "4o aperto: esperava avancar um estado" severity failure;

        -- passo por INSTRUÇÃO: reinicia e executa as 3 primeiras instruções da ROM:
        --   LDI A,5 (0x00-0x01)   LDI B,3 (0x02-0x03)   ADD (0x04)
        run_sw <= '0'; instr_sw <= '1';
        reset <= '1'; wait for 5 * CLK_PERIOD; reset <= '0';
        wait for 100 * CLK_PERIOD;
        press_button; wait for 100 * CLK_PERIOD;
        assert panel_state = x"0" and panel_addr = x"0001"
            report "apos 1 instrucao: MAR=0x0001 e inicio da proxima. MAR=0x" & to_hstring(panel_addr)
            severity failure;
        press_button; wait for 100 * CLK_PERIOD;
        assert panel_state = x"0" and panel_addr = x"0003"
            report "apos 2 instrucoes: MAR=0x0003. MAR=0x" & to_hstring(panel_addr) severity failure;
        press_button; wait for 100 * CLK_PERIOD;
        assert panel_state = x"0" and panel_addr = x"0005"
            report "apos 3 instrucoes: MAR=0x0005. MAR=0x" & to_hstring(panel_addr) severity failure;

        -- e ao voltar para RUN, a CPU continua executando
        run_sw <= '1';
        wait for 200 * CLK_PERIOD;
        assert panel_addr /= x"0005" report "com RUN ligado a CPU deveria andar" severity failure;

        report "Todos os testes do sistema v2 passaram: marcadores 01..0A, A5, 'J' na UART, VGA e passo a passo" severity note;
        finish;
    end process;
end architecture simulation;
