library ieee;
use ieee.std_logic_1164.all;

-- Receptor UART 8N1. A entrada rx é assíncrona e passa por 2 flip-flops.
-- Amostra cada bit no meio do período. Reset síncrono ativo em '1'.
entity uart_rx is
    generic (
        -- Ciclos de clock por bit (mesmo valor do transmissor).
        CLKS_PER_BIT : positive := 5208
    );
    port (
        -- Entradas:
        -- clk, reset: clock e reset síncrono ativo em '1'.
        -- rx: linha serial de entrada (assíncrona).
        clk            : in  std_logic;
        reset          : in  std_logic;
        rx             : in  std_logic;

        -- Saídas:
        -- rx_data: último byte recebido com stop bit válido.
        -- rx_done: pulso de 1 ciclo quando um byte válido chegou.
        -- rx_frame_error: pulso de 1 ciclo quando o stop bit veio em '0'.
        rx_data        : out std_logic_vector(7 downto 0);
        rx_done        : out std_logic;
        rx_frame_error : out std_logic
    );
end entity uart_rx;

architecture rtl of uart_rx is
    type state_t is (IDLE, START_BIT, DATA_BITS, STOP_BIT, WAIT_HIGH);

    signal rx_meta  : std_logic := '1';
    signal rx_sync  : std_logic := '1';
    signal state    : state_t := IDLE;
    signal clk_cnt  : natural range 0 to CLKS_PER_BIT - 1 := 0;
    signal bit_idx  : natural range 0 to 7 := 0;
    signal shreg    : std_logic_vector(7 downto 0) := (others => '0');
    signal data_reg : std_logic_vector(7 downto 0) := (others => '0');
    signal done_reg : std_logic := '0';
    signal ferr_reg : std_logic := '0';
begin
    process (clk)
    begin
        if rising_edge(clk) then
            rx_meta  <= rx;
            rx_sync  <= rx_meta;
            done_reg <= '0';
            ferr_reg <= '0';

            if reset = '1' then
                state   <= IDLE;
                clk_cnt <= 0;
                bit_idx <= 0;
            else
                case state is
                    when IDLE =>
                        clk_cnt <= 0;
                        bit_idx <= 0;
                        if rx_sync = '0' then
                            state <= START_BIT;
                        end if;

                    when START_BIT =>
                        -- Confirma o start bit no meio do período; rejeita ruído curto.
                        if clk_cnt = (CLKS_PER_BIT - 1) / 2 then
                            clk_cnt <= 0;
                            if rx_sync = '0' then
                                state <= DATA_BITS;
                            else
                                state <= IDLE;
                            end if;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;

                    when DATA_BITS =>
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt        <= 0;
                            shreg(bit_idx) <= rx_sync;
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
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt <= 0;
                            if rx_sync = '1' then
                                data_reg <= shreg;
                                done_reg <= '1';
                                state    <= IDLE;
                            else
                                ferr_reg <= '1';
                                state    <= WAIT_HIGH; -- espera a linha voltar a '1'
                            end if;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;

                    when WAIT_HIGH =>
                        if rx_sync = '1' then
                            state <= IDLE;
                        end if;
                end case;
            end if;
        end if;
    end process;

    rx_data        <= data_reg;
    rx_done        <= done_reg;
    rx_frame_error <= ferr_reg;
end architecture rtl;
