library ieee;
use ieee.std_logic_1164.all;
use std.env.all;

-- Testa o topo da FPGA: reset de energização, polaridade das teclas (ativas em '0'),
-- conexão de chaves/LEDs e o reset pela tecla RESET.
entity tb_top is
end entity tb_top;

architecture simulation of tb_top is
    constant CLK_PERIOD : time := 20 ns;
    signal clk : std_logic := '0';
    signal reset_n : std_logic := '1';      -- tecla solta
    signal uart_rx : std_logic := '1';
    signal uart_tx : std_logic;
    signal key_n : std_logic_vector(3 downto 0) := "1011";   -- tecla 2 pressionada (nível 0)
    signal dip   : std_logic_vector(3 downto 0) := "0010";
    constant LED_AL : boolean := true;       -- polaridade real da placa (esquemático): LED acende com nível baixo
    signal led_pin, gpio_hi : std_logic_vector(3 downto 0);
    signal led : std_logic_vector(3 downto 0);   -- valor lógico dos LEDs: 1 = aceso
    signal ps2_clk, ps2_data : std_logic := '1';
    signal audio : std_logic_vector(7 downto 0);
    signal vga_hs, vga_vs, vga_r, vga_g, vga_b : std_logic;
    signal run_sw : std_logic := '1';
    signal instr_sw : std_logic := '0';
    signal step_btn_n : std_logic := '1';
    signal led_addr : std_logic_vector(15 downto 0);
    signal led_data : std_logic_vector(7 downto 0);
    signal led_state : std_logic_vector(3 downto 0);
    signal led_halt : std_logic;
begin
    clk <= not clk after CLK_PERIOD / 2;

    -- valor lógico dos LEDs (1 = aceso), independente da polaridade física
    led <= not led_pin when LED_AL else led_pin;

    dut : entity work.after_clock_hw_top
        generic map (CLKS_PER_BIT => 8, PS2_TIMEOUT => 1000, DEBOUNCE_CYCLES => 20, LED_ACTIVE_LOW => LED_AL)
        port map (clk => clk, reset_n => reset_n, uart_rx => uart_rx, uart_tx => uart_tx,
                  key_n => key_n, dip => dip, led => led_pin, gpio_hi => gpio_hi,
                  ps2_clk => ps2_clk, ps2_data => ps2_data, audio => audio,
                  vga_hs => vga_hs, vga_vs => vga_vs, vga_r => vga_r, vga_g => vga_g, vga_b => vga_b,
                  run_sw => run_sw, instr_sw => instr_sw, step_btn_n => step_btn_n,
                  led_addr => led_addr, led_data => led_data, led_state => led_state, led_halt => led_halt);

    process
    begin
        -- Sem apertar nada o reset de energização já deve ter liberado a CPU.
        -- O autoteste espera GPIO_IN = 0x25 = {dip=0010, teclas=0101}: com key_n = 1010
        -- (teclas 0 e 2 pressionadas), gpio_in[3:0] = not key_n = 0101.
        key_n <= "1010";
        dip   <= "0010";
        wait until led_halt = '1' for 100000 * CLK_PERIOD;
        assert led_halt = '1' report "a CPU nao chegou ao HLT depois do reset de energizacao" severity failure;
        -- O autoteste termina gravando 0xA5 em GPIO_OUT: o nibble baixo (5) vai aos LEDs,
        -- o alto (A) ao cabeçalho de expansão. Isso só ocorre se TODAS as checagens passaram.
        assert led = x"5" and gpio_hi = x"A"
            report "autoteste nao terminou com 0xA5 (led=" & to_hstring(led) & " gpio_hi=" & to_hstring(gpio_hi) & ")"
            severity failure;
        assert audio = x"80" report "audio" severity failure;

        -- Tecla RESET (ativa em '0'): reinicia a CPU; as saídas voltam a zero.
        reset_n <= '0';
        wait for 10 * CLK_PERIOD;
        assert led_pin = (3 downto 0 => '1') or not LED_AL
            report "com LEDs ativos em nivel baixo, todos devem estar APAGADOS (pino em 1) no reset" severity failure;
        assert led = x"0" and gpio_hi = x"0" and led_halt = '0'
            report "a tecla RESET deveria reiniciar o sistema" severity failure;
        reset_n <= '1';
        wait until led_halt = '1' for 100000 * CLK_PERIOD;
        assert led_halt = '1' and led = x"5" and gpio_hi = x"A"
            report "o autoteste deveria rodar de novo apos o RESET" severity failure;

        -- Se uma tecla estiver na polaridade errada, o autoteste falha (GPIO_IN diferente de 0x25).
        key_n <= "0101";     -- teclas 1 e 3 pressionadas: gpio_in = {0010, 1010} = 0x2A
        reset_n <= '0'; wait for 10 * CLK_PERIOD; reset_n <= '1';
        wait until led_halt = '1' for 100000 * CLK_PERIOD;
        assert led_halt = '1' and gpio_hi /= x"A"
            report "com GPIO_IN errado o autoteste nao deveria terminar com sucesso" severity failure;

        report "Todos os testes do topo passaram" severity note;
        finish;
    end process;
end architecture simulation;
