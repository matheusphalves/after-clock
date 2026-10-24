library ieee;
use ieee.std_logic_1164.all;

-- Controle de execução do painel frontal: RUN contínuo, passo a passo por ciclo ou por instrução.
-- A saída ce vai à unidade de controle (ce='0' congela a CPU sem gatear o clock, mantendo
-- um único domínio de clock).
--   run_sw = '1'                      -> ce = '1' sempre (execução livre)
--   run_sw = '0', instr_mode = '0'    -> cada aperto de step_btn libera exatamente 1 ciclo
--   run_sw = '0', instr_mode = '1'    -> cada aperto libera uma instrução inteira, parando no
--                                        início da seguinte (instr_boundary)
entity step_control is
    generic (
        -- Tempo de debounce do botão em ciclos de clock (50 MHz: 500000 = 10 ms).
        DEBOUNCE_CYCLES : positive := 500000
    );
    port (
        clk, reset     : in  std_logic;
        run_sw         : in  std_logic; -- chave RUN (assíncrona)
        instr_mode     : in  std_logic; -- chave de modo: passo por instrução (assíncrona)
        step_btn       : in  std_logic; -- botão STEP, ativo em '1' (assíncrono)
        instr_boundary : in  std_logic; -- da unidade de controle
        ce             : out std_logic
    );
end entity step_control;

architecture rtl of step_control is
    signal run_s1, run_s2, mode_s1, mode_s2, btn_s1, btn_s2 : std_logic := '0';
    signal btn_stable : std_logic := '0';
    signal db_cnt     : natural range 0 to DEBOUNCE_CYCLES := 0;
    signal press      : std_logic := '0';
    signal pulse_reg  : std_logic := '0';
    signal active, left : std_logic := '0';
begin
    process (clk)
    begin
        if rising_edge(clk) then
            run_s1 <= run_sw;     run_s2 <= run_s1;
            mode_s1 <= instr_mode; mode_s2 <= mode_s1;
            btn_s1 <= step_btn;   btn_s2 <= btn_s1;

            -- debounce: o botão só muda de valor depois de ficar estável por DEBOUNCE_CYCLES
            press <= '0';
            if btn_s2 = btn_stable then
                db_cnt <= 0;
            elsif db_cnt = DEBOUNCE_CYCLES then
                btn_stable <= btn_s2;
                db_cnt <= 0;
                press <= btn_s2;          -- pulso de 1 ciclo na borda de subida estável
            else
                db_cnt <= db_cnt + 1;
            end if;

            if reset = '1' then
                pulse_reg <= '0'; active <= '0'; left <= '0';
            else
                pulse_reg <= '0';
                if press = '1' and run_s2 = '0' then
                    if mode_s2 = '1' then
                        active <= '1'; left <= '0';
                    else
                        pulse_reg <= '1';
                    end if;
                end if;
                if active = '1' then
                    if instr_boundary = '0' then
                        left <= '1';
                    elsif left = '1' then
                        active <= '0';
                    end if;
                end if;
            end if;
        end if;
    end process;

    ce <= '1' when run_s2 = '1'
              or pulse_reg = '1'
              or (active = '1' and not (instr_boundary = '1' and left = '1'))
          else '0';
end architecture rtl;
