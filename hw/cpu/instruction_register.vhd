library ieee;
use ieee.std_logic_1164.all;

-- Registrador de instrução para a ISA de instruções fixas de 2 bytes.
-- Armazena separadamente o opcode e o operando buscados da memória.
entity instruction_register is
    port (
        -- Entradas:
        -- clk: clock; capturas ocorrem na borda de subida.
        -- reset: reset síncrono ativo em '1'; limpa opcode e operando para 0x00.
        -- load_opcode: captura instruction_data no registrador de opcode.
        -- load_operand: captura instruction_data no registrador de operando.
        -- instruction_data: byte atual retornado pela memória selecionada.
        clk              : in  std_logic;
        reset            : in  std_logic;
        load_opcode      : in  std_logic;
        load_operand     : in  std_logic;
        instruction_data : in  std_logic_vector(7 downto 0);

        -- Saídas:
        -- opcode: primeiro byte da instrução; usado pela unidade de controle.
        -- operand: segundo byte; pode ser imediato, endereço ou destino de salto.
        opcode           : out std_logic_vector(7 downto 0);
        operand          : out std_logic_vector(7 downto 0)
    );
end entity instruction_register;

architecture rtl of instruction_register is
    signal opcode_reg  : std_logic_vector(7 downto 0) := (others => '0');
    signal operand_reg : std_logic_vector(7 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                opcode_reg  <= (others => '0');
                operand_reg <= (others => '0');
            else
                if load_opcode = '1' then
                    opcode_reg <= instruction_data;
                end if;

                if load_operand = '1' then
                    operand_reg <= instruction_data;
                end if;
            end if;
        end if;
    end process;

    opcode  <= opcode_reg;
    operand <= operand_reg;
end architecture rtl;
