library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Contador de programa de 16 bits (CPU v2). Reset síncrono ativo em '1' (PC = 0x0000).
-- Prioridade: reset > load16 > load_lo/load_hi > inc.
entity program_counter16 is
    port (
        -- clk, reset: clock e reset síncrono.
        -- inc: PC <- PC + 1 (wrap de 0xFFFF para 0x0000).
        -- load16 / load16_value: PC <- valor de 16 bits (JMP, Jcc tomado, CALL).
        -- load_lo / load_hi / load_byte: carrega só o byte baixo ou alto com o DBUS (RET).
        clk          : in  std_logic;
        reset        : in  std_logic;
        inc          : in  std_logic;
        load16       : in  std_logic;
        load16_value : in  std_logic_vector(15 downto 0);
        load_lo      : in  std_logic;
        load_hi      : in  std_logic;
        load_byte    : in  std_logic_vector(7 downto 0);
        -- pc_value: valor atual (vai ao mux de endereço e, por bytes, ao DBUS).
        pc_value     : out std_logic_vector(15 downto 0)
    );
end entity program_counter16;

architecture rtl of program_counter16 is
    signal pc_reg : unsigned(15 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                pc_reg <= (others => '0');
            elsif load16 = '1' then
                pc_reg <= unsigned(load16_value);
            elsif load_lo = '1' or load_hi = '1' then
                if load_lo = '1' then
                    pc_reg(7 downto 0) <= unsigned(load_byte);
                end if;
                if load_hi = '1' then
                    pc_reg(15 downto 8) <= unsigned(load_byte);
                end if;
            elsif inc = '1' then
                pc_reg <= pc_reg + 1;
            end if;
        end if;
    end process;

    pc_value <= std_logic_vector(pc_reg);
end architecture rtl;
