library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- ULA de 8 bits com flags registradas.
entity alu is
    port (
        -- Entradas:
        -- a_value, b_value: operandos vindos dos registradores A e B.
        -- alu_op: seleciona a operação conforme os códigos abaixo.
        -- clk: clock para registrar as flags.
        -- clear: limpeza síncrona ativa em '1' para as flags.
        -- flags_write: atualiza flags na borda de subida; resultado é sempre combinacional.
        -- alu_out_enable: seleciona o resultado como fonte do barramento interno.
        a_value       : in  std_logic_vector(7 downto 0);
        b_value       : in  std_logic_vector(7 downto 0);
        alu_op        : in  std_logic_vector(2 downto 0);
        clk           : in  std_logic;
        clear         : in  std_logic;
        flags_write   : in  std_logic;
        alu_out_enable: in  std_logic;

        -- Saídas:
        -- result: resultado combinacional da operação selecionada.
        -- bus_out: result quando alu_out_enable='1', senão zero.
        -- zero/carry/negative/overflow: flags registradas para controle de desvios.
        result        : out std_logic_vector(7 downto 0);
        bus_out       : out std_logic_vector(7 downto 0);
        flag_zero     : out std_logic;
        flag_carry    : out std_logic;
        flag_negative : out std_logic;
        flag_overflow : out std_logic
    );
end entity alu;

architecture rtl of alu is
    -- Códigos de operação:
    -- 000 ADD: A + B
    -- 001 SUB/CMP: A - B (CMP usa flags e ignora result, sem carregar A)
    -- 010 AND: A and B
    -- 011 OR : A or B
    -- 100 XOR: A xor B (útil para comparação de igualdade via flag Z)
    -- 101 NOT_A: not A
    -- 110 PASS_A: A
    -- 111 reservado: resultado zero
    signal result_comb : std_logic_vector(7 downto 0);
    signal zero_comb   : std_logic;
    signal carry_comb  : std_logic;
    signal negative_comb : std_logic;
    signal overflow_comb : std_logic;
    signal zero_reg    : std_logic := '0';
    signal carry_reg   : std_logic := '0';
    signal negative_reg: std_logic := '0';
    signal overflow_reg: std_logic := '0';
begin
    process (a_value, b_value, alu_op)
        variable a_ext : unsigned(8 downto 0);
        variable b_ext : unsigned(8 downto 0);
        variable tmp   : unsigned(8 downto 0);
        variable res   : std_logic_vector(7 downto 0);
        variable c     : std_logic;
        variable v     : std_logic;
    begin
        a_ext := '0' & unsigned(a_value);
        b_ext := '0' & unsigned(b_value);
        tmp   := (others => '0');
        res   := (others => '0');
        c     := '0';
        v     := '0';

        case alu_op is
            when "000" => -- ADD; carry é o nono bit.
                tmp := a_ext + b_ext;
                res := std_logic_vector(tmp(7 downto 0));
                c := tmp(8);
                v := (not (a_value(7) xor b_value(7))) and
                     (a_value(7) xor res(7));

            when "001" => -- SUB/CMP; carry=1 significa sem borrow.
                -- Inverte só os 8 bits de B; o bit 8 (carry) deve entrar como 0.
                tmp := a_ext + ('0' & (not unsigned(b_value))) + 1;
                res := std_logic_vector(tmp(7 downto 0));
                c := tmp(8);
                v := (a_value(7) xor b_value(7)) and
                     (a_value(7) xor res(7));

            when "010" => res := a_value and b_value;
            when "011" => res := a_value or b_value;
            when "100" => res := a_value xor b_value;
            when "101" => res := not a_value;
            when "110" => res := a_value;
            when others => res := (others => '0');
        end case;

        result_comb <= res;
        if res = x"00" then
            zero_comb <= '1';
        else
            zero_comb <= '0';
        end if;
        negative_comb <= res(7);
        carry_comb <= c;
        overflow_comb <= v;
    end process;

    process (clk)
    begin
        if rising_edge(clk) then
            if clear = '1' then
                zero_reg <= '0';
                carry_reg <= '0';
                negative_reg <= '0';
                overflow_reg <= '0';
            elsif flags_write = '1' then
                zero_reg <= zero_comb;
                carry_reg <= carry_comb;
                negative_reg <= negative_comb;
                overflow_reg <= overflow_comb;
            end if;
        end if;
    end process;

    result <= result_comb;
    bus_out <= result_comb when alu_out_enable = '1' else (others => '0');
    flag_zero <= zero_reg;
    flag_carry <= carry_reg;
    flag_negative <= negative_reg;
    flag_overflow <= overflow_reg;
end architecture rtl;
