library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.isa_v2_pkg.all;
use work.bus_sel_v2_pkg.all;

-- Testa os módulos do datapath da CPU v2: PC16, MAR16, IR3, HL, SP, addr_mux, alu_v2 e bus_mux_v2.
entity tb_datapath_v2 is
end entity tb_datapath_v2;

architecture simulation of tb_datapath_v2 is
    constant CLK_PERIOD : time := 10 ns;
    signal clk   : std_logic := '0';
    signal reset : std_logic := '1';

    -- PC16
    signal pc_inc, pc_load16, pc_load_lo, pc_load_hi : std_logic := '0';
    signal pc_load16_value : std_logic_vector(15 downto 0) := (others => '0');
    signal pc_load_byte : std_logic_vector(7 downto 0) := (others => '0');
    signal pc_value : std_logic_vector(15 downto 0);
    -- MAR16
    signal mar_load : std_logic := '0';
    signal mar_in, mar_addr : std_logic_vector(15 downto 0) := (others => '0');
    -- IR3
    signal ld_op, ld_lo, ld_hi : std_logic := '0';
    signal ir_data : std_logic_vector(7 downto 0) := (others => '0');
    signal ir_opcode, ir_imm_lo : std_logic_vector(7 downto 0);
    signal ir_imm16 : std_logic_vector(15 downto 0);
    -- HL e SP
    signal hl_load, hl_inc, hl_dec : std_logic := '0';
    signal hl_val, hl : std_logic_vector(15 downto 0) := (others => '0');
    signal sp_load, sp_inc, sp_dec : std_logic := '0';
    signal sp_val, sp : std_logic_vector(15 downto 0) := (others => '0');
    -- addr_mux
    signal addr_sel : std_logic_vector(1 downto 0) := ADDR_PC;
    signal addr_out : std_logic_vector(15 downto 0);
    -- ALU
    signal alu_op : std_logic_vector(2 downto 0) := ALU_ADD;
    signal a_value, b_value, alu_res : std_logic_vector(7 downto 0) := (others => '0');
    signal flags_write : std_logic := '0';
    signal fz, fc, fn, fv : std_logic;
    -- bus_mux_v2
    signal bus_sel : std_logic_vector(3 downto 0) := BUS_NONE;
    signal dbus : std_logic_vector(7 downto 0);
begin
    clk <= not clk after CLK_PERIOD / 2;

    u_pc : entity work.program_counter16
        port map (clk => clk, reset => reset, inc => pc_inc, load16 => pc_load16,
                  load16_value => pc_load16_value, load_lo => pc_load_lo, load_hi => pc_load_hi,
                  load_byte => pc_load_byte, pc_value => pc_value);
    u_mar : entity work.memory_address_register16
        port map (clk => clk, reset => reset, mar_load => mar_load, mar_in => mar_in, mar_addr => mar_addr);
    u_ir : entity work.instruction_register3
        port map (clk => clk, reset => reset, load_opcode => ld_op, load_imm_lo => ld_lo,
                  load_imm_hi => ld_hi, instruction_data => ir_data,
                  opcode => ir_opcode, imm_lo => ir_imm_lo, imm16 => ir_imm16);
    u_hl : entity work.register_hl
        port map (clk => clk, reset => reset, load16 => hl_load, value16 => hl_val,
                  inc => hl_inc, dec => hl_dec, hl => hl);
    u_sp : entity work.stack_pointer
        port map (clk => clk, reset => reset, load16 => sp_load, value16 => sp_val,
                  inc => sp_inc, dec => sp_dec, sp => sp);
    u_amux : entity work.addr_mux
        port map (addr_sel => addr_sel, pc => x"1111", hl => x"2222", sp => x"3333",
                  imm16 => x"4444", addr_out => addr_out);
    u_alu : entity work.alu_v2
        port map (a_value => a_value, b_value => b_value, alu_op => alu_op, clk => clk,
                  clear => reset, flags_write => flags_write, result => alu_res,
                  flag_zero => fz, flag_carry => fc, flag_negative => fn, flag_overflow => fv);
    u_bmux : entity work.bus_mux_v2
        port map (bus_sel => bus_sel, pc_lo => x"11", pc_hi => x"22", a_value => x"33",
                  alu_res => x"44", rom_data => x"55", ram_data => x"66", vram_data => x"77",
                  io_rdata => x"88", imm_lo => x"99", dbus => dbus);

    stimulus : process
        procedure tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;

        procedure alu_check(op : std_logic_vector(2 downto 0);
                            a, b, exp_res : std_logic_vector(7 downto 0);
                            ez, ec, en, ev : std_logic; name : string) is
        begin
            alu_op <= op; a_value <= a; b_value <= b; flags_write <= '1';
            tick;
            flags_write <= '0';
            assert alu_res = exp_res report name & ": resultado 0x" & to_hstring(alu_res) severity failure;
            assert fz = ez report name & ": Z errada" severity failure;
            assert fc = ec report name & ": C errada" severity failure;
            assert fn = en report name & ": N errada" severity failure;
            assert fv = ev report name & ": V errada" severity failure;
        end procedure;
    begin
        -- ---------------------------------------------------------- reset de todos
        reset <= '1'; tick; tick; reset <= '0';
        assert pc_value = x"0000" report "PC deveria zerar no reset" severity failure;
        assert mar_addr = x"0000" report "MAR deveria zerar" severity failure;
        assert hl = x"0000" report "HL deveria zerar" severity failure;
        assert sp = x"6000" report "SP deveria iniciar em 0x6000" severity failure;
        assert ir_opcode = x"00" and ir_imm16 = x"0000" report "IR deveria zerar" severity failure;

        -- ---------------------------------------------------------- PC16
        pc_inc <= '1'; tick; tick; tick; pc_inc <= '0';
        assert pc_value = x"0003" report "PC deveria contar 3" severity failure;
        pc_load16_value <= x"FFFF"; pc_load16 <= '1'; tick; pc_load16 <= '0';
        assert pc_value = x"FFFF" report "PC load16" severity failure;
        pc_inc <= '1'; tick; pc_inc <= '0';
        assert pc_value = x"0000" report "PC deveria dar a volta de FFFF para 0000" severity failure;
        -- load16 tem prioridade sobre inc
        pc_load16_value <= x"1234"; pc_load16 <= '1'; pc_inc <= '1'; tick; pc_load16 <= '0'; pc_inc <= '0';
        assert pc_value = x"1234" report "load16 deveria vencer inc" severity failure;
        -- carga por bytes (RET)
        pc_load_byte <= x"AB"; pc_load_lo <= '1'; tick; pc_load_lo <= '0';
        assert pc_value = x"12AB" report "PC load_lo: 0x" & to_hstring(pc_value) severity failure;
        pc_load_byte <= x"CD"; pc_load_hi <= '1'; tick; pc_load_hi <= '0';
        assert pc_value = x"CDAB" report "PC load_hi: 0x" & to_hstring(pc_value) severity failure;
        tick; tick;
        assert pc_value = x"CDAB" report "PC deveria reter o valor" severity failure;

        -- ---------------------------------------------------------- MAR16
        mar_in <= x"BEEF"; tick;
        assert mar_addr = x"0000" report "MAR não deveria mudar sem mar_load" severity failure;
        mar_load <= '1'; tick; mar_load <= '0'; mar_in <= x"0000";
        assert mar_addr = x"BEEF" report "MAR load" severity failure;
        tick;
        assert mar_addr = x"BEEF" report "MAR reter" severity failure;

        -- ---------------------------------------------------------- IR3
        ir_data <= x"98"; ld_op <= '1'; tick; ld_op <= '0';
        ir_data <= x"34"; ld_lo <= '1'; tick; ld_lo <= '0';
        assert ir_opcode = x"98" and ir_imm_lo = x"34" report "IR opcode/imm_lo" severity failure;
        assert ir_imm16 = x"0034" report "imm16 antes de imm_hi" severity failure;
        ir_data <= x"12"; ld_hi <= '1'; tick; ld_hi <= '0';
        assert ir_imm16 = x"1234" report "imm16 = hi & lo" severity failure;
        assert ir_opcode = x"98" report "opcode não deveria mudar" severity failure;
        assert operand_bytes(OP_CALL) = 2 and operand_bytes(OP_LDI_A) = 1 and operand_bytes(OP_ADD) = 0
            and operand_bytes(x"C0") = 0 report "operand_bytes" severity failure;

        -- ---------------------------------------------------------- HL
        hl_val <= x"8000"; hl_load <= '1'; tick; hl_load <= '0';
        assert hl = x"8000" report "HL load" severity failure;
        hl_inc <= '1'; tick; tick; hl_inc <= '0';
        assert hl = x"8002" report "HL inc" severity failure;
        hl_dec <= '1'; tick; hl_dec <= '0';
        assert hl = x"8001" report "HL dec" severity failure;
        hl_val <= x"00FF"; hl_load <= '1'; tick; hl_load <= '0'; hl_inc <= '1'; tick; hl_inc <= '0';
        assert hl = x"0100" report "HL deveria propagar o carry entre os bytes" severity failure;

        -- ---------------------------------------------------------- SP
        sp_dec <= '1'; tick; sp_dec <= '0';
        assert sp = x"5FFF" report "SP dec (PUSH)" severity failure;
        sp_inc <= '1'; tick; tick; sp_inc <= '0';
        assert sp = x"6001" report "SP inc (POP)" severity failure;
        sp_val <= x"5000"; sp_load <= '1'; tick; sp_load <= '0';
        assert sp = x"5000" report "SP load" severity failure;
        reset <= '1'; tick; reset <= '0';
        assert sp = x"6000" report "SP deveria voltar a 0x6000 no reset" severity failure;

        -- ---------------------------------------------------------- addr_mux
        addr_sel <= ADDR_PC;  wait for 1 ns; assert addr_out = x"1111" report "addr PC" severity failure;
        addr_sel <= ADDR_HL;  wait for 1 ns; assert addr_out = x"2222" report "addr HL" severity failure;
        addr_sel <= ADDR_SP;  wait for 1 ns; assert addr_out = x"3333" report "addr SP" severity failure;
        addr_sel <= ADDR_IMM; wait for 1 ns; assert addr_out = x"4444" report "addr IMM" severity failure;

        -- ---------------------------------------------------------- ULA
        --         op       A      B      resultado  Z    C    N    V
        alu_check(ALU_ADD, x"05", x"03", x"08", '0', '0', '0', '0', "ADD");
        alu_check(ALU_ADD, x"FF", x"02", x"01", '0', '1', '0', '0', "ADD carry");
        alu_check(ALU_ADD, x"7F", x"01", x"80", '0', '0', '1', '1', "ADD overflow");
        alu_check(ALU_SUB, x"05", x"03", x"02", '0', '1', '0', '0', "SUB A>B");
        alu_check(ALU_SUB, x"05", x"05", x"00", '1', '1', '0', '0', "SUB A=B");
        alu_check(ALU_SUB, x"03", x"05", x"FE", '0', '0', '1', '0', "SUB borrow");
        alu_check(ALU_SUB, x"80", x"01", x"7F", '0', '1', '0', '1', "SUB overflow");
        alu_check(ALU_AND, x"F0", x"3C", x"30", '0', '0', '0', '0', "AND");
        alu_check(ALU_OR,  x"30", x"3C", x"3C", '0', '0', '0', '0', "OR");
        alu_check(ALU_XOR, x"3C", x"3C", x"00", '1', '0', '0', '0', "XOR");
        alu_check(ALU_NOT, x"0F", x"AA", x"F0", '0', '0', '1', '0', "NOT");
        alu_check(ALU_SHL, x"81", x"FF", x"02", '0', '1', '0', '0', "SHL expulsa bit 7");
        alu_check(ALU_SHL, x"40", x"FF", x"80", '0', '0', '1', '0', "SHL para N");
        alu_check(ALU_SHL, x"80", x"00", x"00", '1', '1', '0', '0', "SHL para zero");
        alu_check(ALU_SHR, x"81", x"FF", x"40", '0', '1', '0', '0', "SHR expulsa bit 0");
        alu_check(ALU_SHR, x"01", x"00", x"00", '1', '1', '0', '0', "SHR para zero");
        alu_check(ALU_SHR, x"80", x"00", x"40", '0', '0', '0', '0', "SHR sem carry");
        -- sem flags_write as flags não mudam
        alu_op <= ALU_ADD; a_value <= x"00"; b_value <= x"00"; flags_write <= '0'; tick;
        assert fz = '0' report "flags não deveriam mudar sem flags_write" severity failure;

        -- ---------------------------------------------------------- bus_mux_v2
        bus_sel <= BUS_NONE;   wait for 1 ns; assert dbus = x"00" report "mux NONE" severity failure;
        bus_sel <= BUS_PC_LO;  wait for 1 ns; assert dbus = x"11" report "mux PC_LO" severity failure;
        bus_sel <= BUS_PC_HI;  wait for 1 ns; assert dbus = x"22" report "mux PC_HI" severity failure;
        bus_sel <= BUS_A;      wait for 1 ns; assert dbus = x"33" report "mux A" severity failure;
        bus_sel <= BUS_ALU;    wait for 1 ns; assert dbus = x"44" report "mux ALU" severity failure;
        bus_sel <= BUS_ROM;    wait for 1 ns; assert dbus = x"55" report "mux ROM" severity failure;
        bus_sel <= BUS_RAM;    wait for 1 ns; assert dbus = x"66" report "mux RAM" severity failure;
        bus_sel <= BUS_VRAM;   wait for 1 ns; assert dbus = x"77" report "mux VRAM" severity failure;
        bus_sel <= BUS_IO;     wait for 1 ns; assert dbus = x"88" report "mux IO" severity failure;
        bus_sel <= BUS_IMM_LO; wait for 1 ns; assert dbus = x"99" report "mux IMM_LO" severity failure;
        for s in 10 to 15 loop
            bus_sel <= std_logic_vector(to_unsigned(s, 4)); wait for 1 ns;
            assert dbus = x"00" report "código de mux não definido deveria dar 0x00" severity failure;
        end loop;

        report "Todos os testes do datapath v2 passaram" severity note;
        finish;
    end process;
end architecture simulation;
