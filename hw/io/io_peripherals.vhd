library ieee;
use ieee.std_logic_1164.all;

-- Bloco de E/S mapeada em memória (endereços 0xE0-0xE3 do mapa).
--   io_addr = mar_addr(1 downto 0)
--   "00" (0xE0) UART_DATA   : leitura = último byte recebido (limpa RX_VALID e
--                             FRAMING_ERROR); escrita = transmite o byte se TX_READY=1.
--   "01" (0xE1) UART_STATUS : bit0 RX_VALID, bit1 TX_READY, bit2 FRAMING_ERROR; demais 0.
--   "10" (0xE2) GPIO_IN     : leitura das chaves/teclas (sincronizadas).
--   "11" (0xE3) GPIO_OUT    : escrita/leitura dos LEDs.
--
-- Temporização, igual à da RAM: leitura registrada (dado disponível 1 ciclo
-- depois da borda em que io_sel e mem_read estavam ativos). A unidade de
-- controle deve manter mem_read e mem_write ativos por UM ciclo por acesso,
-- pois ler UART_DATA tem efeito colateral (consome o byte).
entity io_peripherals is
    generic (
        CLKS_PER_BIT : positive := 5208 -- 50 MHz / 9600 baud
    );
    port (
        -- Entradas do barramento:
        -- clk, reset: clock e reset síncrono ativo em '1'.
        -- io_sel: seleção vinda do decodificador de endereços.
        -- mem_read, mem_write: requisições (grupo MEM_CTRL).
        -- io_addr: dois bits baixos do MAR_ADDR.
        -- io_wdata: dado de escrita (DBUS).
        clk       : in  std_logic;
        reset     : in  std_logic;
        io_sel    : in  std_logic;
        mem_read  : in  std_logic;
        mem_write : in  std_logic;
        io_addr   : in  std_logic_vector(1 downto 0);
        io_wdata  : in  std_logic_vector(7 downto 0);

        -- Saída para o BUS_MUX:
        -- io_rdata: dado lido; mantém o último valor quando não há leitura.
        io_rdata  : out std_logic_vector(7 downto 0);

        -- Pinos externos:
        -- uart_rx, uart_tx: linhas seriais (lado TTL do transceiver da placa).
        -- gpio_in: chaves/teclas; gpio_out: LEDs.
        uart_rx   : in  std_logic;
        uart_tx   : out std_logic;
        gpio_in   : in  std_logic_vector(7 downto 0);
        gpio_out  : out std_logic_vector(7 downto 0)
    );
end entity io_peripherals;

architecture rtl of io_peripherals is
    constant ADDR_UART_DATA   : std_logic_vector(1 downto 0) := "00";
    constant ADDR_UART_STATUS : std_logic_vector(1 downto 0) := "01";
    constant ADDR_GPIO_IN     : std_logic_vector(1 downto 0) := "10";
    constant ADDR_GPIO_OUT    : std_logic_vector(1 downto 0) := "11";

    signal read_en      : std_logic;
    signal write_en     : std_logic;

    signal tx_start     : std_logic;
    signal tx_busy      : std_logic;
    signal rx_data      : std_logic_vector(7 downto 0);
    signal rx_done      : std_logic;
    signal rx_frame_err : std_logic;

    signal rx_byte      : std_logic_vector(7 downto 0) := (others => '0');
    signal rx_valid     : std_logic := '0';
    signal frame_error  : std_logic := '0';
    signal gpio_s1      : std_logic_vector(7 downto 0) := (others => '0');
    signal gpio_s2      : std_logic_vector(7 downto 0) := (others => '0');
    signal gpio_out_reg : std_logic_vector(7 downto 0) := (others => '0');
    signal rdata_reg    : std_logic_vector(7 downto 0) := (others => '0');
begin
    read_en  <= io_sel and mem_read;
    write_en <= io_sel and mem_write;

    -- Escrita em UART_DATA só transmite se o transmissor estiver livre.
    tx_start <= '1' when write_en = '1' and io_addr = ADDR_UART_DATA and tx_busy = '0'
                else '0';

    u_tx : entity work.uart_tx
        generic map (CLKS_PER_BIT => CLKS_PER_BIT)
        port map (
            clk      => clk,
            reset    => reset,
            tx_start => tx_start,
            tx_data  => io_wdata,
            tx       => uart_tx,
            tx_busy  => tx_busy
        );

    u_rx : entity work.uart_rx
        generic map (CLKS_PER_BIT => CLKS_PER_BIT)
        port map (
            clk            => clk,
            reset          => reset,
            rx             => uart_rx,
            rx_data        => rx_data,
            rx_done        => rx_done,
            rx_frame_error => rx_frame_err
        );

    process (clk)
    begin
        if rising_edge(clk) then
            -- Sincroniza as entradas externas (evita metaestabilidade).
            gpio_s1 <= gpio_in;
            gpio_s2 <= gpio_s1;

            if reset = '1' then
                rx_byte      <= (others => '0');
                rx_valid     <= '0';
                frame_error  <= '0';
                gpio_out_reg <= (others => '0');
                rdata_reg    <= (others => '0');
            else
                -- Ler UART_DATA consome o byte. As atribuições de chegada vêm
                -- depois, então um byte novo no mesmo ciclo prevalece.
                if read_en = '1' and io_addr = ADDR_UART_DATA then
                    rx_valid    <= '0';
                    frame_error <= '0';
                end if;
                if rx_done = '1' then
                    rx_byte  <= rx_data;
                    rx_valid <= '1';
                end if;
                if rx_frame_err = '1' then
                    frame_error <= '1';
                end if;

                if write_en = '1' and io_addr = ADDR_GPIO_OUT then
                    gpio_out_reg <= io_wdata;
                end if;

                if read_en = '1' then
                    case io_addr is
                        when ADDR_UART_DATA =>
                            rdata_reg <= rx_byte;
                        when ADDR_UART_STATUS =>
                            rdata_reg <= "00000" & frame_error & (not tx_busy) & rx_valid;
                        when ADDR_GPIO_IN =>
                            rdata_reg <= gpio_s2;
                        when others =>
                            rdata_reg <= gpio_out_reg;
                    end case;
                end if;
            end if;
        end if;
    end process;

    io_rdata <= rdata_reg;
    gpio_out <= gpio_out_reg;
end architecture rtl;
