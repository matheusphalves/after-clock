library ieee;
use ieee.std_logic_1164.all;

-- Topo do computador para o KIT RZ-EasyFPGA A2.2 (sem VGA, sem PS/2, sem serial obrigatória).
-- Liga a MESMA CPU v2 (cpu_system_v2) aos pinos da placa e a um PAINEL FRONTAL montado na protoboard:
--   na placa:   clock (23), RESET (25), 4 teclas (88 a 91), 4 LEDs (87 a 84), buzzer (110), UART (114/115)
--   no painel:  8 LEDs do barramento de dados, 4 LEDs do estado da FSM, 1 LED de HALT, botão STEP,
--               botão RESET externo e um fio que escolhe o modo passo a passo
-- O que não tem pino (VGA, PS/2, DAC) fica dentro do projeto, sem ligação.
--
-- Mapa de E/S visto pela CPU:
--   GPIO_IN [3:0]  = teclas S1..S4 (1 = apertada); [7:4] = 0
--   GPIO_OUT[3:0]  = LEDs da placa (1 = aceso)
--   GPIO_OUT[7]    = buzzer (1 = soa): o pino vai a '0' ou fica solto ('Z'); só soa com a CPU RODANDO
--
-- Painel:
--   panel_data  = barramento de dados (DBUS) do último ciclo EXECUTADO (fica parado no passo a passo)
--   panel_state = estado da unidade de controle (0 a 11) = o PRÓXIMO ciclo a executar
--   panel_halt  = a CPU executou HLT
--   run_sw      = SOLTO (puxado a 1) = a CPU roda livre; LIGADO AO GND = passo a passo (1 ciclo de clock por aperto do STEP)
--   step_btn_n  = botão STEP (ativo em '0', para o GND)    reset_ext_n = botão RESET externo (ativo em '0', para o GND)
entity after_clock_kit_top is
    generic (
        CLKS_PER_BIT     : positive := 5208;   -- UART: 50 MHz / 9600 baud
        LED_ACTIVE_LOW   : boolean  := true;   -- LEDs DA PLACA: esquemático, acendem com nível baixo
        PANEL_ACTIVE_LOW : boolean  := false;  -- LEDs DO PAINEL: padrão = pino -> resistor -> LED -> GND (acendem com nível alto)
        DEBOUNCE_CYCLES  : positive := 500000  -- 10 ms a 50 MHz
    );
    port (
        clk         : in  std_logic;                        -- oscilador de 50 MHz
        reset_n     : in  std_logic;                        -- tecla RESET da placa (ativa em '0')
        key_n       : in  std_logic_vector(3 downto 0);     -- teclas S1 a S4 (ativas em '0')
        led         : out std_logic_vector(3 downto 0);     -- LED1 a LED4
        buzzer      : out std_logic;                        -- '0' soa, 'Z' silêncio
        uart_rx     : in  std_logic;
        uart_tx     : out std_logic;
        -- painel frontal
        panel_data  : out std_logic_vector(7 downto 0);     -- barramento de dados
        panel_state : out std_logic_vector(3 downto 0);     -- estado da FSM
        panel_halt  : out std_logic;                        -- HLT
        step_btn_n  : in  std_logic;                        -- botão STEP (ativo em '0')
        reset_ext_n : in  std_logic;                        -- botão RESET externo (ativo em '0')
        run_sw      : in  std_logic                         -- 1 (solto) = roda; 0 (ao GND) = passo a passo
    );
end entity after_clock_kit_top;

architecture rtl of after_clock_kit_top is
    signal rst_sync   : std_logic_vector(1 downto 0) := "11";
    signal por_cnt    : natural range 0 to 15 := 0;
    signal reset      : std_logic;
    signal gpio_in    : std_logic_vector(7 downto 0);
    signal gpio_out   : std_logic_vector(7 downto 0);
    signal p_data     : std_logic_vector(7 downto 0);
    signal p_state    : std_logic_vector(3 downto 0);
    signal p_halt     : std_logic;
    signal run_s      : std_logic_vector(1 downto 0) := "11";
    -- barramento "congelado" para o painel (ver abaixo)
    signal st_prev    : std_logic_vector(3 downto 0) := (others => '0');
    signal data_prev  : std_logic_vector(7 downto 0) := (others => '0');
    signal data_hold  : std_logic_vector(7 downto 0) := (others => '0');
begin
    -- Reset síncrono ativo em '1': qualquer um dos dois botões (invertido e sincronizado) OU reset de energização.
    process (clk)
    begin
        if rising_edge(clk) then
            rst_sync <= rst_sync(0) & (reset_n and reset_ext_n);
            run_s    <= run_s(0) & run_sw;
            if por_cnt /= 15 then
                por_cnt <= por_cnt + 1;
            end if;
        end if;
    end process;
    reset <= '1' when (rst_sync(1) = '0' or por_cnt /= 15) else '0';

    gpio_in <= "0000" & (not key_n);

    u_sys : entity work.cpu_system_v2
        generic map (CLKS_PER_BIT => CLKS_PER_BIT, PS2_TIMEOUT => 100000, DEBOUNCE_CYCLES => DEBOUNCE_CYCLES)
        port map (
            clk => clk, reset => reset,
            uart_rx => uart_rx, uart_tx => uart_tx,
            gpio_in => gpio_in, gpio_out => gpio_out,
            ps2_clk => '1', ps2_data => '1',
            audio_out => open,
            vga_hsync => open, vga_vsync => open, vga_rgb => open,
            run_sw => run_s(1), instr_sw => '0', step_btn => not step_btn_n,
            panel_addr => open, panel_data => p_data, panel_state => p_state, panel_halt => p_halt
        );

    -- O barramento de dados ao vivo só vale durante o UM ciclo de clock em que a CPU está ativa: no passo a passo, nos
    -- milhões de ciclos entre dois apertos do STEP a unidade de controle desliga todas as saídas e o barramento vale 0.
    -- Os LEDs mostrariam sempre 0. Por isso o painel guarda o valor do barramento do último ciclo EXECUTADO: quando o
    -- estado da FSM muda, o barramento do ciclo anterior (data_prev) é o do estado que acabou de rodar.
    -- Em execução livre o estado muda a cada ciclo, então o painel segue o barramento com um ciclo de atraso.
    process (clk)
    begin
        if rising_edge(clk) then
            st_prev   <= p_state;
            data_prev <= p_data;
            if p_state /= st_prev then
                data_hold <= data_prev;
            end if;
        end if;
    end process;

    led         <= not gpio_out(3 downto 0) when LED_ACTIVE_LOW else gpio_out(3 downto 0);
    panel_data  <= not data_hold when PANEL_ACTIVE_LOW else data_hold;
    panel_state <= not p_state when PANEL_ACTIVE_LOW else p_state;
    panel_halt  <= not p_halt  when PANEL_ACTIVE_LOW else p_halt;

    -- O buzzer só soa com a CPU rodando: no passo a passo ela congela, e um bit em '1' seria corrente contínua na bobina.
    buzzer <= '0' when (gpio_out(7) = '1' and run_s(1) = '1') else 'Z';
end architecture rtl;
