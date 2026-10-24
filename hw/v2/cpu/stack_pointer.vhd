library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Ponteiro de pilha de 16 bits (CPU v2). A pilha cresce para baixo:
-- PUSH decrementa e depois grava; POP lê e depois incrementa.
-- Prioridade: reset > load16 > inc > dec.
entity stack_pointer is
    generic (
        -- Valor após o reset: um endereço acima do fim da RAM (0x5FFF + 1),
        -- assim o primeiro PUSH grava em 0x5FFF.
        RESET_VALUE : std_logic_vector(15 downto 0) := x"6000"
    );
    port (
        clk     : in  std_logic;
        reset   : in  std_logic; -- síncrono, ativo em '1'
        load16  : in  std_logic; -- SP <- value16 (instrução LDI SP)
        value16 : in  std_logic_vector(15 downto 0);
        inc     : in  std_logic;
        dec     : in  std_logic;
        sp      : out std_logic_vector(15 downto 0)
    );
end entity stack_pointer;

architecture rtl of stack_pointer is
    signal sp_reg : unsigned(15 downto 0) := unsigned(RESET_VALUE);
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                sp_reg <= unsigned(RESET_VALUE);
            elsif load16 = '1' then
                sp_reg <= unsigned(value16);
            elsif inc = '1' then
                sp_reg <= sp_reg + 1;
            elsif dec = '1' then
                sp_reg <= sp_reg - 1;
            end if;
        end if;
    end process;

    sp <= std_logic_vector(sp_reg);
end architecture rtl;
