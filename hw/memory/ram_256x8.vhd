library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- RAM síncrona de 256 posições por 8 bits.
-- A descrição permite que a ferramenta FPGA infira memória interna (BRAM).
entity ram_256x8 is
    port (
        -- Entradas:
        -- clk: clock; leitura/escrita são aceitas na borda de subida.
        -- enable: habilita a operação da RAM; quando '0', não há operação.
        -- write_enabled: '1' grava data_in; '0' realiza leitura síncrona.
        -- mar_addr_in: endereço de 8 bits vindo diretamente da saída do MAR.
        -- data_in: byte a gravar quando enable e write_enabled estiverem ativos.
        clk           : in  std_logic;
        enable        : in  std_logic;
        write_enabled : in  std_logic;
        mar_addr_in   : in  std_logic_vector(7 downto 0);
        data_in       : in  std_logic_vector(7 downto 0);

        -- Saída:
        -- data_out: byte lido; atualiza na borda de subida de uma leitura aceita.
        -- Após a borda de leitura, o dado fica disponível neste sinal.
        data_out      : out std_logic_vector(7 downto 0)
    );
end entity ram_256x8;

architecture rtl of ram_256x8 is
    type ram_type is array (0 to 255) of std_logic_vector(7 downto 0);
    signal ram      : ram_type;
    signal data_reg : std_logic_vector(7 downto 0);
begin
    process (clk)
        variable address_index : integer range 0 to 255;
    begin
        if rising_edge(clk) then
            if enable = '1' then
                address_index := to_integer(unsigned(mar_addr_in));

                if write_enabled = '1' then
                    ram(address_index) <= data_in;
                else
                    data_reg <= ram(address_index);
                end if;
            end if;
        end if;
    end process;

    data_out <= data_reg;
end architecture rtl;
