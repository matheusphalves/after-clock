library ieee;
use ieee.std_logic_1164.all;
use work.bus_sel_pkg.all;
use work.isa_pkg.all;

-- Unidade de controle (FSM de Moore): cada estado dura um ciclo de clock e as
-- saídas dependem só do estado, do opcode já registrado no IR, das flags da ULA
-- e da origem da última leitura de memória.
--
-- Sequência de uma instrução (todas têm 2 bytes: opcode e operando):
--   FETCH_MAR_OP   MAR <- PC
--   FETCH_READ_OP  lê a memória; PC <- PC + 1
--   FETCH_IR_OP    IR.opcode <- dado lido
--   FETCH_MAR_ARG  MAR <- PC
--   FETCH_READ_ARG lê a memória; PC <- PC + 1
--   FETCH_IR_ARG   IR.operand <- dado lido
--   EXECUTE        executa (1 ciclo) ou inicia o acesso à memória
--   ST_MEM_READ / ST_MEM_LOAD  (LDA/LDB) lê o endereço e carrega A ou B
--   ST_MEM_STORE               (STA) escreve A no endereço
--   HALTED                HLT: fica parado até o reset
--
-- A memória responde com 1 ciclo de latência e o decodificador só fica ativo
-- no ciclo do mem_read. Por isso a CU memoriza qual alvo respondeu (mem_src) e
-- usa essa informação para selecionar o BUS_MUX no ciclo seguinte.
-- Cada acesso (mem_read ou mem_write) dura exatamente um ciclo, como exige a E/S.
-- Opcodes não definidos se comportam como NOP.
entity control_unit is
    port (
        -- Entradas:
        -- clk, reset: clock e reset síncrono ativo em '1'.
        -- ir_opcode: opcode do registrador de instrução.
        -- alu_flags: {Z, C, N, V} registradas na ULA.
        -- rom_ce, ram_ce, io_sel: saídas do decodificador de endereços.
        clk             : in  std_logic;
        reset           : in  std_logic;
        ir_opcode       : in  std_logic_vector(7 downto 0);
        alu_flags       : in  std_logic_vector(3 downto 0);
        rom_ce          : in  std_logic;
        ram_ce          : in  std_logic;
        io_sel          : in  std_logic;

        -- Grupo PC_CTRL.
        pc_enable       : out std_logic;
        pc_increment    : out std_logic;
        pc_load         : out std_logic;
        pc_out_enable   : out std_logic;
        -- Grupo MAR_CTRL.
        mar_load        : out std_logic;
        -- Grupo IR_CTRL.
        load_opcode     : out std_logic;
        load_operand    : out std_logic;
        -- Grupo REG_CTRL.
        load_a          : out std_logic;
        a_out_enable    : out std_logic;
        load_b          : out std_logic;
        -- Grupo ALU_CTRL.
        alu_op          : out std_logic_vector(2 downto 0);
        flags_write     : out std_logic;
        alu_out_enable  : out std_logic;
        -- Grupo MEM_CTRL.
        mem_read        : out std_logic;
        mem_write       : out std_logic;
        -- BUS_SEL.
        bus_sel         : out std_logic_vector(2 downto 0)
    );
end entity control_unit;

architecture rtl of control_unit is
    type state_t is (
        FETCH_MAR_OP, FETCH_READ_OP, FETCH_IR_OP,
        FETCH_MAR_ARG, FETCH_READ_ARG, FETCH_IR_ARG,
        EXECUTE, ST_MEM_READ, ST_MEM_LOAD, ST_MEM_STORE, HALTED
    );

    signal state      : state_t := FETCH_MAR_OP;
    signal mem_src    : std_logic_vector(2 downto 0) := BUS_SEL_NONE;
    signal mem_read_i : std_logic;
begin
    -- Registrador de estado e da origem da leitura.
    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state   <= FETCH_MAR_OP;
                mem_src <= BUS_SEL_NONE;
            else
                -- No ciclo do mem_read, anota qual alvo está respondendo.
                if mem_read_i = '1' then
                    if rom_ce = '1' then
                        mem_src <= BUS_SEL_ROM;
                    elsif ram_ce = '1' then
                        mem_src <= BUS_SEL_RAM;
                    elsif io_sel = '1' then
                        mem_src <= BUS_SEL_IO;
                    else
                        mem_src <= BUS_SEL_NONE; -- endereço reservado: lê 0x00
                    end if;
                end if;

                case state is
                    when FETCH_MAR_OP   => state <= FETCH_READ_OP;
                    when FETCH_READ_OP  => state <= FETCH_IR_OP;
                    when FETCH_IR_OP    => state <= FETCH_MAR_ARG;
                    when FETCH_MAR_ARG  => state <= FETCH_READ_ARG;
                    when FETCH_READ_ARG => state <= FETCH_IR_ARG;
                    when FETCH_IR_ARG   => state <= EXECUTE;

                    when EXECUTE =>
                        if ir_opcode = OP_HLT then
                            state <= HALTED;
                        elsif ir_opcode = OP_LDA or ir_opcode = OP_LDB then
                            state <= ST_MEM_READ;
                        elsif ir_opcode = OP_STA then
                            state <= ST_MEM_STORE;
                        else
                            state <= FETCH_MAR_OP;
                        end if;

                    when ST_MEM_READ  => state <= ST_MEM_LOAD;
                    when ST_MEM_LOAD  => state <= FETCH_MAR_OP;
                    when ST_MEM_STORE => state <= FETCH_MAR_OP;
                    when HALTED    => state <= HALTED;
                end case;
            end if;
        end if;
    end process;

    -- Saídas (lógica combinacional de Moore).
    process (state, ir_opcode, alu_flags, mem_src)
        variable take_jump : boolean;
    begin
        -- Valores padrão: nada acontece.
        pc_enable      <= '0';
        pc_increment   <= '0';
        pc_load        <= '0';
        pc_out_enable  <= '0';
        mar_load       <= '0';
        load_opcode    <= '0';
        load_operand   <= '0';
        load_a         <= '0';
        a_out_enable   <= '0';
        load_b         <= '0';
        alu_op         <= ALU_ADD;
        flags_write    <= '0';
        alu_out_enable <= '0';
        mem_read_i     <= '0';
        mem_write      <= '0';
        bus_sel        <= BUS_SEL_NONE;

        case state is
            when FETCH_MAR_OP | FETCH_MAR_ARG =>
                bus_sel       <= BUS_SEL_PC;
                pc_out_enable <= '1';
                mar_load      <= '1';

            when FETCH_READ_OP | FETCH_READ_ARG =>
                mem_read_i   <= '1';
                pc_enable    <= '1';
                pc_increment <= '1';

            when FETCH_IR_OP =>
                bus_sel     <= mem_src;
                load_opcode <= '1';

            when FETCH_IR_ARG =>
                bus_sel      <= mem_src;
                load_operand <= '1';

            when EXECUTE =>
                take_jump := false;
                case ir_opcode is
                    when OP_LDI_A =>
                        bus_sel <= BUS_SEL_OPERAND;
                        load_a  <= '1';

                    when OP_LDI_B =>
                        bus_sel <= BUS_SEL_OPERAND;
                        load_b  <= '1';

                    when OP_LDA | OP_LDB | OP_STA =>
                        -- Carrega o endereço do operando no MAR.
                        bus_sel  <= BUS_SEL_OPERAND;
                        mar_load <= '1';

                    when OP_ADD | OP_SUB | OP_CMP | OP_AND | OP_OR | OP_XOR | OP_NOTA =>
                        flags_write <= '1';
                        case ir_opcode is
                            when OP_ADD  => alu_op <= ALU_ADD;
                            when OP_SUB  => alu_op <= ALU_SUB;
                            when OP_CMP  => alu_op <= ALU_SUB;
                            when OP_AND  => alu_op <= ALU_AND;
                            when OP_OR   => alu_op <= ALU_OR;
                            when OP_XOR  => alu_op <= ALU_XOR;
                            when others  => alu_op <= ALU_NOTA;
                        end case;
                        -- CMP só atualiza flags; as demais gravam o resultado em A.
                        if ir_opcode /= OP_CMP then
                            alu_out_enable <= '1';
                            bus_sel        <= BUS_SEL_ALU;
                            load_a         <= '1';
                        end if;

                    when OP_JMP => take_jump := true;
                    when OP_JZ  => take_jump := alu_flags(FLAG_Z) = '1';
                    when OP_JNZ => take_jump := alu_flags(FLAG_Z) = '0';
                    when OP_JC  => take_jump := alu_flags(FLAG_C) = '1';
                    when OP_JN  => take_jump := alu_flags(FLAG_N) = '1';

                    when others => null; -- NOP, HLT e opcodes indefinidos
                end case;

                if take_jump then
                    bus_sel   <= BUS_SEL_OPERAND;
                    pc_enable <= '1';
                    pc_load   <= '1';
                end if;

            when ST_MEM_READ =>
                mem_read_i <= '1';

            when ST_MEM_LOAD =>
                bus_sel <= mem_src;
                if ir_opcode = OP_LDA then
                    load_a <= '1';
                else
                    load_b <= '1';
                end if;

            when ST_MEM_STORE =>
                bus_sel      <= BUS_SEL_A;
                a_out_enable <= '1';
                mem_write    <= '1';

            when HALTED =>
                null;
        end case;
    end process;

    mem_read <= mem_read_i;
end architecture rtl;
