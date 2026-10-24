library ieee;
use ieee.std_logic_1164.all;

-- Registrador A de 8 bits (acumulador).
-- a_value alimenta a ULA; bus_out pode ser selecionado como fonte do barramento.
entity register_a is
    port (
        -- Entradas:
        -- clk: clock; captura ocorre na borda de subida.
        -- reset: reset síncrono ativo em '1'; limpa A para 0x00.
        -- load_a: captura a_in na próxima borda de subida.
        -- a_in: dado escolhido pelo datapath (barramento ou resultado da ULA).
        -- a_out_enable: habilita A como fonte do barramento interno.
        clk           : in  std_logic;
        reset         : in  std_logic;
        load_a        : in  std_logic;
        a_in          : in  std_logic_vector(7 downto 0);
        a_out_enable  : in  std_logic;

        -- Saídas:
        -- a_value: valor atual de A, conectado à entrada A da ULA.
        -- bus_out: valor de A quando a_out_enable='1', senão zero.
        a_value       : out std_logic_vector(7 downto 0);
        bus_out       : out std_logic_vector(7 downto 0)
    );
end entity register_a;

architecture rtl of register_a is
    signal a_reg : std_logic_vector(7 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                a_reg <= (others => '0');
            elsif load_a = '1' then
                a_reg <= a_in;
            end if;
        end if;
    end process;

    a_value <= a_reg;

    -- Em FPGA, a habilitação é uma seleção lógica de barramento, não tri-state.
    bus_out <= a_reg when a_out_enable = '1' else (others => '0');
end architecture rtl;
