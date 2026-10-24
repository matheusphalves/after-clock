library ieee;
use ieee.std_logic_1164.all;

-- Computador completo: CPU + ROM + RAM + E/S, ligados conforme o diagrama
-- (notes/C1AOP - Desenho arquitetural - revisado.drawio).
-- Reset síncrono ativo em '1'.
entity cpu_system is
    generic (
        CLKS_PER_BIT : positive := 5208 -- UART: 50 MHz / 9600 baud
    );
    port (
        clk      : in  std_logic;
        reset    : in  std_logic;
        uart_rx  : in  std_logic;
        uart_tx  : out std_logic;
        gpio_in  : in  std_logic_vector(7 downto 0);
        gpio_out : out std_logic_vector(7 downto 0)
    );
end entity cpu_system;

architecture rtl of cpu_system is
    -- Barramento de dados e fontes do BUS_MUX.
    signal dbus        : std_logic_vector(7 downto 0);
    signal pc_bus_out  : std_logic_vector(7 downto 0);
    signal a_bus_out   : std_logic_vector(7 downto 0);
    signal alu_bus_out : std_logic_vector(7 downto 0);
    signal rom_data    : std_logic_vector(7 downto 0);
    signal ram_data    : std_logic_vector(7 downto 0);
    signal io_rdata    : std_logic_vector(7 downto 0);
    signal ir_operand  : std_logic_vector(7 downto 0);

    -- Valores internos.
    signal ir_opcode   : std_logic_vector(7 downto 0);
    signal mar_addr    : std_logic_vector(7 downto 0);
    signal a_value     : std_logic_vector(7 downto 0);
    signal b_value     : std_logic_vector(7 downto 0);
    signal alu_flags   : std_logic_vector(3 downto 0); -- {Z, C, N, V}

    -- Sinais da unidade de controle.
    signal pc_enable, pc_increment, pc_load, pc_out_enable : std_logic;
    signal mar_load, load_opcode, load_operand             : std_logic;
    signal load_a, a_out_enable, load_b                    : std_logic;
    signal alu_op                                          : std_logic_vector(2 downto 0);
    signal flags_write, alu_out_enable                     : std_logic;
    signal mem_read, mem_write                             : std_logic;
    signal bus_sel                                         : std_logic_vector(2 downto 0);

    -- Seleção de endereço.
    signal rom_ce, ram_ce, io_sel : std_logic;
begin
    u_pc : entity work.program_counter
        port map (
            clk           => clk,
            reset         => reset,
            enable        => pc_enable,
            increment     => pc_increment,
            pc_load       => pc_load,
            load_value    => dbus,
            pc_out_enable => pc_out_enable,
            pc_value      => open,
            bus_out       => pc_bus_out
        );

    u_mar : entity work.memory_address_register
        port map (
            clk      => clk,
            reset    => reset,
            mar_load => mar_load,
            bus_in   => dbus,
            mar_addr => mar_addr
        );

    u_ir : entity work.instruction_register
        port map (
            clk              => clk,
            reset            => reset,
            load_opcode      => load_opcode,
            load_operand     => load_operand,
            instruction_data => dbus,
            opcode           => ir_opcode,
            operand          => ir_operand
        );

    u_a : entity work.register_a
        port map (
            clk          => clk,
            reset        => reset,
            load_a       => load_a,
            a_in         => dbus,
            a_out_enable => a_out_enable,
            a_value      => a_value,
            bus_out      => a_bus_out
        );

    u_b : entity work.register_b
        port map (
            clk     => clk,
            reset   => reset,
            load_b  => load_b,
            b_in    => dbus,
            b_value => b_value
        );

    u_alu : entity work.alu
        port map (
            a_value        => a_value,
            b_value        => b_value,
            alu_op         => alu_op,
            clk            => clk,
            clear          => reset,
            flags_write    => flags_write,
            alu_out_enable => alu_out_enable,
            result         => open,
            bus_out        => alu_bus_out,
            flag_zero      => alu_flags(3),
            flag_carry     => alu_flags(2),
            flag_negative  => alu_flags(1),
            flag_overflow  => alu_flags(0)
        );

    u_decoder : entity work.address_decoder
        port map (
            mar_addr  => mar_addr,
            mem_read  => mem_read,
            mem_write => mem_write,
            rom_ce    => rom_ce,
            ram_ce    => ram_ce,
            io_sel    => io_sel
        );

    u_rom : entity work.rom_128x8
        port map (
            clk      => clk,
            rom_ce   => rom_ce,
            mar_addr => mar_addr,
            rom_data => rom_data
        );

    u_ram : entity work.ram_256x8
        port map (
            clk           => clk,
            enable        => ram_ce,
            write_enabled => mem_write,
            mar_addr_in   => mar_addr,
            data_in       => dbus,
            data_out      => ram_data
        );

    u_io : entity work.io_peripherals
        generic map (CLKS_PER_BIT => CLKS_PER_BIT)
        port map (
            clk       => clk,
            reset     => reset,
            io_sel    => io_sel,
            mem_read  => mem_read,
            mem_write => mem_write,
            io_addr   => mar_addr(1 downto 0),
            io_wdata  => dbus,
            io_rdata  => io_rdata,
            uart_rx   => uart_rx,
            uart_tx   => uart_tx,
            gpio_in   => gpio_in,
            gpio_out  => gpio_out
        );

    u_bus_mux : entity work.bus_mux
        port map (
            bus_sel     => bus_sel,
            pc_bus_out  => pc_bus_out,
            a_bus_out   => a_bus_out,
            alu_bus_out => alu_bus_out,
            rom_data    => rom_data,
            ram_data    => ram_data,
            io_rdata    => io_rdata,
            ir_operand  => ir_operand,
            dbus        => dbus
        );

    u_cu : entity work.control_unit
        port map (
            clk            => clk,
            reset          => reset,
            ir_opcode      => ir_opcode,
            alu_flags      => alu_flags,
            rom_ce         => rom_ce,
            ram_ce         => ram_ce,
            io_sel         => io_sel,
            pc_enable      => pc_enable,
            pc_increment   => pc_increment,
            pc_load        => pc_load,
            pc_out_enable  => pc_out_enable,
            mar_load       => mar_load,
            load_opcode    => load_opcode,
            load_operand   => load_operand,
            load_a         => load_a,
            a_out_enable   => a_out_enable,
            load_b         => load_b,
            alu_op         => alu_op,
            flags_write    => flags_write,
            alu_out_enable => alu_out_enable,
            mem_read       => mem_read,
            mem_write      => mem_write,
            bus_sel        => bus_sel
        );
end architecture rtl;
