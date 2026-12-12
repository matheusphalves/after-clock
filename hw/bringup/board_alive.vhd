library ieee;
use ieee.std_logic_1164.all;

-- Teste MÍNIMO de "estou vivo": LED correndo e uma musiquinha no buzzer. Não lê RESET, teclas nem serial, para
-- que o resultado não dependa de nenhum pino de entrada. Usa o clock (pino 23), os 4 LEDs (pinos 87 a 84)
-- e o buzzer (pino 110).
--
-- LEDs (acendem com nível baixo, segundo o esquemático):
--   * UM LED aceso que anda LED1 -> LED2 -> LED3 -> LED4 (0,5 s por passo): o programa carregou, o clock de
--     50 MHz funciona e a polaridade está certa. A ordem observada é a ordem real dos LEDs.
--   * UM LED APAGADO que anda entre três acesos: os LEDs acendem com nível ALTO nesta revisão da placa.
--   * Os 4 LEDs acesos e parados: o programa NÃO carregou (ou o clock não chega).
--
-- Buzzer: o refrão de "Jingle Bells" (domínio público) em loop, com uma pausa de 1,2 s entre as repetições.
--   Pelo esquemático o buzzer é ligado por um transistor PNP com pull-up: o pino vai a '0' para soar e fica SOLTO
--   ('Z') no resto do tempo. Nunca é dirigido a '1': se o pull-up for de 5 V, 3,3 V na base manteria o transistor
--   ligado. As notas são ondas quadradas, o que exige um buzzer PASSIVO. Um buzzer ATIVO (com oscilador interno)
--   só deixaria ouvir o ritmo, sem as alturas das notas.
entity board_alive is
    generic (
        STEP_CYCLES    : positive := 25_000_000;   -- LEDs: 0,5 s a 50 MHz por passo
        UNIT_CYCLES    : positive := 7_500_000;    -- melodia: uma colcheia = 150 ms (semínima = 300 ms)
        TONE_DIV       : positive := 1;            -- só para simulação: divide os períodos das notas
        LED_ACTIVE_LOW : boolean  := true
    );
    port (
        clk    : in  std_logic;
        led    : out std_logic_vector(3 downto 0);
        buzzer : out std_logic                     -- '0' = soa, 'Z' = silêncio (coletor aberto)
    );
end entity board_alive;

architecture rtl of board_alive is
    -- Meio período de cada nota, em ciclos de 50 MHz: 50e6 / (2 * frequência).
    constant C4 : natural := 95555 / TONE_DIV;   -- 261,63 Hz
    constant D4 : natural := 85132 / TONE_DIV;   -- 293,66 Hz
    constant E4 : natural := 75843 / TONE_DIV;   -- 329,63 Hz
    constant F4 : natural := 71586 / TONE_DIV;   -- 349,23 Hz
    constant G4 : natural := 63776 / TONE_DIV;   -- 392,00 Hz
    constant PAUSA : natural := 0;               -- silêncio

    type int_arr is array (natural range <>) of natural;
    constant N_NOTAS : positive := 27;
    -- Refrão: 8 compassos de 8 colcheias (semínima = 2, mínima = 4, semínima pontuada = 3, colcheia = 1).
    --   compasso 1-2: E E E(h)  E E E(h)    3: E G C. D    4: E(w)
    --   compasso 5: F F F. F    6: F E E E E    7: E D D E    8: D(h) G(h)   + pausa
    constant HALF_T : int_arr(0 to N_NOTAS - 1) :=
        (E4, E4, E4,  E4, E4, E4,  E4, G4, C4, D4,  E4,
         F4, F4, F4, F4,  F4, E4, E4, E4, E4,  E4, D4, D4, E4,  D4, G4,  PAUSA);
    constant DUR_T : int_arr(0 to N_NOTAS - 1) :=
        (2, 2, 4,  2, 2, 4,  2, 2, 3, 1,  8,
         2, 2, 3, 1,  2, 2, 2, 1, 1,  2, 2, 2, 2,  4, 4,  8);

    -- LEDs
    signal cnt   : natural range 0 to STEP_CYCLES - 1 := 0;
    signal pos   : natural range 0 to 3 := 0;
    signal on_v  : std_logic_vector(3 downto 0);

    -- melodia
    signal ucnt  : natural range 0 to UNIT_CYCLES - 1 := 0;
    signal idx   : natural range 0 to N_NOTAS - 1 := 0;
    signal rem_u : natural range 0 to 8 := DUR_T(0);
    signal tcnt  : natural range 0 to 131071 := 0;
    signal tone  : std_logic := '0';
    signal sound : boolean;
begin
    -- LED correndo
    process (clk)
    begin
        if rising_edge(clk) then
            if cnt = STEP_CYCLES - 1 then
                cnt <= 0;
                if pos = 3 then pos <= 0; else pos <= pos + 1; end if;
            else
                cnt <= cnt + 1;
            end if;
        end if;
    end process;

    process (all)
    begin
        on_v <= (others => '0');
        on_v(pos) <= '1';
    end process;
    led <= not on_v when LED_ACTIVE_LOW else on_v;

    -- melodia: percorre a tabela de notas e gera o tom
    process (clk)
    begin
        if rising_edge(clk) then
            -- gerador do tom (inverte a cada meio período da nota atual)
            if HALF_T(idx) /= 0 then
                if tcnt >= HALF_T(idx) - 1 then
                    tcnt <= 0;
                    tone <= not tone;
                else
                    tcnt <= tcnt + 1;
                end if;
            end if;
            -- relógio da melodia: a cada colcheia, desconta uma da nota; no fim, passa para a próxima
            if ucnt = UNIT_CYCLES - 1 then
                ucnt <= 0;
                if rem_u = 1 then
                    tcnt <= 0;
                    if idx = N_NOTAS - 1 then
                        idx   <= 0;
                        rem_u <= DUR_T(0);
                    else
                        idx   <= idx + 1;
                        rem_u <= DUR_T(idx + 1);
                    end if;
                else
                    rem_u <= rem_u - 1;
                end if;
            else
                ucnt <= ucnt + 1;
            end if;
        end if;
    end process;

    -- articulação: o último oitavo da última colcheia de cada nota fica em silêncio, separando as notas
    sound <= HALF_T(idx) /= 0 and not (rem_u = 1 and ucnt >= UNIT_CYCLES - UNIT_CYCLES / 8);
    buzzer <= '0' when (sound and tone = '1') else 'Z';
end architecture rtl;
