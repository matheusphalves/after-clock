library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use std.textio.all;

-- Bancada para rodar QUALQUER programa na CPU v2 simulada (usada por sw/tools/run_asm.sh).
-- Não verifica nada: mostra o que o programa escreve na UART (linhas "TX> ...") e, se pedido,
-- digita texto na UART de entrada (RX_FILE: cada linha do arquivo vira os caracteres + Enter, CR).
-- Termina quando a CPU executa HLT ou quando MAX_CYCLES ciclos de clock passam.
-- Rastreio (TRACE_TO > 0): imprime uma linha por ciclo de clock, de TRACE_FROM a TRACE_TO, com o
-- que existe DURANTE o ciclo (estado, PC, MAR, DBUS, IR, A, B, HL, SP, flags) e os sinais de
-- controle ligados. As ações valem na borda de subida que ENCERRA o ciclo. Os sinais internos
-- são lidos por "external names" do VHDL-2008, sem alterar a CPU.
entity tb_run_program is
    generic (
        CPB        : positive := 16;        -- ciclos de clock por bit da UART (a placa real usa 5208 ou 434)
        RX_FILE    : string   := "";        -- arquivo com o que será "digitado" (vazio = nada)
        RX_DELAY   : natural  := 4000;      -- ciclos de clock antes do primeiro caractere
        RX_GAP     : natural  := 30;        -- bits de silêncio entre caracteres (0 = sem pausa)
        RX_LINE_GAP: natural  := 0;         -- ciclos de clock de pausa depois de cada linha (tempo para o programa responder)
        RX_WAIT_PROMPT : boolean := false;  -- só envia a próxima linha depois que a CPU mostrar de novo um prompt (termina em espaço)
        TX_LOG     : string   := "";        -- se não vazio: grava "ciclo byte" (hexa) para cada byte enviado pela UART
        KEYS       : string   := "";        -- teclas digitadas DEPOIS do arquivo (sem Enter); '.' = nenhuma nesse intervalo
        KEY_DELAY  : natural  := 20000;     -- ciclos de clock entre o fim do arquivo e a primeira tecla
        KEY_GAP    : natural  := 40000;     -- ciclos de clock entre uma tecla e a seguinte
        QUIET      : natural  := 100000;    -- com RX_FILE: termina quando tudo foi digitado e a CPU ficou QUIET ciclos sem enviar nada
        MAX_CYCLES : natural  := 3000000;
        TRACE_FROM : natural  := 1;         -- primeiro ciclo a rastrear
        TRACE_TO   : natural  := 0          -- último ciclo a rastrear (0 = sem rastreio)
    );
end entity tb_run_program;

architecture simulation of tb_run_program is
    constant CLK_PERIOD : time := 20 ns;    -- 50 MHz
    constant BIT_T      : time := CPB * CLK_PERIOD;

    signal clk      : std_logic := '0';
    signal reset    : std_logic := '1';
    signal uart_rx  : std_logic := '1';
    signal uart_tx  : std_logic;
    signal gpio_out : std_logic_vector(7 downto 0);
    signal audio_out : std_logic_vector(7 downto 0);
    signal ps2_clk, ps2_data : std_logic := '1';
    signal vga_hsync, vga_vsync : std_logic;
    signal vga_rgb : std_logic_vector(2 downto 0);
    signal panel_addr : std_logic_vector(15 downto 0);
    signal panel_data : std_logic_vector(7 downto 0);
    signal panel_state : std_logic_vector(3 downto 0);
    signal panel_halt : std_logic;

    alias i_pc    is << signal .tb_run_program.dut.pc_value : std_logic_vector(15 downto 0) >>;
    alias i_mar   is << signal .tb_run_program.dut.mar_addr : std_logic_vector(15 downto 0) >>;
    alias i_hl    is << signal .tb_run_program.dut.hl : std_logic_vector(15 downto 0) >>;
    alias i_sp    is << signal .tb_run_program.dut.sp : std_logic_vector(15 downto 0) >>;
    alias i_dbus  is << signal .tb_run_program.dut.dbus : std_logic_vector(7 downto 0) >>;
    alias i_a     is << signal .tb_run_program.dut.a_value : std_logic_vector(7 downto 0) >>;
    alias i_b     is << signal .tb_run_program.dut.b_value : std_logic_vector(7 downto 0) >>;
    alias i_ir    is << signal .tb_run_program.dut.ir_opcode : std_logic_vector(7 downto 0) >>;
    alias i_flags is << signal .tb_run_program.dut.alu_flags : std_logic_vector(3 downto 0) >>;
    alias i_state is << signal .tb_run_program.dut.state_code : std_logic_vector(3 downto 0) >>;
    alias i_bsel  is << signal .tb_run_program.dut.bus_sel : std_logic_vector(3 downto 0) >>;
    alias i_asel  is << signal .tb_run_program.dut.addr_sel : std_logic_vector(1 downto 0) >>;
    alias i_bound is << signal .tb_run_program.dut.instr_boundary : std_logic >>;
    alias i_pc_inc    is << signal .tb_run_program.dut.pc_inc : std_logic >>;
    alias i_pc_load16 is << signal .tb_run_program.dut.pc_load16 : std_logic >>;
    alias i_pc_lo     is << signal .tb_run_program.dut.pc_load_lo : std_logic >>;
    alias i_pc_hi     is << signal .tb_run_program.dut.pc_load_hi : std_logic >>;
    alias i_mar_load  is << signal .tb_run_program.dut.mar_load : std_logic >>;
    alias i_ld_op     is << signal .tb_run_program.dut.load_opcode : std_logic >>;
    alias i_ld_lo     is << signal .tb_run_program.dut.load_imm_lo : std_logic >>;
    alias i_ld_hi     is << signal .tb_run_program.dut.load_imm_hi : std_logic >>;
    alias i_ld_a      is << signal .tb_run_program.dut.load_a : std_logic >>;
    alias i_ld_b      is << signal .tb_run_program.dut.load_b : std_logic >>;
    alias i_fl_wr     is << signal .tb_run_program.dut.flags_write : std_logic >>;
    alias i_hl_ld     is << signal .tb_run_program.dut.hl_load16 : std_logic >>;
    alias i_hl_inc    is << signal .tb_run_program.dut.hl_inc : std_logic >>;
    alias i_hl_dec    is << signal .tb_run_program.dut.hl_dec : std_logic >>;
    alias i_sp_ld     is << signal .tb_run_program.dut.sp_load16 : std_logic >>;
    alias i_sp_inc    is << signal .tb_run_program.dut.sp_inc : std_logic >>;
    alias i_sp_dec    is << signal .tb_run_program.dut.sp_dec : std_logic >>;
    alias i_rd        is << signal .tb_run_program.dut.mem_read : std_logic >>;
    alias i_wr        is << signal .tb_run_program.dut.mem_write : std_logic >>;

    signal cycles   : natural := 0;
    signal tx_count : natural := 0;
    signal last_tx  : std_logic_vector(7 downto 0) := (others => '0');
    signal done     : boolean := false;
    signal typed_all : boolean := false;    -- o arquivo RX_FILE inteiro já foi digitado
    signal idle_stop : boolean := false;    -- ...e a CPU ficou em silêncio: a sessão acabou
begin
    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.cpu_system_v2
        generic map (CLKS_PER_BIT => CPB, PS2_TIMEOUT => 1000, DEBOUNCE_CYCLES => 20)
        port map (clk => clk, reset => reset, uart_rx => uart_rx, uart_tx => uart_tx,
                  gpio_in => x"00", gpio_out => gpio_out, ps2_clk => ps2_clk, ps2_data => ps2_data,
                  audio_out => audio_out, vga_hsync => vga_hsync, vga_vsync => vga_vsync, vga_rgb => vga_rgb,
                  run_sw => '1', instr_sw => '0', step_btn => '0',
                  panel_addr => panel_addr, panel_data => panel_data, panel_state => panel_state,
                  panel_halt => panel_halt);

    -- conta os ciclos de clock depois do reset
    counter : process (clk)
    begin
        if rising_edge(clk) then
            if reset = '0' then cycles <= cycles + 1; end if;
        end if;
    end process;

    -- Decodifica o que a CPU envia pela UART e escreve como o terminal do notebook mostraria.
    tx_decoder : process
        variable cap  : std_logic_vector(7 downto 0);
        variable ln   : line;
        variable bol  : boolean := true;    -- início de linha
        variable code : natural;
        file lf : text;
        variable ll : line;
    begin
        if TX_LOG'length > 0 then file_open(lf, TX_LOG, write_mode); end if;
        loop
            wait until uart_tx = '0' or done;
            exit when done;
            wait for BIT_T / 2;
            assert uart_tx = '0' report "start bit invalido na UART" severity failure;
            for i in 0 to 7 loop
                wait for BIT_T;
                cap(i) := uart_tx;
            end loop;
            wait for BIT_T;
            assert uart_tx = '1' report "stop bit invalido na UART" severity failure;
            tx_count <= tx_count + 1;
            last_tx  <= cap;
            code := to_integer(unsigned(cap));
            if TX_LOG'length > 0 then
                write(ll, integer'image(cycles) & " " & to_hstring(cap));
                writeline(lf, ll);
            end if;
            if code = 10 then                       -- LF: termina a linha
                if bol then write(ln, string'("TX> ")); end if;
                writeline(output, ln);
                bol := true;
            elsif code = 13 then                    -- CR: ignorado (só volta o cursor)
                null;
            else
                if bol then write(ln, string'("TX> ")); bol := false; end if;
                if code >= 32 and code <= 126 then
                    write(ln, character'val(code));
                else
                    write(ln, "<0x" & to_hstring(cap) & ">");
                end if;
            end if;
        end loop;
        if not bol then writeline(output, ln); end if;
        if TX_LOG'length > 0 then file_close(lf); end if;
        wait;
    end process;

    -- "Digita" o conteúdo de RX_FILE (cada linha + CR) e depois as teclas de KEYS (sem CR).
    rx_typist : process
        file f : text;
        variable st : file_open_status;
        variable l  : line;

        procedure send_raw(b : natural) is
            variable v : std_logic_vector(7 downto 0) := std_logic_vector(to_unsigned(b, 8));
        begin
            uart_rx <= '0'; wait for BIT_T;
            for i in 0 to 7 loop
                uart_rx <= v(i); wait for BIT_T;
            end loop;
            uart_rx <= '1'; wait for BIT_T;
        end procedure;

        procedure send_byte(b : natural) is
        begin
            send_raw(b);
            wait for RX_GAP * BIT_T;
        end procedure;

        variable n0 : natural;
    begin
        if RX_FILE'length > 0 then
            file_open(st, f, RX_FILE, read_mode);
            assert st = open_ok report "nao consegui abrir RX_FILE: " & RX_FILE severity failure;
            wait for RX_DELAY * CLK_PERIOD;
            while not endfile(f) loop
                readline(f, l);
                for i in l'range loop
                    send_byte(character'pos(l(i)));
                end loop;
                send_byte(13);
                n0 := tx_count;
                if RX_WAIT_PROMPT and not endfile(f) then
                    loop                              -- espera o eco (CR LF) e o prompt novo ("> " ou ": ")
                        wait for 40 * CLK_PERIOD;
                        exit when tx_count >= n0 + 3 and last_tx = x"20";
                    end loop;
                    wait for 100 * CLK_PERIOD;
                end if;
                wait for RX_LINE_GAP * CLK_PERIOD;
            end loop;
        end if;
        if KEYS'length > 0 then
            wait for KEY_DELAY * CLK_PERIOD;
            for i in KEYS'range loop
                if KEYS(i) /= '.' then send_raw(character'pos(KEYS(i))); end if;
                wait for KEY_GAP * CLK_PERIOD;
            end loop;
        end if;
        if RX_FILE'length > 0 or KEYS'length > 0 then typed_all <= true; end if;
        wait;
    end process;

    -- Fim de sessão: depois de digitar tudo, espera a CPU ficar QUIET ciclos sem enviar nenhum byte.
    idle_watch : process
        variable seen : natural;
    begin
        wait until typed_all;
        loop
            seen := tx_count;
            wait for QUIET * CLK_PERIOD;
            exit when tx_count = seen;
        end loop;
        idle_stop <= true;
        wait;
    end process;

    -- Rastreio: lê os valores um instante ANTES de cada borda de subida (o que existe durante o ciclo).
    tracer : process
        type names_t is array (natural range <>) of string(1 to 6);
        constant STATE_N : names_t(0 to 11) := ("S_MAR ", "S_RD  ", "S_LD  ", "S_DEC ", "S_EXEC", "S_X1  ",
                                                "S_X2  ", "S_X3  ", "S_X4  ", "S_X5  ", "S_X6  ", "S_HALT");
        constant BUS_N : names_t(0 to 9) := ("nada  ", "PC_LO ", "PC_HI ", "A     ", "ULA   ", "ROM   ",
                                             "RAM   ", "VRAM  ", "E/S   ", "IMM_LO");
        variable ln : line;
        variable cyc, st, bs : natural;
        variable fl : string(1 to 4);

        procedure flag(c : character; v : std_logic; pos : positive) is
        begin
            if v = '1' then fl(pos) := c; else fl(pos) := '.'; end if;
        end procedure;

        procedure tok(name : string; v : std_logic) is
        begin
            if v = '1' then write(ln, name & " "); end if;
        end procedure;
    begin
        if TRACE_TO = 0 then wait; end if;
        write(ln, string'("ciclo   estado  PC   MAR  DBUS=fonte        IR A  B  HL   SP   ZCNV sinais ligados (valem na borda que encerra o ciclo)   [> = inicio de instrucao]"));
        writeline(output, ln);
        loop
            wait until rising_edge(clk);
            exit when done;
            next when reset = '1';
            cyc := cycles + 1;                       -- o contador ainda não contou este ciclo
            next when cyc < TRACE_FROM;
            exit when cyc > TRACE_TO;
            st := to_integer(unsigned(i_state));
            bs := to_integer(unsigned(i_bsel));
            flag('Z', i_flags(3), 1); flag('C', i_flags(2), 2); flag('N', i_flags(1), 3); flag('V', i_flags(0), 4);
            write(ln, integer'image(cyc));
            while ln'length < 5 loop write(ln, string'(" ")); end loop;
            if i_bound = '1' then write(ln, string'(" > ")); else write(ln, string'("   ")); end if;
            write(ln, STATE_N(st) & " " & to_hstring(i_pc) & " " & to_hstring(i_mar) & " " & to_hstring(i_dbus));
            if bs <= 9 then write(ln, "=" & BUS_N(bs)); else write(ln, string'("=?     ")); end if;
            write(ln, "  " & to_hstring(i_ir) & " " & to_hstring(i_a) & " " & to_hstring(i_b) & " " &
                      to_hstring(i_hl) & " " & to_hstring(i_sp) & " " & fl & " ");
            tok("pc_inc", i_pc_inc); tok("pc_load16", i_pc_load16); tok("pc_load_lo", i_pc_lo); tok("pc_load_hi", i_pc_hi);
            if i_mar_load = '1' then
                case i_asel is
                    when "00"   => write(ln, string'("mar_load(PC) "));
                    when "01"   => write(ln, string'("mar_load(HL) "));
                    when "10"   => write(ln, string'("mar_load(SP) "));
                    when others => write(ln, string'("mar_load(IMM16) "));
                end case;
            end if;
            tok("load_opcode", i_ld_op); tok("load_imm_lo", i_ld_lo); tok("load_imm_hi", i_ld_hi);
            tok("load_a", i_ld_a); tok("load_b", i_ld_b); tok("flags_write", i_fl_wr);
            tok("hl_load16", i_hl_ld); tok("hl_inc", i_hl_inc); tok("hl_dec", i_hl_dec);
            tok("sp_load16", i_sp_ld); tok("sp_inc", i_sp_inc); tok("sp_dec", i_sp_dec);
            tok("mem_read", i_rd); tok("mem_write", i_wr);
            writeline(output, ln);
            exit when panel_halt = '1';             -- depois do HLT nada mais acontece
        end loop;
        wait;
    end process;

    main : process
        variable l : line;
        variable c : natural;
    begin
        reset <= '1';
        wait for 5 * CLK_PERIOD;
        reset <= '0';
        wait until panel_halt = '1' or idle_stop for MAX_CYCLES * CLK_PERIOD;
        c := cycles;
        if idle_stop then
            done <= true;
            wait for 1 ns;
            write(l, string'("[sessao terminou: tudo digitado e a CPU em silencio apos ") & integer'image(c) &
                     " ciclos de clock = " & integer'image(c / 50000) & " ms a 50 MHz]");
        elsif panel_halt = '1' then
            wait for 40 * BIT_T;                    -- deixa a UART terminar o último caractere
            done <= true;
            wait for 1 ns;
            write(l, string'("[CPU parou (HLT) apos ") & integer'image(c) & " ciclos de clock = " &
                     integer'image(c / 50) & " us a 50 MHz]");
        else
            done <= true;
            wait for 1 ns;
            write(l, string'("[limite de ") & integer'image(MAX_CYCLES) &
                     " ciclos atingido: a CPU nao parou (esperando entrada ou presa num laco?)]");
        end if;
        writeline(output, l);
        write(l, string'("[bytes enviados pela UART: ") & integer'image(tx_count) &
                 "   GPIO_OUT = 0x" & to_hstring(gpio_out) & "   AUDIO = 0x" & to_hstring(audio_out) & "]");
        writeline(output, l);
        finish;
    end process;
end architecture simulation;
