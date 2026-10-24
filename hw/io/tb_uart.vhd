library ieee;
use ieee.std_logic_1164.all;
use std.env.all;

entity tb_uart is
end entity tb_uart;

architecture simulation of tb_uart is
    constant CLK_PERIOD : time := 10 ns;
    constant CPB        : positive := 8;              -- ciclos por bit (simulação rápida)
    constant BIT_T      : time := CPB * CLK_PERIOD;

    signal clk       : std_logic := '0';
    signal reset     : std_logic := '1';
    signal tx_start  : std_logic := '0';
    signal tx_data   : std_logic_vector(7 downto 0) := (others => '0');
    signal tx_line   : std_logic;
    signal tx_busy   : std_logic;
    signal manual_rx : std_logic := '1';
    signal use_loop  : std_logic := '1';
    signal rx_in     : std_logic;
    signal rx_data   : std_logic_vector(7 downto 0);
    signal rx_done   : std_logic;
    signal rx_ferr   : std_logic;
    signal done_count : natural := 0;
    signal ferr_count : natural := 0;
begin
    clk <= not clk after CLK_PERIOD / 2;
    rx_in <= tx_line when use_loop = '1' else manual_rx;

    u_tx : entity work.uart_tx
        generic map (CLKS_PER_BIT => CPB)
        port map (clk => clk, reset => reset, tx_start => tx_start,
                  tx_data => tx_data, tx => tx_line, tx_busy => tx_busy);

    u_rx : entity work.uart_rx
        generic map (CLKS_PER_BIT => CPB)
        port map (clk => clk, reset => reset, rx => rx_in,
                  rx_data => rx_data, rx_done => rx_done, rx_frame_error => rx_ferr);

    counters : process (clk)
    begin
        if rising_edge(clk) then
            if rx_done = '1' then
                done_count <= done_count + 1;
            end if;
            if rx_ferr = '1' then
                ferr_count <= ferr_count + 1;
            end if;
        end if;
    end process;

    stimulus : process
        type byte_array is array (natural range <>) of std_logic_vector(7 downto 0);
        constant TEST_BYTES : byte_array := (x"00", x"FF", x"55", x"A5", x"3C", x"81");
        variable expected   : natural;
        variable cap        : std_logic_vector(7 downto 0);

        procedure tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;

        procedure send_byte(b : std_logic_vector(7 downto 0)) is
        begin
            tx_data  <= b;
            tx_start <= '1';
            tick;
            tx_start <= '0';
        end procedure;

        -- Gera um quadro serial "à mão" (para testar ruído e erro de stop bit).
        procedure send_manual(b : std_logic_vector(7 downto 0); stop : std_logic) is
        begin
            manual_rx <= '0';
            wait for BIT_T;
            for i in 0 to 7 loop
                manual_rx <= b(i);
                wait for BIT_T;
            end loop;
            manual_rx <= stop;
            wait for BIT_T;
            manual_rx <= '1';
        end procedure;
    begin
        reset <= '1';
        tick; tick;
        reset <= '0';
        tick;
        assert tx_line = '1' report "linha tx deveria ficar em 1 ociosa" severity failure;
        assert tx_busy = '0' report "tx_busy deveria ser 0 ocioso" severity failure;

        -- Loopback TX -> RX com vários bytes.
        for n in TEST_BYTES'range loop
            expected := done_count + 1;
            send_byte(TEST_BYTES(n));
            assert tx_busy = '1' report "tx_busy deveria subir apos tx_start" severity failure;
            wait until rx_done = '1' for 20 * BIT_T;
            tick; tick;
            assert done_count = expected
                report "RX nao recebeu o byte " & integer'image(n) severity failure;
            assert rx_data = TEST_BYTES(n)
                report "byte recebido diferente do enviado, indice " & integer'image(n)
                severity failure;
            wait until tx_busy = '0' for 20 * BIT_T;
            tick;
            assert tx_busy = '0' report "tx_busy nao caiu" severity failure;
        end loop;
        assert ferr_count = 0 report "erro de framing inesperado no loopback" severity failure;

        -- Quadro TX medido de forma independente do RX: 1 start, 8 dados LSB primeiro, 1 stop.
        send_byte(x"A6");
        wait until tx_line = '0';
        wait for BIT_T / 2;
        assert tx_line = '0' report "start bit deveria ser 0" severity failure;
        for i in 0 to 7 loop
            wait for BIT_T;
            cap(i) := tx_line;
        end loop;
        assert cap = x"A6" report "bits de dados fora de ordem ou errados no TX" severity failure;
        wait for BIT_T;
        assert tx_line = '1' report "stop bit deveria ser 1" severity failure;
        wait until tx_busy = '0' for 20 * BIT_T;
        tick;

        -- Daqui em diante, o RX recebe uma linha controlada pelo testbench.
        use_loop <= '0';
        wait for 4 * BIT_T;

        -- Pulso curto de ruído (menor que meio bit) não gera byte nem erro.
        expected := done_count;
        manual_rx <= '0';
        wait for 2 * CLK_PERIOD;
        manual_rx <= '1';
        wait for 4 * BIT_T;
        assert done_count = expected and ferr_count = 0
            report "ruido curto nao deveria ser interpretado como quadro" severity failure;

        -- Stop bit em 0: erro de framing, sem byte valido.
        expected := done_count;
        send_manual(x"55", '0');
        wait for 4 * BIT_T;
        assert ferr_count = 1 report "erro de framing nao detectado" severity failure;
        assert done_count = expected report "quadro invalido nao deveria gerar byte" severity failure;

        -- Recupera: um quadro valido logo depois e recebido normalmente.
        send_manual(x"A5", '1');
        wait for 2 * BIT_T;
        assert done_count = expected + 1 report "RX nao se recuperou do erro" severity failure;
        assert rx_data = x"A5" report "byte apos recuperacao incorreto" severity failure;

        report "Todos os testes de uart passaram" severity note;
        finish;
    end process;
end architecture simulation;
