library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

-- Testa o computador do kit (CPU + programa de bring-up de teste) nos pinos reais: o autoteste da CPU nos LEDs, a música
-- tocada PELA CPU no buzzer (altura de cada nota medida no pino) e o piano nas teclas. Roda no relógio real de 50 MHz.
entity tb_kit is
end entity tb_kit;

architecture simulation of tb_kit is
    constant CLK_PERIOD : time := 20 ns;
    constant TOL_PCT    : natural := 1;                -- tolerância na altura das notas: 1%

    signal clk     : std_logic := '0';
    signal reset_n : std_logic := '1';
    signal key_n   : std_logic_vector(3 downto 0) := "1111";
    signal led_pin : std_logic_vector(3 downto 0);
    signal led     : std_logic_vector(3 downto 0);     -- valor lógico (1 = aceso)
    signal buzzer  : std_logic;
    signal uart_rx : std_logic := '1';
    signal uart_tx : std_logic;
    -- painel
    signal panel_data  : std_logic_vector(7 downto 0);
    signal panel_state : std_logic_vector(3 downto 0);
    signal panel_halt  : std_logic;
    signal step_btn_n  : std_logic := '1';
    signal reset_ext_n : std_logic := '1';
    signal run_sw      : std_logic := '1';

    type int_arr is array (natural range <>) of integer;
    -- meios períodos esperados, em ciclos de 50 MHz: 50e6 / (2 f)
    function meio(f : real) return integer is
    begin
        return integer(50.0e6 / (2.0 * f));
    end function;

    -- fase: 0 = autoteste, 1 = melodia, 2 = piano
    signal fase : natural := 0;
    signal pronto : boolean := false;
begin
    clk <= not clk after CLK_PERIOD / 2;
    led <= not led_pin;

    dut : entity work.after_clock_kit_top
        generic map (CLKS_PER_BIT => 16, LED_ACTIVE_LOW => true, PANEL_ACTIVE_LOW => false, DEBOUNCE_CYCLES => 20)
        port map (clk => clk, reset_n => reset_n, key_n => key_n, led => led_pin, buzzer => buzzer,
                  uart_rx => uart_rx, uart_tx => uart_tx,
                  panel_data => panel_data, panel_state => panel_state, panel_halt => panel_halt,
                  step_btn_n => step_btn_n, reset_ext_n => reset_ext_n, run_sw => run_sw);

    -- O buzzer nunca pode ser dirigido a '1' (coletor aberto: '0' ou 'Z').
    never_one : process (buzzer)
    begin
        assert buzzer /= '1' report "o buzzer foi dirigido a '1'" severity failure;
    end process;

    -- Mede os intervalos entre transições do buzzer, agrupados pelo valor dos LEDs (que identifica a nota).
    medir : process
        variable t_prev : time := 0 ns;
        variable led_prev : std_logic_vector(3 downto 0) := "0000";
        variable fase_prev : natural := 0;
        variable ciclos : integer;
        type grupo_t is record
            n : natural; soma : integer; mn : integer; mx : integer;
        end record;
        variable melodia_ok : boolean := true;
        variable esperado : int_arr(0 to 4) := (meio(329.63), meio(392.00), meio(293.66), meio(349.23), meio(261.63));
        variable gm : grupo_t;
        variable idx : natural := 0;              -- nota da melodia em medição
        variable piano_idx : natural := 0;
        variable espera_piano : int_arr(0 to 3) := (meio(261.63), meio(329.63), meio(392.00), meio(523.25));
        variable tmp_err : integer;
        variable pct : integer;
    begin
        gm := (0, 0, 1_000_000_000, 0);
        loop
            wait on buzzer, pronto;
            if pronto then
                -- fecha o grupo em andamento (a última tecla do piano)
                if fase_prev = 2 and piano_idx <= 3 and gm.n > 0 then
                    tmp_err := gm.soma / gm.n - espera_piano(piano_idx);
                    pct := (abs(tmp_err) * 1000) / espera_piano(piano_idx);
                    report "piano, tecla S" & integer'image(piano_idx + 1) & ": meio periodo medido " & integer'image(gm.soma / gm.n) &
                           " ciclos (esperado " & integer'image(espera_piano(piano_idx)) & ", erro " & integer'image(pct) & " por mil), " &
                           integer'image(gm.n) & " intervalos" severity note;
                    assert gm.n >= 3 report "piano: tecla " & integer'image(piano_idx + 1) & " com poucos intervalos" severity failure;
                    assert pct <= TOL_PCT * 10 report "piano: tecla S" & integer'image(piano_idx + 1) & " desafinada: erro de " & integer'image(pct) & " por mil" severity failure;
                    piano_idx := piano_idx + 1;
                end if;
                exit;
            end if;
            if t_prev /= 0 ns and led = led_prev and fase = fase_prev and (fase = 1 or fase = 2) then
                ciclos := (now - t_prev) / CLK_PERIOD;
                -- Só conta intervalos de meio período inteiro (entre 80% e 120% do esperado): o último de cada nota é mais curto
                -- (o som para e entra o silêncio) e, no piano, o de soltar a tecla é de duas esperas.
                if (fase = 1 and ciclos * 5 >= esperado(minimum(idx, 4)) * 4 and ciclos * 5 <= esperado(minimum(idx, 4)) * 6) or
                   (fase = 2 and ciclos * 5 >= espera_piano(minimum(piano_idx, 3)) * 4 and ciclos * 5 <= espera_piano(minimum(piano_idx, 3)) * 6) then
                gm.n := gm.n + 1; gm.soma := gm.soma + ciclos;
                if ciclos < gm.mn then gm.mn := ciclos; end if;
                if ciclos > gm.mx then gm.mx := ciclos; end if;
                end if;
            elsif t_prev /= 0 ns and (led /= led_prev or fase /= fase_prev) and gm.n > 0 then
                -- fechou um grupo (uma nota): confere a altura
                if fase_prev = 1 and idx <= 4 then
                    tmp_err := gm.soma / gm.n - esperado(idx);
                    pct := (abs(tmp_err) * 1000) / esperado(idx);
                    report "melodia, nota " & integer'image(idx + 1) & ": meio periodo medido " & integer'image(gm.soma / gm.n) &
                           " ciclos (esperado " & integer'image(esperado(idx)) & ", erro " & integer'image(pct) & " por mil), " &
                           integer'image(gm.n) & " intervalos" severity note;
                    assert gm.n >= 3 report "melodia: nota " & integer'image(idx + 1) & " com poucos intervalos" severity failure;
                    assert pct <= TOL_PCT * 10 report "melodia: nota " & integer'image(idx + 1) & " desafinada: erro de " & integer'image(pct) & " por mil" severity failure;
                    idx := idx + 1;
                elsif fase_prev = 2 and piano_idx <= 3 then
                    tmp_err := gm.soma / gm.n - espera_piano(piano_idx);
                    pct := (abs(tmp_err) * 1000) / espera_piano(piano_idx);
                    report "piano, tecla S" & integer'image(piano_idx + 1) & ": meio periodo medido " & integer'image(gm.soma / gm.n) &
                           " ciclos (esperado " & integer'image(espera_piano(piano_idx)) & ", erro " & integer'image(pct) & " por mil), " &
                           integer'image(gm.n) & " intervalos" severity note;
                    assert gm.n >= 3 report "piano: tecla " & integer'image(piano_idx + 1) & " com poucos intervalos" severity failure;
                    assert pct <= TOL_PCT * 10 report "piano: tecla S" & integer'image(piano_idx + 1) & " desafinada: erro de " & integer'image(pct) & " por mil" severity failure;
                    piano_idx := piano_idx + 1;
                end if;
                gm := (0, 0, 1_000_000_000, 0);
            end if;
            t_prev := now; led_prev := led; fase_prev := fase;
        end loop;
        assert idx = 5 report "esperava medir 5 notas da melodia, medi " & integer'image(idx) severity failure;
        assert piano_idx = 4 report "esperava medir 4 teclas do piano, medi " & integer'image(piano_idx) severity failure;
        report "kit: 5 notas da melodia e 4 teclas do piano tocadas na altura certa" severity note;
        wait;
    end process;

    main : process
        type marc_t is array (0 to 9) of std_logic_vector(3 downto 0);
        constant MARC : marc_t := (x"1", x"2", x"3", x"4", x"5", x"6", x"7", x"8", x"9", x"A");
        variable k : natural := 0;
    begin
        -- o autoteste grava 1..10 nos LEDs, na ordem; não pode falhar (a falha tocaria um zumbido e pararia num marcador)
        while k < 10 loop
            wait until led = MARC(k) for 2_000_000 * CLK_PERIOD;
            assert led = MARC(k) report "autoteste: marcador " & integer'image(k + 1) & " esperado " & to_hstring(MARC(k)) &
                                        ", LEDs = " & to_hstring(led) severity failure;
            k := k + 1;
        end loop;
        report "autoteste da CPU: marcadores 1 a 10 nos LEDs" severity note;
        -- sucesso: todos os LEDs acesos
        wait until led = "1111" for 2_000_000 * CLK_PERIOD;
        assert led = "1111" report "depois do autoteste os LEDs deveriam acender todos" severity failure;
        fase <= 1;
        -- a melodia termina com os LEDs acesos de novo
        wait until led /= "1111" for 2_000_000 * CLK_PERIOD;
        wait until led = "1111" for 30_000_000 * CLK_PERIOD;
        assert led = "1111" report "a melodia nao terminou" severity failure;
        report "melodia tocada; piano pronto" severity note;
        wait until led /= "1111" for 4_000_000 * CLK_PERIOD;
        -- piano: aperta cada tecla por ~6 meios períodos
        fase <= 2;
        wait for 600 us;
        for i in 0 to 3 loop
            key_n(i) <= '0';
            wait for 14 ms;
            assert led = (3 downto 0 => '0') or led(i) = '1' report "piano: o LED da tecla " & integer'image(i + 1) & " deveria acender" severity failure;
            key_n(i) <= '1';
            wait for 3 ms;
        end loop;
        key_n <= "1111";
        wait for 10 ms;                   -- tempo para o monitor fechar a medição da última tecla (o grupo só fecha ao mudar o LED)
        pronto <= true;

        -- ---------------------------------------------------------------- painel frontal
        -- (o que segue não mede notas: confere os LEDs de HALT e de estado, o STEP e o RESET externo)
        assert panel_halt = '0' report "painel: o LED de HALT deveria estar apagado com a CPU rodando" severity failure;
        -- S1 + S4 juntas executam HLT
        key_n <= "0110";
        wait for 2 ms;
        assert panel_halt = '1' report "painel: S1+S4 deveriam parar a CPU e acender o LED de HALT" severity failure;
        assert buzzer = 'Z' report "painel: com a CPU parada o buzzer deveria estar mudo" severity failure;
        key_n <= "1111";
        report "painel: HALT acende com S1+S4" severity note;
        -- RESET externo reinicia a CPU (o LED de HALT apaga e o autoteste recomeça)
        reset_ext_n <= '0';
        wait for 2 us;
        reset_ext_n <= '1';
        wait for 100 us;
        assert panel_halt = '0' report "painel: o RESET externo deveria reiniciar a CPU" severity failure;
        report "painel: RESET externo reinicia a CPU" severity note;
        -- passo a passo: com run_sw ao GND, a CPU congela e cada aperto do STEP avança UM ciclo (um estado da FSM)
        run_sw <= '0';
        wait for 5 us;
        reset_ext_n <= '0'; wait for 2 us; reset_ext_n <= '1';     -- reinicia para partir do primeiro estado
        wait for 5 us;
        assert panel_state = x"0" report "painel: depois do reset em passo a passo o estado deveria ser 0 (S_MAR), obtido " & to_hstring(panel_state) severity failure;
        wait for 50 us;
        assert panel_state = x"0" report "painel: em passo a passo, sem apertar o STEP, a CPU deveria ficar parada" severity failure;
        -- a busca de uma instrução passa por S_MAR(0) -> S_RD(1) -> S_LD(2) -> S_DEC(3)
        for i in 1 to 3 loop
            step_btn_n <= '0';
            wait for 1 us;                 -- mais que o debounce de 20 ciclos usado na simulação
            step_btn_n <= '1';
            wait for 1 us;
            assert panel_state = std_logic_vector(to_unsigned(i, 4))
                report "painel: no aperto " & integer'image(i) & " o estado deveria ser " & integer'image(i) & ", obtido " & to_hstring(panel_state) severity failure;
        end loop;
        report "painel: o STEP avanca o estado da FSM de um em um (S_MAR, S_RD, S_LD, S_DEC)" severity note;
        -- o 3o aperto executou o S_LD: o barramento desse ciclo foi o primeiro byte da ROM, 0x40 (LDI A). O painel o guarda.
        wait for 50 us;                    -- muito tempo depois: o valor tem que CONTINUAR no painel (antes, voltava a 0 em 20 ns)
        assert panel_data = x"40" report "painel: depois do S_LD o barramento deveria mostrar 0x40 e manter, obtido 0x" & to_hstring(panel_data) severity failure;
        report "painel: o barramento fica guardado entre os apertos do STEP (0x40 = opcode de LDI A)" severity note;
        -- o aperto seguinte (S_DEC) não tem fonte no barramento: o painel passa a mostrar 0x00
        step_btn_n <= '0'; wait for 1 us; step_btn_n <= '1'; wait for 1 us;
        assert panel_data = x"00" report "painel: depois do S_DEC o barramento deveria mostrar 0x00, obtido 0x" & to_hstring(panel_data) severity failure;
        -- no ciclo S_LD o barramento de dados mostra o primeiro byte da ROM: o opcode de LDI A (0x40)
        run_sw <= '1';
        finish;
    end process;
end architecture simulation;
