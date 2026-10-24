library ieee;
use ieee.std_logic_1164.all;

-- Transmissor UART 8N1 (1 start, 8 dados LSB primeiro, 1 stop).
-- Reset síncrono ativo em '1'. A linha tx fica em '1' quando ociosa.
entity uart_tx is
    generic (
        -- Ciclos de clock por bit = frequência do clock / baud rate.
        -- Padrão: 50 MHz / 9600 baud = 5208.
        CLKS_PER_BIT : positive := 5208
    );
    port (
        -- Entradas:
        -- clk, reset: clock e reset síncrono ativo em '1'.
        -- tx_start: pulso de 1 ciclo que inicia o envio de tx_data (ignorado se ocupado).
        -- tx_data: byte a transmitir; capturado na borda em que tx_start='1'.
        clk      : in  std_logic;
        reset    : in  std_logic;
        tx_start : in  std_logic;
        tx_data  : in  std_logic_vector(7 downto 0);

        -- Saídas:
        -- tx: linha serial.
        -- tx_busy: '1' desde o ciclo seguinte ao tx_start até o fim do bit de stop.
        tx       : out std_logic;
        tx_busy  : out std_logic
    );
end entity uart_tx;

architecture rtl of uart_tx is
    type state_t is (IDLE, START_BIT, DATA_BITS, STOP_BIT);

    signal state   : state_t := IDLE;
    signal clk_cnt : natural range 0 to CLKS_PER_BIT - 1 := 0;
    signal bit_idx : natural range 0 to 7 := 0;
    signal shreg   : std_logic_vector(7 downto 0) := (others => '0');
    signal tx_reg  : std_logic := '1';
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state   <= IDLE;
                tx_reg  <= '1';
                clk_cnt <= 0;
                bit_idx <= 0;
            else
                case state is
                    when IDLE =>
                        tx_reg  <= '1';
                        clk_cnt <= 0;
                        bit_idx <= 0;
                        if tx_start = '1' then
                            shreg <= tx_data;
                            state <= START_BIT;
                        end if;

                    when START_BIT =>
                        tx_reg <= '0';
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt <= 0;
                            state   <= DATA_BITS;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;

                    when DATA_BITS =>
                        tx_reg <= shreg(bit_idx);
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt <= 0;
                            if bit_idx = 7 then
                                bit_idx <= 0;
                                state   <= STOP_BIT;
                            else
                                bit_idx <= bit_idx + 1;
                            end if;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;

                    when STOP_BIT =>
                        tx_reg <= '1';
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt <= 0;
                            state   <= IDLE;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;
                end case;
            end if;
        end if;
    end process;

    tx      <= tx_reg;
    tx_busy <= '0' when state = IDLE else '1';
end architecture rtl;
