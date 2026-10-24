library ieee;
use ieee.std_logic_1164.all;

-- Registrador de endereço de memória (MAR) de 8 bits.
-- Recebe o endereço pelo barramento interno e o mantém estável para a RAM.
entity memory_address_register is
    port (
        -- Entradas:
        -- clk: clock; a captura ocorre na borda de subida.
        -- reset: reset síncrono ativo em '1'; limpa o MAR para 0x00.
        -- mar_load: quando '1', captura bus_in na próxima borda de subida.
        -- bus_in: endereço de 8 bits vindo do barramento interno (BUS_OUT).
        clk      : in  std_logic;
        reset    : in  std_logic;
        mar_load : in  std_logic;
        bus_in   : in  std_logic_vector(7 downto 0);

        -- Saída:
        -- mar_addr: endereço registrado; conecte diretamente a RAM.addr.
        mar_addr : out std_logic_vector(7 downto 0)
    );
end entity memory_address_register;

architecture rtl of memory_address_register is
    signal mar_reg : std_logic_vector(7 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                mar_reg <= (others => '0');
            elsif mar_load = '1' then
                mar_reg <= bus_in;
            end if;
        end if;
    end process;

    mar_addr <= mar_reg;
end architecture rtl;
