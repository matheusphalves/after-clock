library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

-- Testa o board_alive: LED correndo na ordem certa e melodia correta no buzzer (nota, duração e articulação).
-- Os tempos são encurtados pelos generics (UNIT = 400 ciclos, períodos das notas divididos por 5000).
entity tb_board_alive is
end entity tb_board_alive;

architecture simulation of tb_board_alive is
    constant CLK_PERIOD : time := 20 ns;
    constant STEP : positive := 50;
    constant UNIT : positive := 400;
    constant DIV  : positive := 5000;

    signal clk    : std_logic := '0';
    signal led    : std_logic_vector(3 downto 0);
    signal buzzer : std_logic;
    signal melody_done : boolean := false;

    -- Melodia esperada, escrita por frequência (Hz) e duração em colcheias; 0 Hz = pausa.
    type real_arr is array (natural range <>) of real;
    type int_arr  is array (natural range <>) of natural;
    constant FREQ : real_arr(0 to 26) :=
        (329.63, 329.63, 329.63,  329.63, 329.63, 329.63,  329.63, 392.00, 261.63, 293.66,  329.63,
         349.23, 349.23, 349.23, 349.23,  349.23, 329.63, 329.63, 329.63, 329.63,
         329.63, 293.66, 293.66, 329.63,  293.66, 392.00,  0.0);
    constant DURS : int_arr(0 to 26) :=
        (2, 2, 4,  2, 2, 4,  2, 2, 3, 1,  8,
         2, 2, 3, 1,  2, 2, 2, 1, 1,  2, 2, 2, 2,  4, 4,  8);
begin
    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.board_alive
        generic map (STEP_CYCLES => STEP, UNIT_CYCLES => UNIT, TONE_DIV => DIV, LED_ACTIVE_LOW => true)
        port map (clk => clk, led => led, buzzer => buzzer);

    -- Buzzer: confere nota por nota (meio período), a duração do trecho sonoro e o silêncio no fim de cada nota.
    melody_check : process
        variable n, u, start, stop, sound_end, expected, last_change, checked : natural := 0;
        variable first, prev_valid, prev_low, low : boolean;
        variable seen_sound, seen_gap : boolean;
    begin
        for k in FREQ'range loop
            start     := u * UNIT;
            stop      := (u + DURS(k)) * UNIT;
            sound_end := stop - UNIT / 8;
            if FREQ(k) > 0.0 then
                expected := integer(50.0e6 / (2.0 * FREQ(k))) / DIV;
            else
                expected := 0;
            end if;
            first := true; prev_valid := false; checked := 0; seen_sound := false; seen_gap := false;
            while n < stop loop
                wait until rising_edge(clk);
                wait for 1 ns;
                n := n + 1;
                assert buzzer /= '1' report "o buzzer nunca pode ser dirigido a '1' (ciclo " & integer'image(n) & ")" severity failure;
                if n >= start + 2 and n < sound_end - 1 then
                    if FREQ(k) = 0.0 then
                        assert buzzer = 'Z' report "pausa (nota " & integer'image(k) & "): o buzzer deveria estar solto" severity failure;
                    else
                        low := (buzzer = '0');
                        if low then seen_sound := true; end if;
                        if prev_valid and low /= prev_low then
                            if not first then
                                assert n - last_change = expected
                                    report "nota " & integer'image(k) & ": meio periodo " & integer'image(n - last_change) &
                                           " ciclos, esperado " & integer'image(expected) severity failure;
                                checked := checked + 1;
                            end if;
                            first := false;
                            last_change := n;
                        end if;
                        prev_low := low; prev_valid := true;
                    end if;
                elsif n >= sound_end + 1 and n < stop - 1 then
                    assert buzzer = 'Z' report "nota " & integer'image(k) & ": faltou o silencio de articulacao no fim" severity failure;
                    seen_gap := true;
                end if;
            end loop;
            if FREQ(k) > 0.0 then
                assert seen_sound and checked >= 4
                    report "nota " & integer'image(k) & ": som insuficiente (" & integer'image(checked) & " meios periodos conferidos)" severity failure;
            end if;
            u := u + DURS(k);
        end loop;
        melody_done <= true;
        report "buzzer: as 27 notas da melodia estao corretas (frequencia, duracao e articulacao)" severity note;
        wait;
    end process;

    -- LEDs: um por vez, na ordem LED1 -> LED4 (os pinos têm nível baixo no LED aceso)
    main : process
    begin
        wait for 20 * CLK_PERIOD;
        assert led = "1110" report "passo 0: so o LED1 aceso (1110), obtido " & to_string(led) severity failure;
        wait for STEP * CLK_PERIOD;
        assert led = "1101" report "passo 1: LED2 (1101), obtido " & to_string(led) severity failure;
        wait for STEP * CLK_PERIOD;
        assert led = "1011" report "passo 2: LED3 (1011), obtido " & to_string(led) severity failure;
        wait for STEP * CLK_PERIOD;
        assert led = "0111" report "passo 3: LED4 (0111), obtido " & to_string(led) severity failure;
        wait for STEP * CLK_PERIOD;
        assert led = "1110" report "passo 4: volta ao LED1 (1110), obtido " & to_string(led) severity failure;
        report "board_alive: LED correndo na ordem certa" severity note;
        wait until melody_done;
        wait for 5 * CLK_PERIOD;
        finish;
    end process;
end architecture simulation;
