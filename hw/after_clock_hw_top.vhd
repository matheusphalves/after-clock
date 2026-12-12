library ieee;
use ieee.std_logic_1164.all;

-- Topo da FPGA: liga o computador (cpu_system_v2) aos recursos da placa EP4CE6E22C8N.
-- Os NOMES dos pinos físicos ainda precisam ser atribuídos no .qsf (depende do pinout da placa).
--
-- Polaridades (confirmadas no esquemático da placa, 05/11/2026):
--   reset_n e key_n são ativos em '0' (pull-up de 10k, botão para o GND).
--   Os LEDs têm o ânodo em 3,3 V: acendem com '0' (LED_ACTIVE_LOW = true).
--   As 4 chaves DIP dividem os MESMOS 4 pinos das teclas (88 a 91): ver notes/pinagem-placa.md.
entity after_clock_hw_top is
    generic (
        CLKS_PER_BIT    : positive := 5208;   -- UART: 50 MHz / 9600 baud
        PS2_TIMEOUT     : positive := 100000;
        DEBOUNCE_CYCLES : positive := 500000; -- 10 ms a 50 MHz
        LED_ACTIVE_LOW  : boolean  := true    -- esquemático: ânodo em 3,3 V, o LED acende com nível BAIXO
    );
    port (
        clk        : in  std_logic;                       -- oscilador de 50 MHz
        reset_n    : in  std_logic;                       -- tecla RESET (ativa em '0')
        -- serial (RS232 via SP3232 na placa)
        uart_rx    : in  std_logic;
        uart_tx    : out std_logic;
        -- teclas e chaves DIP -> GPIO_IN[7:0] = {dip, teclas}
        key_n      : in  std_logic_vector(3 downto 0);    -- 4 teclas (ativas em '0')
        dip        : in  std_logic_vector(3 downto 0);    -- 4 chaves DIP
        -- LEDs -> GPIO_OUT[3:0]; GPIO_OUT[7:4] vão ao cabeçalho de expansão
        led        : out std_logic_vector(3 downto 0);
        gpio_hi    : out std_logic_vector(3 downto 0);
        -- teclado PS/2
        ps2_clk    : in  std_logic;
        ps2_data   : in  std_logic;
        -- áudio (DAC R-2R na placa de expansão)
        audio      : out std_logic_vector(7 downto 0);
        -- VGA
        vga_hs     : out std_logic;
        vga_vs     : out std_logic;
        vga_r      : out std_logic;
        vga_g      : out std_logic;
        vga_b      : out std_logic;
        -- painel frontal (placa de expansão)
        run_sw     : in  std_logic;
        instr_sw   : in  std_logic;
        step_btn_n : in  std_logic;                       -- botão STEP (ativo em '0')
        led_addr   : out std_logic_vector(15 downto 0);
        led_data   : out std_logic_vector(7 downto 0);
        led_state  : out std_logic_vector(3 downto 0);
        led_halt   : out std_logic
    );
end entity after_clock_hw_top;

architecture rtl of after_clock_hw_top is
    signal rst_sync   : std_logic_vector(1 downto 0) := "11"; -- sincroniza a tecla RESET
    signal por_cnt    : natural range 0 to 15 := 0;           -- reset de energização (16 ciclos)
    signal reset      : std_logic;
    signal gpio_in    : std_logic_vector(7 downto 0);
    signal gpio_out   : std_logic_vector(7 downto 0);
    signal rgb        : std_logic_vector(2 downto 0);
begin
    -- Reset síncrono ativo em '1': tecla (invertida e sincronizada) OU reset de energização.
    process (clk)
    begin
        if rising_edge(clk) then
            rst_sync <= rst_sync(0) & reset_n;
            if por_cnt /= 15 then
                por_cnt <= por_cnt + 1;
            end if;
        end if;
    end process;
    reset <= '1' when (rst_sync(1) = '0' or por_cnt /= 15) else '0';

    gpio_in <= dip & (not key_n);

    u_sys : entity work.cpu_system_v2
        generic map (CLKS_PER_BIT => CLKS_PER_BIT, PS2_TIMEOUT => PS2_TIMEOUT, DEBOUNCE_CYCLES => DEBOUNCE_CYCLES)
        port map (
            clk => clk, reset => reset,
            uart_rx => uart_rx, uart_tx => uart_tx,
            gpio_in => gpio_in, gpio_out => gpio_out,
            ps2_clk => ps2_clk, ps2_data => ps2_data,
            audio_out => audio,
            vga_hsync => vga_hs, vga_vsync => vga_vs, vga_rgb => rgb,
            run_sw => run_sw, instr_sw => instr_sw, step_btn => not step_btn_n,
            panel_addr => led_addr, panel_data => led_data,
            panel_state => led_state, panel_halt => led_halt
        );

    vga_r <= rgb(2);
    vga_g <= rgb(1);
    vga_b <= rgb(0);

    led     <= not gpio_out(3 downto 0) when LED_ACTIVE_LOW else gpio_out(3 downto 0);
    gpio_hi <= gpio_out(7 downto 4);
end architecture rtl;
