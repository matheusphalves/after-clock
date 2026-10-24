library ieee;
use ieee.std_logic_1164.all;
use std.env.all;

entity tb_io_v2 is
end entity tb_io_v2;

architecture simulation of tb_io_v2 is
    constant CLK_PERIOD : time := 20 ns;
    constant CPB : positive := 8;
    constant BIT_T : time := CPB * CLK_PERIOD;
    constant PS2_HALF : time := 1 us;

    signal clk, reset : std_logic := '0';
    signal io_sel, mem_read, mem_write : std_logic := '0';
    signal io_addr : std_logic_vector(2 downto 0) := "000";
    signal io_wdata : std_logic_vector(7 downto 0) := (others => '0');
    signal io_rdata : std_logic_vector(7 downto 0);
    signal uart_rx : std_logic := '1';
    signal uart_tx : std_logic;
    signal gpio_in, gpio_out, audio_out : std_logic_vector(7 downto 0) := (others => '0');
    signal ps2_clk, ps2_data : std_logic := '1';
    signal vblank : std_logic := '0';
    signal video_fg, video_bg : std_logic_vector(2 downto 0);
begin
    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.io_peripherals_v2
        generic map (CLKS_PER_BIT => CPB, PS2_TIMEOUT => 400)
        port map (clk => clk, reset => reset, io_sel => io_sel, mem_read => mem_read,
                  mem_write => mem_write, io_addr => io_addr, io_wdata => io_wdata, io_rdata => io_rdata,
                  uart_rx => uart_rx, uart_tx => uart_tx, gpio_in => gpio_in, gpio_out => gpio_out,
                  ps2_clk => ps2_clk, ps2_data => ps2_data, audio_out => audio_out,
                  vblank => vblank, video_fg => video_fg, video_bg => video_bg);

    stimulus : process
        variable v : std_logic_vector(7 downto 0);
        variable cap : std_logic_vector(7 downto 0);
        variable t_fall : time;

        procedure tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;
        procedure io_read(a : std_logic_vector(2 downto 0); r : out std_logic_vector(7 downto 0)) is
        begin
            io_sel <= '1'; mem_read <= '1'; io_addr <= a;
            tick;
            io_sel <= '0'; mem_read <= '0';
            r := io_rdata;
        end procedure;
        procedure io_write(a : std_logic_vector(2 downto 0); d : std_logic_vector(7 downto 0)) is
        begin
            io_sel <= '1'; mem_write <= '1'; io_addr <= a; io_wdata <= d;
            tick;
            io_sel <= '0'; mem_write <= '0';
        end procedure;
        procedure send_serial(b : std_logic_vector(7 downto 0); stop : std_logic) is
        begin
            uart_rx <= '0'; wait for BIT_T;
            for i in 0 to 7 loop uart_rx <= b(i); wait for BIT_T; end loop;
            uart_rx <= stop; wait for BIT_T;
            uart_rx <= '1'; wait for 2 * BIT_T;
        end procedure;
        procedure ps2_bit(b : std_logic) is
        begin
            ps2_data <= b; wait for PS2_HALF / 2;
            ps2_clk <= '0'; wait for PS2_HALF; ps2_clk <= '1'; wait for PS2_HALF / 2;
        end procedure;
        procedure ps2_frame(byte : std_logic_vector(7 downto 0); bad_parity : boolean) is
            variable p : std_logic;
        begin
            p := '1';
            for i in 0 to 7 loop p := p xor byte(i); end loop;
            if bad_parity then p := not p; end if;
            ps2_bit('0');
            for i in 0 to 7 loop ps2_bit(byte(i)); end loop;
            ps2_bit(p); ps2_bit('1');
            ps2_data <= '1'; wait for 4 * PS2_HALF;
        end procedure;
    begin
        reset <= '1'; tick; tick; reset <= '0'; tick;

        -- estado inicial
        io_read("001", v); assert v = x"02" report "UART_STATUS inicial deveria ser 0x02" severity failure;
        io_read("101", v); assert v = x"00" report "PS2_STATUS inicial" severity failure;
        io_read("111", v); assert v = x"02" report "VIDEO_CTRL inicial (fg verde, bg preto)" severity failure;
        assert video_fg = "010" and video_bg = "000" report "cores iniciais" severity failure;

        -- GPIO
        io_write("011", x"3C");
        assert gpio_out = x"3C" report "gpio_out" severity failure;
        io_read("011", v); assert v = x"3C" report "GPIO_OUT leitura" severity failure;
        gpio_in <= x"A5"; tick; tick; tick;
        io_read("010", v); assert v = x"A5" report "GPIO_IN" severity failure;
        io_write("010", x"FF"); io_write("001", x"FF"); io_write("101", x"FF"); io_write("100", x"FF");
        assert gpio_out = x"3C" report "escrita em registrador RO nao deveria ter efeito" severity failure;
        -- escrita sem io_sel é ignorada
        mem_write <= '1'; io_addr <= "011"; io_wdata <= x"FF"; tick; mem_write <= '0';
        assert gpio_out = x"3C" report "escrita sem io_sel" severity failure;

        -- AUDIO (DAC)
        io_write("110", x"80");
        assert audio_out = x"80" report "audio_out" severity failure;
        io_read("110", v); assert v = x"80" report "AUDIO leitura" severity failure;

        -- VIDEO_CTRL e VBLANK
        io_write("111", "00" & "101" & "011");
        assert video_fg = "011" and video_bg = "101" report "cores fg/bg" severity failure;
        io_read("111", v); assert v = "00101011" report "VIDEO_CTRL leitura sem vblank" severity failure;
        vblank <= '1'; tick; tick;
        io_read("111", v); assert v = "10101011" report "VBLANK deveria aparecer no bit 7" severity failure;
        vblank <= '0';

        -- UART: transmissão
        io_write("000", x"41");
        wait until uart_tx = '0';
        t_fall := now;
        io_read("001", v); assert v(1) = '0' report "TX_READY deveria cair" severity failure;
        wait for (t_fall + BIT_T / 2) - now;
        assert uart_tx = '0' report "start bit" severity failure;
        for i in 0 to 7 loop wait for BIT_T; cap(i) := uart_tx; end loop;
        assert cap = x"41" report "byte transmitido" severity failure;
        wait for 2 * BIT_T;
        io_read("001", v); assert v(1) = '1' report "TX_READY deveria voltar" severity failure;

        -- UART: recepção e erro de framing
        send_serial(x"5A", '1');
        io_read("001", v); assert v = x"03" report "status apos recepcao" severity failure;
        io_read("000", v); assert v = x"5A" report "UART_DATA" severity failure;
        io_read("001", v); assert v = x"02" report "ler UART_DATA deveria limpar RX_VALID" severity failure;
        send_serial(x"77", '0');
        io_read("001", v); assert v(2) = '1' and v(0) = '0' report "FRAMING_ERROR" severity failure;
        io_read("000", v);
        io_read("001", v); assert v(2) = '0' report "ler UART_DATA limpa FRAMING_ERROR" severity failure;

        -- PS/2: recebimento, consumo e erro
        ps2_frame(x"1C", false);
        io_read("101", v); assert v = x"01" report "PS2_VALID deveria subir" severity failure;
        io_read("100", v); assert v = x"1C" report "PS2_DATA" severity failure;
        io_read("101", v); assert v = x"00" report "ler PS2_DATA deveria limpar PS2_VALID" severity failure;
        ps2_frame(x"F0", false); ps2_frame(x"1C", false);          -- sem leitura entre os dois
        io_read("100", v); assert v = x"1C" report "PS2: o byte mais recente vale" severity failure;
        ps2_frame(x"2B", true);
        io_read("101", v); assert v(1) = '1' and v(0) = '0' report "PS2_ERROR" severity failure;
        io_read("100", v);
        io_read("101", v); assert v = x"00" report "ler PS2_DATA limpa o erro" severity failure;

        -- reset limpa registradores (exceto vide cores padrão)
        io_write("011", x"FF"); io_write("110", x"FF"); io_write("111", x"3F");
        reset <= '1'; tick; reset <= '0'; tick;
        assert gpio_out = x"00" and audio_out = x"00" report "reset deveria limpar GPIO/AUDIO" severity failure;
        assert video_fg = "010" and video_bg = "000" report "reset deveria restaurar as cores" severity failure;

        report "Todos os testes de io_peripherals_v2 passaram" severity note;
        finish;
    end process;
end architecture simulation;
