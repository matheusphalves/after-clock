library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

-- Testa o teste de placa: LED correndo (e a ordem), teclas, RESET, banner e eco da serial.
-- Os tempos são encurtados pelos generics; o circuito é o mesmo que vai para a placa.
entity tb_board_test is
end entity tb_board_test;

architecture simulation of tb_board_test is
    constant CLK_PERIOD : time := 20 ns;
    constant CPB        : positive := 8;
    constant BIT_T      : time := CPB * CLK_PERIOD;
    constant STEP       : positive := 200;      -- ciclos por passo do LED correndo
    constant BOOT       : positive := 2500;     -- ciclos até o banner (depois dos testes de LED, teclas e RESET)

    signal clk     : std_logic := '0';
    signal reset_n : std_logic := '1';
    signal key_n   : std_logic_vector(3 downto 0) := "1111";
    signal led     : std_logic_vector(3 downto 0);
    signal uart_rx : std_logic := '1';
    signal uart_tx : std_logic;

    constant BANNER : string := "After Clock - teste de placa" & character'val(13) & character'val(10);
begin
    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.board_test
        generic map (CLKS_PER_BIT => CPB, STEP_CYCLES => STEP, BOOT_CYCLES => BOOT, LED_ACTIVE_LOW => true)
        port map (clk => clk, reset_n => reset_n, key_n => key_n, led => led, uart_rx => uart_rx, uart_tx => uart_tx);

    main : process
        variable cap : std_logic_vector(7 downto 0);

        procedure recv_byte is
        begin
            wait until uart_tx = '0' for 4000 * CLK_PERIOD;
            assert uart_tx = '0' report "a UART nao enviou o byte esperado" severity failure;
            wait for BIT_T / 2;
            for i in 0 to 7 loop
                wait for BIT_T;
                cap(i) := uart_tx;
            end loop;
            wait for BIT_T;
            assert uart_tx = '1' report "stop bit invalido" severity failure;
        end procedure;

        procedure send_byte(b : std_logic_vector(7 downto 0)) is
        begin
            uart_rx <= '0'; wait for BIT_T;
            for i in 0 to 7 loop
                uart_rx <= b(i); wait for BIT_T;
            end loop;
            uart_rx <= '1'; wait for BIT_T;
        end procedure;
    begin
        -- ---------------------------------------------------- LED correndo: um LED por vez, na ordem
        -- (os pinos têm nível baixo no LED aceso)
        wait for 100 * CLK_PERIOD;
        assert led = "1110" report "passo 0: so o LED1 deveria estar aceso (pinos 1110), obtido " & to_string(led) severity failure;
        wait for STEP * CLK_PERIOD;
        assert led = "1101" report "passo 1: so o LED2 (1101), obtido " & to_string(led) severity failure;
        wait for STEP * CLK_PERIOD;
        assert led = "1011" report "passo 2: so o LED3 (1011), obtido " & to_string(led) severity failure;
        wait for STEP * CLK_PERIOD;
        assert led = "0111" report "passo 3: so o LED4 (0111), obtido " & to_string(led) severity failure;
        wait for STEP * CLK_PERIOD;
        assert led = "1110" report "passo 4: deveria voltar ao LED1 (1110), obtido " & to_string(led) severity failure;

        -- ---------------------------------------------------- tecla apertada: o LED de mesmo número acende
        key_n <= "1101";           -- S2 apertada (ativa em 0)
        wait for 10 * CLK_PERIOD;
        assert led = "1101" report "tecla S2: so o LED2 deveria acender (1101), obtido " & to_string(led) severity failure;
        key_n <= "0110";           -- S1 e S4
        wait for 10 * CLK_PERIOD;
        assert led = "0110" report "S1 e S4: LED1 e LED4 acesos (0110), obtido " & to_string(led) severity failure;
        key_n <= "1111";
        wait for 10 * CLK_PERIOD;

        -- ---------------------------------------------------- RESET apertado: os 4 LEDs acendem
        reset_n <= '0';
        wait for 10 * CLK_PERIOD;
        assert led = "0000" report "RESET apertado: todos os LEDs acesos (0000), obtido " & to_string(led) severity failure;
        reset_n <= '1';
        wait for 10 * CLK_PERIOD;
        assert led /= "0000" report "ao soltar o RESET os LEDs deveriam voltar ao LED correndo" severity failure;

        -- ---------------------------------------------------- serial: banner e eco
        for i in BANNER'range loop
            recv_byte;
            assert cap = std_logic_vector(to_unsigned(character'pos(BANNER(i)), 8))
                report "banner: caractere " & integer'image(i) & " errado: 0x" & to_hstring(cap) severity failure;
        end loop;
        wait for 20 * CLK_PERIOD;
        send_byte(x"58");          -- 'X'
        recv_byte;
        assert cap = x"58" report "eco: esperava 'X' (0x58), obtido 0x" & to_hstring(cap) severity failure;
        send_byte(x"A5");
        recv_byte;
        assert cap = x"A5" report "eco: esperava 0xA5, obtido 0x" & to_hstring(cap) severity failure;

        report "Teste de placa: todos os testes passaram (LED correndo, teclas, RESET, banner e eco)" severity note;
        finish;
    end process;
end architecture simulation;
