library ieee;
use ieee.std_logic_1164.all;
use work.bus_sel_v2_pkg.all;

-- Computador completo v2: CPU de 8 bits com endereços de 16 bits, ROM 4 KB, RAM 8 KB,
-- VRAM com vídeo VGA de texto 40x30, E/S (UART, GPIO, PS/2, áudio) e painel frontal.
-- Reset síncrono ativo em '1'. Um único domínio de clock (50 MHz).
entity cpu_system_v2 is
    generic (
        CLKS_PER_BIT    : positive := 5208;    -- UART: 50 MHz / 9600 baud
        PS2_TIMEOUT     : positive := 100000;
        DEBOUNCE_CYCLES : positive := 500000   -- debounce do botão STEP (10 ms)
    );
    port (
        clk, reset : in  std_logic;
        -- serial
        uart_rx    : in  std_logic;
        uart_tx    : out std_logic;
        -- GPIO
        gpio_in    : in  std_logic_vector(7 downto 0);
        gpio_out   : out std_logic_vector(7 downto 0);
        -- teclado PS/2
        ps2_clk    : in  std_logic;
        ps2_data   : in  std_logic;
        -- áudio (DAC R-2R de 8 bits)
        audio_out  : out std_logic_vector(7 downto 0);
        -- VGA
        vga_hsync  : out std_logic;
        vga_vsync  : out std_logic;
        vga_rgb    : out std_logic_vector(2 downto 0);
        -- painel frontal: chaves e LEDs
        run_sw     : in  std_logic;  -- 1 = executa livre; 0 = passo a passo
        instr_sw   : in  std_logic;  -- passo a passo por instrução (0 = por ciclo)
        step_btn   : in  std_logic;  -- botão STEP (ativo em '1')
        panel_addr : out std_logic_vector(15 downto 0); -- LEDs: barramento de endereços (MAR)
        panel_data : out std_logic_vector(7 downto 0);  -- LEDs: barramento de dados (DBUS)
        panel_state: out std_logic_vector(3 downto 0);  -- LEDs: estado da unidade de controle
        panel_halt : out std_logic                      -- LED: CPU parada (HLT)
    );
end entity cpu_system_v2;

architecture rtl of cpu_system_v2 is
    -- barramento de dados e suas fontes
    signal dbus, rom_data, ram_data, vram_dout, io_rdata : std_logic_vector(7 downto 0);
    signal a_value, b_value, alu_res, ir_opcode, imm_lo : std_logic_vector(7 downto 0);
    -- endereços
    signal pc_value, mar_in, mar_addr, hl, sp, imm16 : std_logic_vector(15 downto 0);
    signal alu_flags : std_logic_vector(3 downto 0);
    -- controle
    signal ce : std_logic;
    signal pc_inc, pc_load16, pc_load_lo, pc_load_hi, mar_load : std_logic;
    signal addr_sel : std_logic_vector(1 downto 0);
    signal load_opcode, load_imm_lo, load_imm_hi, load_a, load_b, flags_write : std_logic;
    signal alu_op : std_logic_vector(2 downto 0);
    signal hl_load16, hl_inc, hl_dec, sp_load16, sp_inc, sp_dec : std_logic;
    signal mem_read, mem_write : std_logic;
    signal bus_sel : std_logic_vector(3 downto 0);
    signal instr_boundary, halted : std_logic;
    signal state_code : std_logic_vector(3 downto 0);
    -- seleção de endereço
    signal rom_ce, ram_ce, vram_ce, io_sel : std_logic;
    -- vídeo
    signal vram_b_addr : std_logic_vector(10 downto 0);
    signal vram_b_data : std_logic_vector(7 downto 0);
    signal vblank : std_logic;
    signal video_fg, video_bg : std_logic_vector(2 downto 0);
begin
    ---------------------------------------------------------------- datapath
    u_pc : entity work.program_counter16
        port map (clk => clk, reset => reset, inc => pc_inc, load16 => pc_load16,
                  load16_value => imm16, load_lo => pc_load_lo, load_hi => pc_load_hi,
                  load_byte => dbus, pc_value => pc_value);

    u_amux : entity work.addr_mux
        port map (addr_sel => addr_sel, pc => pc_value, hl => hl, sp => sp, imm16 => imm16,
                  addr_out => mar_in);

    u_mar : entity work.memory_address_register16
        port map (clk => clk, reset => reset, mar_load => mar_load, mar_in => mar_in, mar_addr => mar_addr);

    u_ir : entity work.instruction_register3
        port map (clk => clk, reset => reset, load_opcode => load_opcode, load_imm_lo => load_imm_lo,
                  load_imm_hi => load_imm_hi, instruction_data => dbus,
                  opcode => ir_opcode, imm_lo => imm_lo, imm16 => imm16);

    u_a : entity work.register_a
        port map (clk => clk, reset => reset, load_a => load_a, a_in => dbus,
                  a_out_enable => '1', a_value => a_value, bus_out => open);

    u_b : entity work.register_b
        port map (clk => clk, reset => reset, load_b => load_b, b_in => dbus, b_value => b_value);

    u_hl : entity work.register_hl
        port map (clk => clk, reset => reset, load16 => hl_load16, value16 => imm16,
                  inc => hl_inc, dec => hl_dec, hl => hl);

    u_sp : entity work.stack_pointer
        port map (clk => clk, reset => reset, load16 => sp_load16, value16 => imm16,
                  inc => sp_inc, dec => sp_dec, sp => sp);

    u_alu : entity work.alu_v2
        port map (a_value => a_value, b_value => b_value, alu_op => alu_op, clk => clk, clear => reset,
                  flags_write => flags_write, result => alu_res,
                  flag_zero => alu_flags(3), flag_carry => alu_flags(2),
                  flag_negative => alu_flags(1), flag_overflow => alu_flags(0));

    u_bus_mux : entity work.bus_mux_v2
        port map (bus_sel => bus_sel, pc_lo => pc_value(7 downto 0), pc_hi => pc_value(15 downto 8),
                  a_value => a_value, alu_res => alu_res, rom_data => rom_data, ram_data => ram_data,
                  vram_data => vram_dout, io_rdata => io_rdata, imm_lo => imm_lo, dbus => dbus);

    ---------------------------------------------------------------- controle
    u_cu : entity work.control_unit_v2
        port map (clk => clk, reset => reset, ce => ce, ir_opcode => ir_opcode, alu_flags => alu_flags,
                  rom_ce => rom_ce, ram_ce => ram_ce, vram_ce => vram_ce, io_sel => io_sel,
                  pc_inc => pc_inc, pc_load16 => pc_load16, pc_load_lo => pc_load_lo, pc_load_hi => pc_load_hi,
                  mar_load => mar_load, addr_sel => addr_sel,
                  load_opcode => load_opcode, load_imm_lo => load_imm_lo, load_imm_hi => load_imm_hi,
                  load_a => load_a, load_b => load_b, alu_op => alu_op, flags_write => flags_write,
                  hl_load16 => hl_load16, hl_inc => hl_inc, hl_dec => hl_dec,
                  sp_load16 => sp_load16, sp_inc => sp_inc, sp_dec => sp_dec,
                  mem_read => mem_read, mem_write => mem_write, bus_sel => bus_sel,
                  instr_boundary => instr_boundary, halted => halted, state_code => state_code);

    u_step : entity work.step_control
        generic map (DEBOUNCE_CYCLES => DEBOUNCE_CYCLES)
        port map (clk => clk, reset => reset, run_sw => run_sw, instr_mode => instr_sw,
                  step_btn => step_btn, instr_boundary => instr_boundary, ce => ce);

    ---------------------------------------------------------------- memórias e E/S
    u_decoder : entity work.address_decoder_v2
        port map (mar_addr => mar_addr, mem_read => mem_read, mem_write => mem_write,
                  rom_ce => rom_ce, ram_ce => ram_ce, vram_ce => vram_ce, io_sel => io_sel);

    u_rom : entity work.rom_4kx8
        port map (clk => clk, rom_ce => rom_ce, mar_addr => mar_addr, rom_data => rom_data);

    u_ram : entity work.ram_8kx8
        port map (clk => clk, enable => ram_ce, write_enabled => mem_write, mar_addr_in => mar_addr,
                  data_in => dbus, data_out => ram_data);

    u_vram : entity work.vram_2kx8
        port map (clk => clk, a_ce => vram_ce, a_we => mem_write, a_addr => mar_addr(10 downto 0),
                  a_din => dbus, a_dout => vram_dout, b_addr => vram_b_addr, b_dout => vram_b_data);

    u_video : entity work.video_text
        port map (clk => clk, reset => reset, fg => video_fg, bg => video_bg,
                  vram_addr => vram_b_addr, vram_data => vram_b_data,
                  hsync => vga_hsync, vsync => vga_vsync, rgb => vga_rgb, vblank => vblank);

    u_io : entity work.io_peripherals_v2
        generic map (CLKS_PER_BIT => CLKS_PER_BIT, PS2_TIMEOUT => PS2_TIMEOUT)
        port map (clk => clk, reset => reset, io_sel => io_sel, mem_read => mem_read, mem_write => mem_write,
                  io_addr => mar_addr(2 downto 0), io_wdata => dbus, io_rdata => io_rdata,
                  uart_rx => uart_rx, uart_tx => uart_tx, gpio_in => gpio_in, gpio_out => gpio_out,
                  ps2_clk => ps2_clk, ps2_data => ps2_data, audio_out => audio_out,
                  vblank => vblank, video_fg => video_fg, video_bg => video_bg);

    ---------------------------------------------------------------- painel frontal
    panel_addr  <= mar_addr;
    panel_data  <= dbus;
    panel_state <= state_code;
    panel_halt  <= halted;
end architecture rtl;
