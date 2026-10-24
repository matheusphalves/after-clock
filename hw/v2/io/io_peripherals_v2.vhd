library ieee;
use ieee.std_logic_1164.all;

-- Bloco de E/S mapeada em memória da CPU v2 (endereços 0xF000-0xF007).
--   io_addr  nome          leitura                                       escrita
--   "000"    UART_DATA     último byte recebido (limpa RX_VALID/ERRO)    envia o byte se TX_READY=1
--   "001"    UART_STATUS   bit0 RX_VALID, bit1 TX_READY, bit2 FRAMING   (ignorada)
--   "010"    GPIO_IN       chaves/teclas (sincronizadas)                 (ignorada)
--   "011"    GPIO_OUT      valor atual dos LEDs                          define os LEDs
--   "100"    PS2_DATA      último scancode (limpa PS2_VALID/ERRO)        (ignorada)
--   "101"    PS2_STATUS    bit0 PS2_VALID, bit1 PS2_ERROR                (ignorada)
--   "110"    AUDIO         valor atual do DAC de 8 bits                  define o DAC
--   "111"    VIDEO_CTRL    bit7 VBLANK, bits5:0 = {bg, fg}               define fg (2:0) e bg (5:3)
--
-- Temporização igual à das memórias: leitura registrada (1 ciclo). Cada acesso deve durar
-- UM ciclo, pois ler UART_DATA e PS2_DATA tem efeito colateral (consome o dado).
entity io_peripherals_v2 is
    generic (
        CLKS_PER_BIT   : positive := 5208;  -- UART: 50 MHz / 9600 baud
        PS2_TIMEOUT    : positive := 100000
    );
    port (
        clk, reset : in  std_logic;
        io_sel     : in  std_logic;
        mem_read   : in  std_logic;
        mem_write  : in  std_logic;
        io_addr    : in  std_logic_vector(2 downto 0);
        io_wdata   : in  std_logic_vector(7 downto 0);
        io_rdata   : out std_logic_vector(7 downto 0);
        -- pinos externos
        uart_rx    : in  std_logic;
        uart_tx    : out std_logic;
        gpio_in    : in  std_logic_vector(7 downto 0);
        gpio_out   : out std_logic_vector(7 downto 0);
        ps2_clk    : in  std_logic;
        ps2_data   : in  std_logic;
        audio_out  : out std_logic_vector(7 downto 0);
        -- vídeo
        vblank     : in  std_logic;
        video_fg   : out std_logic_vector(2 downto 0);
        video_bg   : out std_logic_vector(2 downto 0)
    );
end entity io_peripherals_v2;

architecture rtl of io_peripherals_v2 is
    constant A_UART_DATA   : std_logic_vector(2 downto 0) := "000";
    constant A_UART_STATUS : std_logic_vector(2 downto 0) := "001";
    constant A_GPIO_IN     : std_logic_vector(2 downto 0) := "010";
    constant A_GPIO_OUT    : std_logic_vector(2 downto 0) := "011";
    constant A_PS2_DATA    : std_logic_vector(2 downto 0) := "100";
    constant A_PS2_STATUS  : std_logic_vector(2 downto 0) := "101";
    constant A_AUDIO       : std_logic_vector(2 downto 0) := "110";
    constant A_VIDEO_CTRL  : std_logic_vector(2 downto 0) := "111";

    signal read_en, write_en : std_logic;
    signal tx_start, tx_busy : std_logic;
    signal u_rx_data : std_logic_vector(7 downto 0);
    signal u_rx_done, u_rx_ferr : std_logic;
    signal k_data : std_logic_vector(7 downto 0);
    signal k_done, k_err : std_logic;

    signal rx_byte   : std_logic_vector(7 downto 0) := (others => '0');
    signal rx_valid, frame_error : std_logic := '0';
    signal ps2_byte  : std_logic_vector(7 downto 0) := (others => '0');
    signal ps2_valid, ps2_error : std_logic := '0';
    signal gpio_s1, gpio_s2, gpio_out_reg : std_logic_vector(7 downto 0) := (others => '0');
    signal audio_reg : std_logic_vector(7 downto 0) := (others => '0');
    signal fg_reg : std_logic_vector(2 downto 0) := "010"; -- verde
    signal bg_reg : std_logic_vector(2 downto 0) := "000"; -- preto
    signal rdata_reg : std_logic_vector(7 downto 0) := (others => '0');
begin
    read_en  <= io_sel and mem_read;
    write_en <= io_sel and mem_write;
    tx_start <= '1' when write_en = '1' and io_addr = A_UART_DATA and tx_busy = '0' else '0';

    u_tx : entity work.uart_tx
        generic map (CLKS_PER_BIT => CLKS_PER_BIT)
        port map (clk => clk, reset => reset, tx_start => tx_start, tx_data => io_wdata,
                  tx => uart_tx, tx_busy => tx_busy);
    u_rx : entity work.uart_rx
        generic map (CLKS_PER_BIT => CLKS_PER_BIT)
        port map (clk => clk, reset => reset, rx => uart_rx, rx_data => u_rx_data,
                  rx_done => u_rx_done, rx_frame_error => u_rx_ferr);
    u_ps2 : entity work.ps2_rx
        generic map (TIMEOUT_CYCLES => PS2_TIMEOUT)
        port map (clk => clk, reset => reset, ps2_clk => ps2_clk, ps2_data => ps2_data,
                  rx_data => k_data, rx_done => k_done, rx_error => k_err);

    process (clk)
    begin
        if rising_edge(clk) then
            gpio_s1 <= gpio_in;
            gpio_s2 <= gpio_s1;

            if reset = '1' then
                rx_byte <= (others => '0'); rx_valid <= '0'; frame_error <= '0';
                ps2_byte <= (others => '0'); ps2_valid <= '0'; ps2_error <= '0';
                gpio_out_reg <= (others => '0'); audio_reg <= (others => '0');
                fg_reg <= "010"; bg_reg <= "000";
                rdata_reg <= (others => '0');
            else
                -- Ler consome o dado; chegadas no mesmo ciclo prevalecem (atribuição posterior).
                if read_en = '1' and io_addr = A_UART_DATA then
                    rx_valid <= '0'; frame_error <= '0';
                end if;
                if u_rx_done = '1' then rx_byte <= u_rx_data; rx_valid <= '1'; end if;
                if u_rx_ferr = '1' then frame_error <= '1'; end if;

                if read_en = '1' and io_addr = A_PS2_DATA then
                    ps2_valid <= '0'; ps2_error <= '0';
                end if;
                if k_done = '1' then ps2_byte <= k_data; ps2_valid <= '1'; end if;
                if k_err = '1' then ps2_error <= '1'; end if;

                if write_en = '1' then
                    case io_addr is
                        when A_GPIO_OUT   => gpio_out_reg <= io_wdata;
                        when A_AUDIO      => audio_reg <= io_wdata;
                        when A_VIDEO_CTRL => fg_reg <= io_wdata(2 downto 0); bg_reg <= io_wdata(5 downto 3);
                        when others       => null;
                    end case;
                end if;

                if read_en = '1' then
                    case io_addr is
                        when A_UART_DATA   => rdata_reg <= rx_byte;
                        when A_UART_STATUS => rdata_reg <= "00000" & frame_error & (not tx_busy) & rx_valid;
                        when A_GPIO_IN     => rdata_reg <= gpio_s2;
                        when A_GPIO_OUT    => rdata_reg <= gpio_out_reg;
                        when A_PS2_DATA    => rdata_reg <= ps2_byte;
                        when A_PS2_STATUS  => rdata_reg <= "000000" & ps2_error & ps2_valid;
                        when A_AUDIO       => rdata_reg <= audio_reg;
                        when others        => rdata_reg <= vblank & "0" & bg_reg & fg_reg;
                    end case;
                end if;
            end if;
        end if;
    end process;

    io_rdata  <= rdata_reg;
    gpio_out  <= gpio_out_reg;
    audio_out <= audio_reg;
    video_fg  <= fg_reg;
    video_bg  <= bg_reg;
end architecture rtl;
