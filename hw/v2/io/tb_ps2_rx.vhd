library ieee;
use ieee.std_logic_1164.all;
use std.env.all;

entity tb_ps2_rx is
end entity tb_ps2_rx;

architecture simulation of tb_ps2_rx is
    constant CLK_PERIOD  : time := 20 ns;        -- 50 MHz
    constant PS2_HALF    : time := 1 us;         -- meio período do clock do teclado (acelerado)
    signal clk, reset : std_logic := '0';
    signal ps2_clk, ps2_data : std_logic := '1';
    signal rx_data : std_logic_vector(7 downto 0);
    signal rx_done, rx_error : std_logic;
    signal done_count, err_count : natural := 0;
    signal last_data : std_logic_vector(7 downto 0) := (others => '0');
begin
    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.ps2_rx
        generic map (TIMEOUT_CYCLES => 400)       -- 8 us
        port map (clk => clk, reset => reset, ps2_clk => ps2_clk, ps2_data => ps2_data,
                  rx_data => rx_data, rx_done => rx_done, rx_error => rx_error);

    counters : process (clk)
    begin
        if rising_edge(clk) then
            if rx_done = '1' then done_count <= done_count + 1; last_data <= rx_data; end if;
            if rx_error = '1' then err_count <= err_count + 1; end if;
        end if;
    end process;

    stimulus : process
        variable d, e : natural;

        -- Um bit do teclado: o dado muda com o clock em nível alto; a borda de descida amostra.
        procedure ps2_bit(b : std_logic) is
        begin
            ps2_data <= b;
            wait for PS2_HALF / 2;
            ps2_clk <= '0';
            wait for PS2_HALF;
            ps2_clk <= '1';
            wait for PS2_HALF / 2;
        end procedure;

        procedure ps2_frame(byte : std_logic_vector(7 downto 0); start_bit : std_logic;
                            bad_parity : boolean; stop_bit : std_logic) is
            variable p : std_logic;
        begin
            p := '1';                              -- paridade ímpar
            for i in 0 to 7 loop p := p xor byte(i); end loop;
            if bad_parity then p := not p; end if;
            ps2_bit(start_bit);
            for i in 0 to 7 loop ps2_bit(byte(i)); end loop;
            ps2_bit(p);
            ps2_bit(stop_bit);
            ps2_data <= '1';
            wait for 5 * PS2_HALF;
        end procedure;
    begin
        reset <= '1'; wait for 10 * CLK_PERIOD; reset <= '0'; wait for 10 * CLK_PERIOD;

        -- byte normal
        ps2_frame(x"1C", '0', false, '1');
        assert done_count = 1 and last_data = x"1C" report "scancode 0x1C nao recebido" severity failure;

        -- sequência de soltar tecla: F0 1C, e bytes com padrões extremos
        ps2_frame(x"F0", '0', false, '1');
        ps2_frame(x"1C", '0', false, '1');
        ps2_frame(x"00", '0', false, '1');
        ps2_frame(x"FF", '0', false, '1');
        assert done_count = 5 and last_data = x"FF" report "sequencia de bytes" severity failure;
        assert err_count = 0 report "nao deveria haver erro" severity failure;

        -- paridade errada: erro, sem byte
        d := done_count; e := err_count;
        ps2_frame(x"2B", '0', true, '1');
        assert err_count = e + 1 and done_count = d report "paridade errada deveria dar erro" severity failure;

        -- stop errado: erro, sem byte
        d := done_count; e := err_count;
        ps2_frame(x"2B", '0', false, '0');
        assert err_count = e + 1 and done_count = d report "stop errado deveria dar erro" severity failure;

        -- depois dos erros o receptor continua funcionando
        ps2_frame(x"5A", '0', false, '1');
        assert last_data = x"5A" and done_count = d + 1 report "recuperacao apos erro" severity failure;

        -- start bit inválido (dado alto na descida) é ignorado
        d := done_count; e := err_count;
        ps2_bit('1');
        wait for 5 * PS2_HALF;
        assert done_count = d and err_count = e report "start invalido deveria ser ignorado" severity failure;

        -- glitch curto (3 ciclos) no clock do teclado é filtrado
        ps2_data <= '0';
        ps2_clk <= '0'; wait for 3 * CLK_PERIOD; ps2_clk <= '1';
        wait for 3 * PS2_HALF; ps2_data <= '1';
        wait for 2 * PS2_HALF;
        ps2_frame(x"33", '0', false, '1');
        assert last_data = x"33" and done_count = d + 1 and err_count = e
            report "glitch no clock desalinhou o receptor" severity failure;

        -- quadro parcial abandonado: o timeout descarta e o próximo quadro sai certo
        d := done_count;
        ps2_bit('0'); ps2_bit('1'); ps2_bit('0'); ps2_bit('1'); ps2_bit('1');
        wait for 20 us;                               -- bem acima do timeout de 8 us
        ps2_frame(x"4D", '0', false, '1');
        assert last_data = x"4D" and done_count = d + 1 report "timeout nao ressincronizou" severity failure;

        report "Todos os testes de ps2_rx passaram" severity note;
        finish;
    end process;
end architecture simulation;
