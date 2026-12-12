library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Teste de placa (bring-up) do kit RZ-EasyFPGA A2.2: NÃO usa a CPU. Serve para conferir os pinos,
-- as polaridades e o clock da placa antes de gravar o computador.
--
--   * "LED correndo": um LED aceso por vez, mudando a cada 0,5 s (50 MHz). Confere o clock e a
--     ORDEM dos LEDs: devem acender na sequência LED1, LED2, LED3, LED4 da serigrafia.
--   * Apertar uma tecla (S1 a S4) ou mover a chave DIP: o LED de mesmo número acende enquanto a
--     tecla estiver apertada. Confere a polaridade das teclas e se a DIP divide os pinos com elas.
--   * Segurar o RESET: os 4 LEDs acendem juntos. Confere o pino do RESET.
--   * Serial (precisa do adaptador USB-RS232): 1 s depois de ligar envia um banner e depois ecoa
--     tudo o que receber (9600 baud, 8N1). Confere os pinos da UART e o cabo.
entity board_test is
    generic (
        CLKS_PER_BIT   : positive := 5208;         -- 50 MHz / 9600 baud
        STEP_CYCLES    : positive := 25_000_000;   -- 0,5 s por passo do LED correndo
        BOOT_CYCLES    : positive := 50_000_000;   -- 1 s de espera antes do banner
        LED_ACTIVE_LOW : boolean  := true          -- esquemático: o LED acende com nível baixo
    );
    port (
        clk     : in  std_logic;
        reset_n : in  std_logic;                    -- tecla RESET (ativa em '0')
        key_n   : in  std_logic_vector(3 downto 0); -- teclas S1 a S4 (ativas em '0')
        led     : out std_logic_vector(3 downto 0); -- LED1 a LED4
        uart_rx : in  std_logic;
        uart_tx : out std_logic
    );
end entity board_test;

architecture rtl of board_test is
    constant BANNER : string := "After Clock - teste de placa" & character'val(13) & character'val(10);

    signal rst_sync  : std_logic_vector(1 downto 0) := "11";
    signal key_sync1 : std_logic_vector(3 downto 0) := (others => '1');
    signal key_sync2 : std_logic_vector(3 downto 0) := (others => '1');
    signal por_cnt   : natural range 0 to 15 := 0;
    signal reset     : std_logic;                   -- reset só da UART (ao ligar)

    signal step_cnt  : natural range 0 to STEP_CYCLES - 1 := 0;
    signal pos       : natural range 0 to 3 := 0;
    signal led_on    : std_logic_vector(3 downto 0);  -- 1 = aceso

    signal rx_data, tx_data : std_logic_vector(7 downto 0) := (others => '0');
    signal rx_done, rx_err, tx_start, tx_busy : std_logic;
    signal pend_data  : std_logic_vector(7 downto 0) := (others => '0');
    signal pend_valid : std_logic := '0';
    signal boot_cnt   : natural range 0 to BOOT_CYCLES := 0;
    signal bidx       : natural range 0 to BANNER'length := BANNER'length;  -- BANNER'length = nada a enviar
    signal gap        : natural range 0 to 3 := 0;
begin
    -- sincroniza as entradas e conta o tempo
    process (clk)
    begin
        if rising_edge(clk) then
            rst_sync  <= rst_sync(0) & reset_n;
            key_sync1 <= key_n;
            key_sync2 <= key_sync1;
            if por_cnt /= 15 then
                por_cnt <= por_cnt + 1;
            end if;
            if step_cnt = STEP_CYCLES - 1 then
                step_cnt <= 0;
                if pos = 3 then pos <= 0; else pos <= pos + 1; end if;
            else
                step_cnt <= step_cnt + 1;
            end if;
        end if;
    end process;
    reset <= '1' when por_cnt /= 15 else '0';

    -- o que cada LED mostra, em ordem de prioridade: RESET apertado, tecla apertada, LED correndo
    process (all)
    begin
        led_on <= (others => '0');
        if rst_sync(1) = '0' then
            led_on <= (others => '1');
        elsif key_sync2 /= "1111" then
            led_on <= not key_sync2;
        else
            led_on(pos) <= '1';
        end if;
    end process;
    led <= not led_on when LED_ACTIVE_LOW else led_on;

    u_tx : entity work.uart_tx
        generic map (CLKS_PER_BIT => CLKS_PER_BIT)
        port map (clk => clk, reset => reset, tx_start => tx_start, tx_data => tx_data,
                  tx => uart_tx, tx_busy => tx_busy);

    u_rx : entity work.uart_rx
        generic map (CLKS_PER_BIT => CLKS_PER_BIT)
        port map (clk => clk, reset => reset, rx => uart_rx, rx_data => rx_data,
                  rx_done => rx_done, rx_frame_error => rx_err);

    -- envia o banner uma vez e depois ecoa o que chegar
    process (clk)
    begin
        if rising_edge(clk) then
            tx_start <= '0';
            if reset = '1' then
                pend_valid <= '0';
                boot_cnt   <= 0;
                bidx       <= BANNER'length;
                gap        <= 0;
            else
                if boot_cnt < BOOT_CYCLES then
                    boot_cnt <= boot_cnt + 1;
                    if boot_cnt = BOOT_CYCLES - 1 then
                        bidx <= 0;
                    end if;
                end if;
                if gap > 0 then
                    gap <= gap - 1;
                elsif tx_busy = '0' and tx_start = '0' then
                    if pend_valid = '1' then
                        tx_data    <= pend_data;
                        tx_start   <= '1';
                        pend_valid <= '0';
                        gap        <= 3;
                    elsif bidx < BANNER'length then
                        tx_data  <= std_logic_vector(to_unsigned(character'pos(BANNER(bidx + 1)), 8));
                        tx_start <= '1';
                        bidx     <= bidx + 1;
                        gap      <= 3;
                    end if;
                end if;
                if rx_done = '1' then                -- por último: vence o "pend_valid <= '0'" acima
                    pend_data  <= rx_data;
                    pend_valid <= '1';
                end if;
            end if;
        end if;
    end process;
end architecture rtl;
