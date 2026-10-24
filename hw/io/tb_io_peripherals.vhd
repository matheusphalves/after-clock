library ieee;
use ieee.std_logic_1164.all;
use std.env.all;

entity tb_io_peripherals is
end entity tb_io_peripherals;

architecture simulation of tb_io_peripherals is
    constant CLK_PERIOD : time := 10 ns;
    constant CPB        : positive := 8;
    constant BIT_T      : time := CPB * CLK_PERIOD;

    constant A_DATA   : std_logic_vector(1 downto 0) := "00";
    constant A_STATUS : std_logic_vector(1 downto 0) := "01";
    constant A_GPIO_I : std_logic_vector(1 downto 0) := "10";
    constant A_GPIO_O : std_logic_vector(1 downto 0) := "11";

    signal clk       : std_logic := '0';
    signal reset     : std_logic := '1';
    signal io_sel    : std_logic := '0';
    signal mem_read  : std_logic := '0';
    signal mem_write : std_logic := '0';
    signal io_addr   : std_logic_vector(1 downto 0) := "00";
    signal io_wdata  : std_logic_vector(7 downto 0) := (others => '0');
    signal io_rdata  : std_logic_vector(7 downto 0);
    signal uart_rx   : std_logic := '1';
    signal uart_tx   : std_logic;
    signal gpio_in   : std_logic_vector(7 downto 0) := (others => '0');
    signal gpio_out  : std_logic_vector(7 downto 0);
    signal tx_falls  : natural := 0;
    signal tx_fall_time : time := 0 ns;
begin
    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.io_peripherals
        generic map (CLKS_PER_BIT => CPB)
        port map (
            clk => clk, reset => reset, io_sel => io_sel,
            mem_read => mem_read, mem_write => mem_write,
            io_addr => io_addr, io_wdata => io_wdata, io_rdata => io_rdata,
            uart_rx => uart_rx, uart_tx => uart_tx,
            gpio_in => gpio_in, gpio_out => gpio_out
        );

    -- Conta quadros transmitidos (bordas de descida da linha tx).
    tx_monitor : process (uart_tx)
    begin
        if falling_edge(uart_tx) then
            tx_falls     <= tx_falls + 1;
            tx_fall_time <= now;
        end if;
    end process;

    stimulus : process
        variable v        : std_logic_vector(7 downto 0);
        variable cap      : std_logic_vector(7 downto 0);
        variable falls0   : natural;

        procedure tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;

        -- Acesso de leitura de UM ciclo (como a unidade de controle fará).
        procedure io_read(a : std_logic_vector(1 downto 0); v : out std_logic_vector(7 downto 0)) is
        begin
            io_sel <= '1'; mem_read <= '1'; io_addr <= a;
            tick;
            io_sel <= '0'; mem_read <= '0';
            v := io_rdata;
        end procedure;

        procedure io_write(a : std_logic_vector(1 downto 0); d : std_logic_vector(7 downto 0)) is
        begin
            io_sel <= '1'; mem_write <= '1'; io_addr <= a; io_wdata <= d;
            tick;
            io_sel <= '0'; mem_write <= '0';
        end procedure;

        procedure send_serial(b : std_logic_vector(7 downto 0); stop : std_logic) is
        begin
            uart_rx <= '0';
            wait for BIT_T;
            for i in 0 to 7 loop
                uart_rx <= b(i);
                wait for BIT_T;
            end loop;
            uart_rx <= stop;
            wait for BIT_T;
            uart_rx <= '1';
            wait for 2 * BIT_T;
        end procedure;
    begin
        reset <= '1';
        tick; tick;
        reset <= '0';
        tick;

        -- Estado inicial: apenas TX_READY.
        io_read(A_STATUS, v);
        assert v = x"02" report "status inicial deveria ser 0x02 (TX_READY)" severity failure;

        -- GPIO de saída: escrita, leitura de volta, e escrita ignorada sem io_sel.
        io_write(A_GPIO_O, x"3C");
        assert gpio_out = x"3C" report "gpio_out nao recebeu a escrita" severity failure;
        io_read(A_GPIO_O, v);
        assert v = x"3C" report "leitura de GPIO_OUT incorreta" severity failure;
        mem_write <= '1'; io_addr <= A_GPIO_O; io_wdata <= x"FF"; io_sel <= '0';
        tick;
        mem_write <= '0';
        assert gpio_out = x"3C" report "escrita sem io_sel nao deveria ter efeito" severity failure;
        io_write(A_STATUS, x"FF");   -- UART_STATUS é somente leitura
        io_write(A_GPIO_I, x"FF");   -- GPIO_IN é somente leitura
        assert gpio_out = x"3C" report "escrita em registrador RO alterou gpio_out" severity failure;

        -- GPIO de entrada (passa pelo sincronizador de 2 estágios).
        gpio_in <= x"A5";
        tick; tick; tick;
        io_read(A_GPIO_I, v);
        assert v = x"A5" report "leitura de GPIO_IN incorreta" severity failure;

        -- A leitura é registrada: o valor se mantém quando não há novo acesso.
        gpio_in <= x"11";
        tick; tick; tick;
        assert io_rdata = x"A5" report "io_rdata deveria manter o ultimo valor lido" severity failure;

        -- Transmissão: byte aparece serializado; TX_READY cai e volta.
        falls0 := tx_falls;
        io_write(A_DATA, x"41");
        io_read(A_STATUS, v);
        assert v(1) = '0' report "TX_READY deveria cair durante a transmissao" severity failure;
        -- Segunda escrita com o TX ocupado é ignorada.
        io_write(A_DATA, x"42");
        -- O start bit pode ja ter comecado: mede a partir do instante da descida.
        assert tx_falls = falls0 + 1 report "start bit nao iniciou" severity failure;
        wait for (tx_fall_time + BIT_T / 2) - now;
        assert uart_tx = '0' report "start bit deveria ser 0" severity failure;
        for i in 0 to 7 loop
            wait for BIT_T;
            cap(i) := uart_tx;
        end loop;
        assert cap = x"41" report "byte transmitido incorreto" severity failure;
        wait for BIT_T;
        assert uart_tx = '1' report "stop bit deveria ser 1" severity failure;
        -- A escrita ignorada (0x42) nao pode gerar um segundo quadro: a linha fica ociosa.
        falls0 := tx_falls;
        wait for 20 * BIT_T;
        assert tx_falls = falls0
            report "segundo quadro transmitido: escrita com TX ocupado nao foi ignorada" severity failure;
        io_read(A_STATUS, v);
        assert v(1) = '1' report "TX_READY deveria voltar a 1" severity failure;

        -- Recepção: RX_VALID sobe, ler UART_DATA devolve o byte e limpa RX_VALID.
        send_serial(x"5A", '1');
        io_read(A_STATUS, v);
        assert v = x"03" report "status apos recepcao deveria ser 0x03" severity failure;
        io_read(A_DATA, v);
        assert v = x"5A" report "UART_DATA incorreto" severity failure;
        io_read(A_STATUS, v);
        assert v = x"02" report "ler UART_DATA deveria limpar RX_VALID" severity failure;

        -- Sem leitura entre dois bytes, vale o mais recente.
        send_serial(x"11", '1');
        send_serial(x"22", '1');
        io_read(A_DATA, v);
        assert v = x"22" report "o byte mais recente deveria prevalecer" severity failure;

        -- Erro de framing: bit2 sobe e é limpo pela leitura de UART_DATA.
        send_serial(x"77", '0');
        io_read(A_STATUS, v);
        assert v(2) = '1' report "FRAMING_ERROR deveria subir" severity failure;
        assert v(0) = '0' report "quadro invalido nao deveria marcar RX_VALID" severity failure;
        io_read(A_DATA, v);
        io_read(A_STATUS, v);
        assert v(2) = '0' report "ler UART_DATA deveria limpar FRAMING_ERROR" severity failure;

        -- Reset limpa saída GPIO e RX_VALID.
        send_serial(x"99", '1');
        reset <= '1';
        tick;
        reset <= '0';
        tick;
        assert gpio_out = x"00" report "reset deveria limpar gpio_out" severity failure;
        io_read(A_STATUS, v);
        assert v(0) = '0' report "reset deveria limpar RX_VALID" severity failure;

        report "Todos os testes de io_peripherals passaram" severity note;
        finish;
    end process;
end architecture simulation;
