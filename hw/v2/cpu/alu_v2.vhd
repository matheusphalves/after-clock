library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- ULA de 8 bits da CPU v2: resultado combinacional, flags registradas.
-- Acrescenta SHL/SHR em relação à v1 e não tem bus_out (o bus_mux_v2 escolhe a fonte).
--   000 ADD   001 SUB/CMP   010 AND   011 OR   100 XOR   101 NOT A   110 SHL   111 SHR
-- Flags: Z (resultado 0), C (carry/sem borrow/bit expulso), N (bit 7), V (overflow).
entity alu_v2 is
    port (
        a_value     : in  std_logic_vector(7 downto 0);
        b_value     : in  std_logic_vector(7 downto 0);
        alu_op      : in  std_logic_vector(2 downto 0);
        clk         : in  std_logic;
        clear       : in  std_logic; -- zera as flags (síncrono)
        flags_write : in  std_logic; -- grava as flags na borda de subida
        result      : out std_logic_vector(7 downto 0);
        flag_zero     : out std_logic;
        flag_carry    : out std_logic;
        flag_negative : out std_logic;
        flag_overflow : out std_logic
    );
end entity alu_v2;

architecture rtl of alu_v2 is
    signal result_comb : std_logic_vector(7 downto 0);
    signal c_comb, v_comb : std_logic;
    signal z_reg, c_reg, n_reg, v_reg : std_logic := '0';
begin
    process (a_value, b_value, alu_op)
        variable tmp : unsigned(8 downto 0);
        variable res : std_logic_vector(7 downto 0);
        variable c, v : std_logic;
    begin
        tmp := (others => '0');
        res := (others => '0');
        c := '0';
        v := '0';
        case alu_op is
            when "000" => -- ADD
                tmp := ('0' & unsigned(a_value)) + ('0' & unsigned(b_value));
                res := std_logic_vector(tmp(7 downto 0));
                c := tmp(8);
                v := (not (a_value(7) xor b_value(7))) and (a_value(7) xor res(7));
            when "001" => -- SUB/CMP; C = 1 significa sem borrow (A >= B)
                tmp := ('0' & unsigned(a_value)) + ('0' & (not unsigned(b_value))) + 1;
                res := std_logic_vector(tmp(7 downto 0));
                c := tmp(8);
                v := (a_value(7) xor b_value(7)) and (a_value(7) xor res(7));
            when "010" => res := a_value and b_value;
            when "011" => res := a_value or b_value;
            when "100" => res := a_value xor b_value;
            when "101" => res := not a_value;
            when "110" => res := a_value(6 downto 0) & '0'; c := a_value(7); -- SHL
            when others => res := '0' & a_value(7 downto 1); c := a_value(0); -- SHR
        end case;
        result_comb <= res;
        c_comb <= c;
        v_comb <= v;
    end process;

    process (clk)
    begin
        if rising_edge(clk) then
            if clear = '1' then
                z_reg <= '0'; c_reg <= '0'; n_reg <= '0'; v_reg <= '0';
            elsif flags_write = '1' then
                if result_comb = x"00" then z_reg <= '1'; else z_reg <= '0'; end if;
                c_reg <= c_comb;
                n_reg <= result_comb(7);
                v_reg <= v_comb;
            end if;
        end if;
    end process;

    result        <= result_comb;
    flag_zero     <= z_reg;
    flag_carry    <= c_reg;
    flag_negative <= n_reg;
    flag_overflow <= v_reg;
end architecture rtl;
