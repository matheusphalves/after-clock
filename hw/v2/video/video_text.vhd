library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Gerador de vídeo VGA em modo texto: 40x30 caracteres, cada um uma célula de 16x16 pixels
-- (fonte 8x8 ampliada 2x), numa tela de 640x480 a 60 Hz.
--
-- Clock de pixel de 25 MHz gerado por clock-enable a partir do clock de 50 MHz (um único
-- domínio de clock). Cada pixel ocupa 2 ciclos de clk.
-- Temporização (em pixels): linha 800 = 640 visíveis + 16 + 96 (sync) + 48; quadro 525 = 480 + 10 + 2 (sync) + 33.
-- hsync e vsync têm polaridade negativa. Cores: 1 bit por canal (rgb = {R, G, B}), por texto
-- usa fg para os pontos acesos da fonte e bg para os demais.
--
-- Pipeline: o endereço da VRAM sai dos contadores (x, y); o caractere volta 1 clk depois, vira
-- endereço da fonte, que devolve a linha do glifo mais 1 clk depois. Por isso a saída usa os
-- contadores atrasados de um pixel (x_d, y_d), e as três saídas são registradas juntas.
entity video_text is
    port (
        clk       : in  std_logic;
        reset     : in  std_logic;
        fg        : in  std_logic_vector(2 downto 0);
        bg        : in  std_logic_vector(2 downto 0);
        -- interface com a VRAM (porta B)
        vram_addr : out std_logic_vector(10 downto 0);
        vram_data : in  std_logic_vector(7 downto 0);
        -- saídas VGA
        hsync     : out std_logic;
        vsync     : out std_logic;
        rgb       : out std_logic_vector(2 downto 0);
        vblank    : out std_logic -- '1' nas linhas fora da área visível (para sincronizar o software)
    );
end entity video_text;

architecture rtl of video_text is
    constant H_VISIBLE : natural := 640;
    constant H_TOTAL   : natural := 800;
    constant H_SYNC_START : natural := 656;
    constant H_SYNC_END   : natural := 751;
    constant V_VISIBLE : natural := 480;
    constant V_TOTAL   : natural := 525;
    constant V_SYNC_START : natural := 490;
    constant V_SYNC_END   : natural := 491;

    signal phase  : std_logic := '0';
    signal x, x_d : unsigned(9 downto 0) := (others => '0');
    signal y, y_d : unsigned(9 downto 0) := (others => '0');

    signal col, row : unsigned(10 downto 0);
    signal font_addr : std_logic_vector(10 downto 0);
    signal font_data : std_logic_vector(7 downto 0);

    signal hs_reg, vs_reg, vb_reg : std_logic := '1';
    signal rgb_reg : std_logic_vector(2 downto 0) := (others => '0');
begin
    ---------------------------------------------------------------- contadores de varredura
    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                phase <= '0';
                x <= (others => '0'); y <= (others => '0');
                x_d <= (others => '0'); y_d <= (others => '0');
            else
                phase <= not phase;
                if phase = '1' then                      -- um pixel a cada 2 ciclos
                    x_d <= x;
                    y_d <= y;
                    if x = H_TOTAL - 1 then
                        x <= (others => '0');
                        if y = V_TOTAL - 1 then
                            y <= (others => '0');
                        else
                            y <= y + 1;
                        end if;
                    else
                        x <= x + 1;
                    end if;
                end if;
            end if;
        end if;
    end process;

    ---------------------------------------------------------------- endereços
    -- célula = linha*40 + coluna, com linha = y/16 e coluna = x/16
    col <= resize(x(9 downto 4), 11);
    row <= resize(y(8 downto 4), 11);
    vram_addr <= std_logic_vector(shift_left(row, 5) + shift_left(row, 3) + col);

    -- o caractere vem da VRAM (1 ciclo depois); a linha do glifo é y(3:1)
    font_addr <= vram_data & std_logic_vector(y(3 downto 1));

    u_font : entity work.font_rom_8x8
        port map (clk => clk, addr => font_addr, data => font_data);

    ---------------------------------------------------------------- saídas (alinhadas pelo atraso x_d/y_d)
    process (clk)
        variable bit_on : std_logic;
        variable visible : boolean;
    begin
        if rising_edge(clk) then
            visible := (x_d < H_VISIBLE) and (y_d < V_VISIBLE);
            bit_on := font_data(7 - to_integer(x_d(3 downto 1)));
            if visible then
                if bit_on = '1' then rgb_reg <= fg; else rgb_reg <= bg; end if;
            else
                rgb_reg <= (others => '0');
            end if;

            if x_d >= H_SYNC_START and x_d <= H_SYNC_END then hs_reg <= '0'; else hs_reg <= '1'; end if;
            if y_d >= V_SYNC_START and y_d <= V_SYNC_END then vs_reg <= '0'; else vs_reg <= '1'; end if;
            if y_d >= V_VISIBLE then vb_reg <= '1'; else vb_reg <= '0'; end if;
        end if;
    end process;

    hsync  <= hs_reg;
    vsync  <= vs_reg;
    rgb    <= rgb_reg;
    vblank <= vb_reg;
end architecture rtl;
