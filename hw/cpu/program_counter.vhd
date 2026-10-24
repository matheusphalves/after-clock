library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Contador de programa portátil, sem dependência de fabricante.
-- Reset síncrono ativo em nível alto.
entity program_counter is
    port (
        -- Entradas de controle e temporização:
        -- clk: clock; o PC só muda na borda de subida.
        -- reset: reset síncrono ativo em '1'; limpa o PC para 0x00.
        -- enable: habilita atualização do PC; quando '0', mantém o valor atual.
        -- increment: solicita PC := PC + 1 quando enable='1' e pc_load='0'.
        -- pc_load: solicita carga de load_value; tem prioridade sobre increment.
        -- load_value: endereço de destino usado em desvios/saltos.
        -- pc_out_enable: seleciona o valor atual do PC na saída bus_out.
        clk          : in  std_logic;
        reset        : in  std_logic;
        enable       : in  std_logic;
        increment    : in  std_logic;
        pc_load      : in  std_logic;
        load_value   : in  std_logic_vector(7 downto 0);
        pc_out_enable: in  std_logic;

        -- Saídas:
        -- pc_value: valor atual do contador, disponível para a lógica interna.
        -- bus_out: valor do PC quando pc_out_enable='1'; caso contrário, zero.
        --          Em FPGA, a habilitação corresponde à seleção em um mux,
        --          e não a um driver tri-state interno.
        pc_value     : out std_logic_vector(7 downto 0);
        bus_out      : out std_logic_vector(7 downto 0)
    );
end entity program_counter;

architecture rtl of program_counter is
    signal pc_reg : unsigned(7 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                pc_reg <= (others => '0');
            elsif enable = '1' then
                -- Carga de destino tem prioridade sobre incremento.
                if pc_load = '1' then
                    pc_reg <= unsigned(load_value);
                elsif increment = '1' then
                    -- A aritmética unsigned de 8 bits faz wrap de FF para 00.
                    pc_reg <= pc_reg + 1;
                end if;
            end if;
        end if;
    end process;

    pc_value <= std_logic_vector(pc_reg);

    -- Em FPGA, isto representa a seleção do PC como fonte de um mux de barramento,
    -- não uma saída tri-state física dentro da lógica programável.
    bus_out <= std_logic_vector(pc_reg) when pc_out_enable = '1'
               else (others => '0');
end architecture rtl;
