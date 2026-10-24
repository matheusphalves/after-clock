library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

-- Testa o gerador de vídeo em modo texto comparando a saída pixel a pixel, durante dois
-- quadros completos, com uma imagem esperada calculada de forma independente (glifos
-- escritos aqui no formato original da fonte, bit 0 = pixel da esquerda).
-- Também confere hsync, vsync e vblank em todos os pixels (largura de pulso e período).
entity tb_video_text is
end entity tb_video_text;

architecture simulation of tb_video_text is
    constant CLK_PERIOD : time := 20 ns;
    signal clk : std_logic := '0';
    signal reset : std_logic := '1';
    signal fg : std_logic_vector(2 downto 0) := "010"; -- verde
    signal bg : std_logic_vector(2 downto 0) := "000"; -- preto
    signal vram_addr : std_logic_vector(10 downto 0);
    signal vram_data : std_logic_vector(7 downto 0);
    signal hsync, vsync, vblank : std_logic;
    signal rgb : std_logic_vector(2 downto 0);
    -- porta A da VRAM (CPU)
    signal a_ce, a_we : std_logic := '0';
    signal a_addr : std_logic_vector(10 downto 0) := (others => '0');
    signal a_din, a_dout : std_logic_vector(7 downto 0) := (others => '0');

    type glyph_t is array (0 to 7) of std_logic_vector(7 downto 0);
    -- glifos no formato do arquivo original: bit 0 = pixel mais à esquerda
    constant G_A : glyph_t := (x"0C", x"1E", x"33", x"33", x"3F", x"33", x"33", x"00");
    constant G_B : glyph_t := (x"3F", x"66", x"66", x"3E", x"66", x"66", x"3F", x"00");
    constant G_Z : glyph_t := (x"7F", x"63", x"31", x"18", x"4C", x"66", x"7F", x"00");

    type chars_t is array (0 to 1199) of std_logic_vector(7 downto 0);

    -- pixel esperado de uma célula: linha 0..7, coluna 0..7 do glifo de 8x8
    function glyph_pixel(ch : std_logic_vector(7 downto 0); r, c : natural) return std_logic is
    begin
        case ch is
            when x"20" => return '0';
            when x"41" => return G_A(r)(c);
            when x"42" => return G_B(r)(c);
            when x"5A" => return G_Z(r)(c);
            when x"80" => return '1';
            when x"81" => if ((r + c) mod 2) = 0 then return '1'; else return '0'; end if;
            when x"86" =>
                if r = 1 or r = 6 then
                    if c >= 2 and c <= 5 then return '1'; else return '0'; end if;
                elsif r >= 2 and r <= 5 then
                    if c >= 1 and c <= 6 then return '1'; else return '0'; end if;
                else
                    return '0';
                end if;
            when others =>
                assert false report "caractere sem modelo no testbench: 0x" & to_hstring(ch) severity failure;
                return '0';
        end case;
    end function;
begin
    clk <= not clk after CLK_PERIOD / 2;

    u_vram : entity work.vram_2kx8
        port map (clk => clk, a_ce => a_ce, a_we => a_we, a_addr => a_addr, a_din => a_din,
                  a_dout => a_dout, b_addr => vram_addr, b_dout => vram_data);
    dut : entity work.video_text
        port map (clk => clk, reset => reset, fg => fg, bg => bg, vram_addr => vram_addr,
                  vram_data => vram_data, hsync => hsync, vsync => vsync, rgb => rgb, vblank => vblank);

    monitor : process
        variable chars : chars_t := (others => x"20");
        variable x, y : natural := 0;          -- posição do pixel que está na saída
        variable phase : natural := 0;
        variable synced : boolean := false;
        variable prev_hs, prev_vs : std_logic := '1';
        variable vs_fell : boolean := false;
        variable stage : natural := 0;         -- 0 = ainda sem sync; 1 = quadro A; 2 = quadro B
        variable frame_px : natural := 0;
        variable exp_rgb : std_logic_vector(2 downto 0);
        variable exp_hs, exp_vs, exp_vb : std_logic;
        variable cell : natural;
        variable checked_pixels : natural := 0;
        variable lit_pixels : natural := 0;
        variable visible_seen : boolean := false;

        -- Avança a posição do monitor em n ciclos de clock (meios pixels).
        procedure advance(n : natural) is
        begin
            for i in 1 to n loop
                phase := phase + 1;
                if phase = 2 then
                    phase := 0;
                    if x = 799 then
                        x := 0;
                        if y = 524 then y := 0; else y := y + 1; end if;
                    else
                        x := x + 1;
                    end if;
                end if;
            end loop;
        end procedure;

        -- Escreve uma célula na VRAM (consome 1 ciclo de clock) e atualiza a imagem esperada.
        procedure write_cell(col, row : natural; ch : std_logic_vector(7 downto 0)) is
        begin
            chars(row * 40 + col) := ch;
            a_ce <= '1'; a_we <= '1';
            a_addr <= std_logic_vector(to_unsigned(row * 40 + col, 11));
            a_din <= ch;
            wait until rising_edge(clk);
            wait for 1 ns;
            a_ce <= '0'; a_we <= '0';
            advance(1);
        end procedure;
    begin
        reset <= '1';
        for i in 1 to 4 loop wait until rising_edge(clk); end loop;
        wait for 1 ns;
        reset <= '0';

        while stage < 3 loop
            wait until rising_edge(clk);
            wait for 1 ns;

            if not synced then
                -- sincroniza no primeiro hsync depois do vsync: pixel 656 da linha 490
                if vsync = '0' and prev_vs = '1' then vs_fell := true; end if;
                if vs_fell and hsync = '0' and prev_hs = '1' then
                    synced := true; x := 656; y := 490; phase := 1; -- próxima amostra: 2º ciclo do pixel 656
                    stage := 1;
                    -- estamos na área de blanking vertical: monta a tela do quadro A
                    write_cell(0, 0, x"41");        -- 'A' no canto superior esquerdo
                    write_cell(1, 0, x"80");        -- bloco cheio
                    write_cell(39, 0, x"81");       -- sombra no canto superior direito
                    write_cell(0, 29, x"86");       -- comida no canto inferior esquerdo
                    write_cell(39, 29, x"5A");      -- 'Z' no canto inferior direito
                    write_cell(20, 15, x"41");      -- 'A' no meio
                end if;
                prev_hs := hsync; prev_vs := vsync;
            else
                -- compara a saída com o esperado para o pixel (x, y)
                if x >= 640 or y >= 480 then
                    exp_rgb := "000";
                else
                    cell := (y / 16) * 40 + (x / 16);
                    if glyph_pixel(chars(cell), (y mod 16) / 2, (x mod 16) / 2) = '1' then
                        exp_rgb := fg; lit_pixels := lit_pixels + 1;
                    else
                        exp_rgb := bg;
                    end if;
                end if;
                if x >= 656 and x <= 751 then exp_hs := '0'; else exp_hs := '1'; end if;
                if y >= 490 and y <= 491 then exp_vs := '0'; else exp_vs := '1'; end if;
                if y >= 480 then exp_vb := '1'; else exp_vb := '0'; end if;

                assert rgb = exp_rgb
                    report "rgb errado em x=" & integer'image(x) & " y=" & integer'image(y) &
                           ": obtido " & to_string(rgb) & ", esperado " & to_string(exp_rgb)
                    severity failure;
                assert hsync = exp_hs report "hsync errado em x=" & integer'image(x) & " y=" & integer'image(y) severity failure;
                assert vsync = exp_vs report "vsync errado em x=" & integer'image(x) & " y=" & integer'image(y) severity failure;
                assert vblank = exp_vb report "vblank errado em y=" & integer'image(y) severity failure;
                checked_pixels := checked_pixels + 1;

                -- avança para o próximo meio pixel
                advance(1);

                if y = 100 then visible_seen := true; end if;

                -- no blanking vertical do quadro A, troca cores e uma célula para o quadro B
                if stage = 1 and visible_seen and y = 500 and phase = 0 and x = 0 then
                    assert lit_pixels > 1000 report "quadro A quase sem pixels acesos" severity failure;
                    fg <= "101"; bg <= "001";
                    write_cell(0, 0, x"20");        -- apaga o 'A' do canto
                    write_cell(2, 1, x"42");        -- escreve um 'B'
                    lit_pixels := 0;
                    visible_seen := false;
                    stage := 2;
                end if;
                -- fim do quadro B: voltou ao blanking depois de varrer a área visível
                if stage = 2 and visible_seen and y = 500 and x = 8 then
                    stage := 3;
                end if;
            end if;
        end loop;

        assert checked_pixels > 1_500_000 report "poucos pixels conferidos: " & integer'image(checked_pixels) severity failure;
        report "Todos os testes de video_text passaram (" & integer'image(checked_pixels) & " amostras conferidas)" severity note;
        finish;
    end process;
end architecture simulation;
