library ieee;
use ieee.std_logic_1164.all;

-- Registrador B de 8 bits. B é segundo operando e não dirige o barramento.
entity register_b is
    port (
        -- Entradas:
        -- clk: clock; captura ocorre na borda de subida.
        -- reset: reset síncrono ativo em '1'; limpa B para 0x00.
        -- load_b: captura b_in na próxima borda de subida.
        -- b_in: dado do barramento interno a ser usado como operando B.
        clk      : in  std_logic;
        reset    : in  std_logic;
        load_b   : in  std_logic;
        b_in     : in  std_logic_vector(7 downto 0);

        -- Saída:
        -- b_value: valor atual de B, conectado somente à entrada B da ULA.
        b_value  : out std_logic_vector(7 downto 0)
    );
end entity register_b;

architecture rtl of register_b is
    signal b_reg : std_logic_vector(7 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                b_reg <= (others => '0');
            elsif load_b = '1' then
                b_reg <= b_in;
            end if;
        end if;
    end process;

    b_value <= b_reg;
end architecture rtl;
