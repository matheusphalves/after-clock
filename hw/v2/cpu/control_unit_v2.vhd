library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.isa_v2_pkg.all;
use work.bus_sel_v2_pkg.all;

-- Unidade de controle da CPU v2 (FSM de Moore: cada estado dura um ciclo de clock).
--
-- BUSCA (instruções de 1 a 3 bytes; o comprimento vem do opcode):
--   S_MAR   MAR <- PC
--   S_RD    lê a memória; PC <- PC + 1
--   S_LD    carrega o byte lido em IR.opcode (idx 0), IR.imm_lo (idx 1) ou IR.imm_hi (idx 2)
--   S_DEC   (após o opcode) já faz MAR <- PC por antecipação; se a instrução tem operando
--           segue para S_RD, senão vai direto a S_EXEC
-- EXECUÇÃO: S_EXEC e, nas instruções que precisam de mais ciclos, S_X1..S_X6.
--   LDA/LDB  EXEC: MAR <- end | X1: lê | X2: A/B <- dado
--   STA      EXEC: MAR <- end | X1: grava A
--   PUSH     EXEC: SP-1 | X1: MAR <- SP | X2: grava A
--   POP      EXEC: MAR <- SP | X1: lê | X2: A <- dado, SP+1
--   CALL     EXEC: SP-1 | X1: MAR <- SP | X2: grava PC alto | X3: SP-1 | X4: MAR <- SP |
--            X5: grava PC baixo | X6: PC <- destino
--   RET      EXEC: MAR <- SP | X1: lê | X2: PC baixo <- dado, SP+1 | X3: MAR <- SP |
--            X4: lê | X5: PC alto <- dado, SP+1
--
-- A memória responde com 1 ciclo de latência e o decodificador só fica ativo no ciclo do
-- mem_read. Por isso a CU memoriza qual alvo respondeu (mem_src) e o usa para escolher a fonte do
-- DBUS no ciclo seguinte. Cada acesso dura exatamente um ciclo (ler UART_DATA consome o byte).
--
-- ce = '0' congela a CU: o estado não muda e todas as saídas ficam inativas (passo a passo).
-- Opcodes indefinidos agem como NOP.
entity control_unit_v2 is
    port (
        clk, reset : in std_logic;
        ce         : in std_logic;
        ir_opcode  : in std_logic_vector(7 downto 0);
        alu_flags  : in std_logic_vector(3 downto 0); -- {Z, C, N, V}
        rom_ce, ram_ce, vram_ce, io_sel : in std_logic;

        pc_inc, pc_load16, pc_load_lo, pc_load_hi : out std_logic;
        mar_load      : out std_logic;
        addr_sel      : out std_logic_vector(1 downto 0);
        load_opcode, load_imm_lo, load_imm_hi : out std_logic;
        load_a, load_b : out std_logic;
        alu_op        : out std_logic_vector(2 downto 0);
        flags_write   : out std_logic;
        hl_load16, hl_inc, hl_dec : out std_logic;
        sp_load16, sp_inc, sp_dec : out std_logic;
        mem_read, mem_write : out std_logic;
        bus_sel       : out std_logic_vector(3 downto 0);

        -- observação (painel frontal / passo a passo)
        instr_boundary : out std_logic; -- '1' no início de cada instrução
        halted         : out std_logic;
        state_code     : out std_logic_vector(3 downto 0)
    );
end entity control_unit_v2;

architecture rtl of control_unit_v2 is
    type state_t is (S_MAR, S_RD, S_LD, S_DEC, S_EXEC, S_X1, S_X2, S_X3, S_X4, S_X5, S_X6, S_HALT);
    signal state     : state_t := S_MAR;
    signal fetch_idx : natural range 0 to 2 := 0;
    signal mem_src   : std_logic_vector(3 downto 0) := BUS_NONE;
    signal rd_i, wr_i : std_logic;

    -- Classificação do opcode (para deixar o case legível).
    function is_load(op : std_logic_vector(7 downto 0)) return boolean is
    begin
        return op = OP_LDA or op = OP_LDB or op = OP_LDA_HL or op = OP_LDB_HL;
    end function;
    function is_store(op : std_logic_vector(7 downto 0)) return boolean is
    begin
        return op = OP_STA or op = OP_STA_HL;
    end function;
    function is_alu(op : std_logic_vector(7 downto 0)) return boolean is
    begin
        return op >= OP_ADD and op <= OP_SHR;
    end function;
    function loads_b(op : std_logic_vector(7 downto 0)) return boolean is
    begin
        return op = OP_LDB or op = OP_LDB_HL;
    end function;
begin
    ---------------------------------------------------------------- registrador de estado
    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state     <= S_MAR;
                fetch_idx <= 0;
                mem_src   <= BUS_NONE;
            elsif ce = '1' then
                if rd_i = '1' then
                    if rom_ce = '1' then
                        mem_src <= BUS_ROM;
                    elsif ram_ce = '1' then
                        mem_src <= BUS_RAM;
                    elsif vram_ce = '1' then
                        mem_src <= BUS_VRAM;
                    elsif io_sel = '1' then
                        mem_src <= BUS_IO;
                    else
                        mem_src <= BUS_NONE; -- endereço sem memória: lê 0x00
                    end if;
                end if;

                case state is
                    when S_MAR => state <= S_RD;
                    when S_RD  => state <= S_LD;
                    when S_LD =>
                        if fetch_idx = 0 then
                            state <= S_DEC;
                        elsif fetch_idx = 1 and operand_bytes(ir_opcode) = 2 then
                            fetch_idx <= 2;
                            state <= S_MAR;
                        else
                            state <= S_EXEC;
                        end if;
                    when S_DEC =>
                        if operand_bytes(ir_opcode) = 0 then
                            state <= S_EXEC;
                        else
                            fetch_idx <= 1;
                            state <= S_RD;
                        end if;

                    when S_EXEC =>
                        if ir_opcode = OP_HLT then
                            state <= S_HALT;
                        elsif is_load(ir_opcode) or is_store(ir_opcode) or ir_opcode = OP_PUSH_A
                              or ir_opcode = OP_POP_A or ir_opcode = OP_CALL or ir_opcode = OP_RET then
                            state <= S_X1;
                        else
                            state <= S_MAR; fetch_idx <= 0;
                        end if;

                    when S_X1 =>
                        if is_store(ir_opcode) then
                            state <= S_MAR; fetch_idx <= 0;
                        else
                            state <= S_X2;
                        end if;
                    when S_X2 =>
                        if ir_opcode = OP_CALL or ir_opcode = OP_RET then
                            state <= S_X3;
                        else
                            state <= S_MAR; fetch_idx <= 0;
                        end if;
                    when S_X3 => state <= S_X4;
                    when S_X4 => state <= S_X5;
                    when S_X5 =>
                        if ir_opcode = OP_CALL then
                            state <= S_X6;
                        else
                            state <= S_MAR; fetch_idx <= 0;
                        end if;
                    when S_X6 => state <= S_MAR; fetch_idx <= 0;
                    when S_HALT => state <= S_HALT;
                end case;
            end if;
        end if;
    end process;

    ---------------------------------------------------------------- saídas (Moore)
    process (state, fetch_idx, ir_opcode, alu_flags, mem_src, ce)
        variable jump : boolean;
    begin
        pc_inc <= '0'; pc_load16 <= '0'; pc_load_lo <= '0'; pc_load_hi <= '0';
        mar_load <= '0'; addr_sel <= ADDR_PC;
        load_opcode <= '0'; load_imm_lo <= '0'; load_imm_hi <= '0';
        load_a <= '0'; load_b <= '0';
        alu_op <= ALU_ADD; flags_write <= '0';
        hl_load16 <= '0'; hl_inc <= '0'; hl_dec <= '0';
        sp_load16 <= '0'; sp_inc <= '0'; sp_dec <= '0';
        rd_i <= '0'; wr_i <= '0';
        bus_sel <= BUS_NONE;
        jump := false;

        if ce = '1' then
            case state is
                when S_MAR | S_DEC =>
                    addr_sel <= ADDR_PC; mar_load <= '1';

                when S_RD =>
                    rd_i <= '1'; pc_inc <= '1';

                when S_LD =>
                    bus_sel <= mem_src;
                    case fetch_idx is
                        when 0      => load_opcode <= '1';
                        when 1      => load_imm_lo <= '1';
                        when others => load_imm_hi <= '1';
                    end case;

                when S_EXEC =>
                    if ir_opcode = OP_LDI_A then
                        bus_sel <= BUS_IMM_LO; load_a <= '1';
                    elsif ir_opcode = OP_LDI_B then
                        bus_sel <= BUS_IMM_LO; load_b <= '1';
                    elsif ir_opcode = OP_LDI_HL then
                        hl_load16 <= '1';
                    elsif ir_opcode = OP_LDI_SP then
                        sp_load16 <= '1';
                    elsif ir_opcode = OP_MOV_BA then
                        bus_sel <= BUS_A; load_b <= '1';
                    elsif ir_opcode = OP_INC_HL then
                        hl_inc <= '1';
                    elsif ir_opcode = OP_DEC_HL then
                        hl_dec <= '1';
                    elsif is_alu(ir_opcode) then
                        flags_write <= '1';
                        case ir_opcode is
                            when OP_ADD => alu_op <= ALU_ADD;
                            when OP_SUB => alu_op <= ALU_SUB;
                            when OP_CMP => alu_op <= ALU_SUB;
                            when OP_AND => alu_op <= ALU_AND;
                            when OP_OR  => alu_op <= ALU_OR;
                            when OP_XOR => alu_op <= ALU_XOR;
                            when OP_NOT => alu_op <= ALU_NOT;
                            when OP_SHL => alu_op <= ALU_SHL;
                            when others => alu_op <= ALU_SHR;
                        end case;
                        if ir_opcode /= OP_CMP then
                            bus_sel <= BUS_ALU; load_a <= '1';
                        end if;
                    elsif ir_opcode = OP_JMP then jump := true;
                    elsif ir_opcode = OP_JZ  then jump := alu_flags(FLAG_Z) = '1';
                    elsif ir_opcode = OP_JNZ then jump := alu_flags(FLAG_Z) = '0';
                    elsif ir_opcode = OP_JC  then jump := alu_flags(FLAG_C) = '1';
                    elsif ir_opcode = OP_JN  then jump := alu_flags(FLAG_N) = '1';
                    elsif ir_opcode = OP_LDA or ir_opcode = OP_LDB or ir_opcode = OP_STA then
                        addr_sel <= ADDR_IMM; mar_load <= '1';
                    elsif ir_opcode = OP_LDA_HL or ir_opcode = OP_LDB_HL or ir_opcode = OP_STA_HL then
                        addr_sel <= ADDR_HL; mar_load <= '1';
                    elsif ir_opcode = OP_PUSH_A or ir_opcode = OP_CALL then
                        sp_dec <= '1';
                    elsif ir_opcode = OP_POP_A or ir_opcode = OP_RET then
                        addr_sel <= ADDR_SP; mar_load <= '1';
                    end if;
                    if jump then pc_load16 <= '1'; end if;

                when S_X1 =>
                    if is_load(ir_opcode) or ir_opcode = OP_POP_A or ir_opcode = OP_RET then
                        rd_i <= '1';
                    elsif is_store(ir_opcode) then
                        bus_sel <= BUS_A; wr_i <= '1';
                    else -- PUSH, CALL: MAR <- SP (já decrementado)
                        addr_sel <= ADDR_SP; mar_load <= '1';
                    end if;

                when S_X2 =>
                    if is_load(ir_opcode) then
                        bus_sel <= mem_src;
                        if loads_b(ir_opcode) then load_b <= '1'; else load_a <= '1'; end if;
                    elsif ir_opcode = OP_PUSH_A then
                        bus_sel <= BUS_A; wr_i <= '1';
                    elsif ir_opcode = OP_POP_A then
                        bus_sel <= mem_src; load_a <= '1'; sp_inc <= '1';
                    elsif ir_opcode = OP_CALL then
                        bus_sel <= BUS_PC_HI; wr_i <= '1';
                    elsif ir_opcode = OP_RET then
                        bus_sel <= mem_src; pc_load_lo <= '1'; sp_inc <= '1';
                    end if;

                when S_X3 =>
                    if ir_opcode = OP_CALL then
                        sp_dec <= '1';
                    else -- RET
                        addr_sel <= ADDR_SP; mar_load <= '1';
                    end if;

                when S_X4 =>
                    if ir_opcode = OP_CALL then
                        addr_sel <= ADDR_SP; mar_load <= '1';
                    else -- RET
                        rd_i <= '1';
                    end if;

                when S_X5 =>
                    if ir_opcode = OP_CALL then
                        bus_sel <= BUS_PC_LO; wr_i <= '1';
                    else -- RET
                        bus_sel <= mem_src; pc_load_hi <= '1'; sp_inc <= '1';
                    end if;

                when S_X6 =>
                    pc_load16 <= '1'; -- CALL: PC <- destino

                when S_HALT =>
                    null;
            end case;
        end if;
    end process;

    mem_read  <= rd_i;
    mem_write <= wr_i;

    instr_boundary <= '1' when state = S_MAR and fetch_idx = 0 else '0';
    halted         <= '1' when state = S_HALT else '0';
    state_code     <= std_logic_vector(to_unsigned(state_t'pos(state), 4));
end architecture rtl;
