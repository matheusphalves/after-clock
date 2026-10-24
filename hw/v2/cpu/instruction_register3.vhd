library ieee;
use ieee.std_logic_1164.all;

-- Registrador de instrução da CPU v2: opcode + operando de até 16 bits.
-- Os três bytes são carregados separadamente, à medida que são lidos da memória.
entity instruction_register3 is
    port (
        clk          : in  std_logic;
        reset        : in  std_logic; -- síncrono, ativo em '1'
        -- load_*: capturam instruction_data no registrador correspondente.
        load_opcode  : in  std_logic;
        load_imm_lo  : in  std_logic;
        load_imm_hi  : in  std_logic;
        instruction_data : in std_logic_vector(7 downto 0);
        -- opcode vai à unidade de controle; imm_lo é o imediato de 8 bits;
        -- imm16 = imm_hi & imm_lo é o endereço/destino de 16 bits.
        opcode       : out std_logic_vector(7 downto 0);
        imm_lo       : out std_logic_vector(7 downto 0);
        imm16        : out std_logic_vector(15 downto 0)
    );
end entity instruction_register3;

architecture rtl of instruction_register3 is
    signal opcode_reg : std_logic_vector(7 downto 0) := (others => '0');
    signal lo_reg     : std_logic_vector(7 downto 0) := (others => '0');
    signal hi_reg     : std_logic_vector(7 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                opcode_reg <= (others => '0');
                lo_reg     <= (others => '0');
                hi_reg     <= (others => '0');
            else
                if load_opcode = '1' then opcode_reg <= instruction_data; end if;
                if load_imm_lo = '1' then lo_reg     <= instruction_data; end if;
                if load_imm_hi = '1' then hi_reg     <= instruction_data; end if;
            end if;
        end if;
    end process;

    opcode <= opcode_reg;
    imm_lo <= lo_reg;
    imm16  <= hi_reg & lo_reg;
end architecture rtl;
