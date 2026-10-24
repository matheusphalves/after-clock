library ieee;
use ieee.std_logic_1164.all;

-- Receptor de teclado PS/2 (dispositivo -> FPGA). Entrega os bytes brutos (scancodes
-- do conjunto 2, incluindo os prefixos 0xF0/0xE0); a decodificação é feita em software.
-- Quadro: 1 start (0), 8 dados (LSB primeiro), 1 paridade ímpar, 1 stop (1),
-- amostrado na borda de descida do clock do teclado (~10 a 16 kHz).
entity ps2_rx is
    generic (
        -- Se o clock do teclado ficar parado no meio de um quadro por mais do que isto,
        -- o receptor descarta o quadro parcial (50 MHz: 100000 ciclos = 2 ms).
        TIMEOUT_CYCLES : positive := 100000
    );
    port (
        clk      : in  std_logic;
        reset    : in  std_logic; -- síncrono, ativo em '1'
        ps2_clk  : in  std_logic; -- assíncrono, vem do teclado
        ps2_data : in  std_logic; -- assíncrono, vem do teclado
        rx_data  : out std_logic_vector(7 downto 0); -- último byte válido
        rx_done  : out std_logic; -- pulso de 1 ciclo: byte novo válido
        rx_error : out std_logic  -- pulso de 1 ciclo: start, paridade ou stop inválidos
    );
end entity ps2_rx;

architecture rtl of ps2_rx is
    signal data_s1, data_s2 : std_logic := '1';
    signal filt      : std_logic_vector(7 downto 0) := (others => '1');
    signal clk_f     : std_logic := '1'; -- clock do teclado filtrado
    signal clk_f_d   : std_logic := '1';
    signal bit_count : natural range 0 to 10 := 0;
    signal shreg     : std_logic_vector(7 downto 0) := (others => '0');
    signal parity_bit: std_logic := '0';
    signal timeout   : natural range 0 to TIMEOUT_CYCLES := 0;
    signal data_reg  : std_logic_vector(7 downto 0) := (others => '0');
    signal done_reg, err_reg : std_logic := '0';
begin
    process (clk)
        variable falling : boolean;
        variable parity_ok : std_logic;
    begin
        if rising_edge(clk) then
            -- sincroniza o dado e filtra o clock (precisa ficar 8 amostras estável)
            data_s1 <= ps2_data;
            data_s2 <= data_s1;
            filt <= filt(6 downto 0) & ps2_clk;
            if filt = "11111111" then
                clk_f <= '1';
            elsif filt = "00000000" then
                clk_f <= '0';
            end if;
            clk_f_d <= clk_f;
            falling := (clk_f_d = '1' and clk_f = '0');

            done_reg <= '0';
            err_reg  <= '0';

            if reset = '1' then
                bit_count <= 0;
                timeout   <= 0;
            else
                -- descarta quadro parcial se o clock do teclado parar
                if falling then
                    timeout <= 0;
                elsif bit_count /= 0 then
                    if timeout = TIMEOUT_CYCLES then
                        bit_count <= 0;
                        timeout   <= 0;
                    else
                        timeout <= timeout + 1;
                    end if;
                end if;

                if falling then
                    case bit_count is
                        when 0 =>
                            if data_s2 = '0' then bit_count <= 1; end if; -- start bit
                        when 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 =>
                            shreg(bit_count - 1) <= data_s2;
                            bit_count <= bit_count + 1;
                        when 9 =>
                            parity_bit <= data_s2;
                            bit_count  <= 10;
                        when 10 =>
                            -- paridade ímpar: total de '1' (dados + paridade) deve ser ímpar
                            parity_ok := parity_bit xor shreg(0) xor shreg(1) xor shreg(2) xor shreg(3)
                                         xor shreg(4) xor shreg(5) xor shreg(6) xor shreg(7);
                            if data_s2 = '1' and parity_ok = '1' then
                                data_reg <= shreg;
                                done_reg <= '1';
                            else
                                err_reg <= '1';
                            end if;
                            bit_count <= 0;
                    end case;
                end if;
            end if;
        end if;
    end process;

    rx_data  <= data_reg;
    rx_done  <= done_reg;
    rx_error <= err_reg;
end architecture rtl;
