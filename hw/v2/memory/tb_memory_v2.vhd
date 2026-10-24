library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.rom_image_pkg.all;

-- Testa as memórias da CPU v2: decodificador, ROM 4 KB, RAM 8 KB e VRAM de dupla porta.
entity tb_memory_v2 is
end entity tb_memory_v2;

architecture simulation of tb_memory_v2 is
    constant CLK_PERIOD : time := 10 ns;
    signal clk : std_logic := '0';

    -- decodificador
    signal d_addr : std_logic_vector(15 downto 0) := (others => '0');
    signal d_rd, d_wr : std_logic := '0';
    signal rom_ce, ram_ce, vram_ce, io_sel : std_logic;
    -- ROM
    signal r_ce : std_logic := '0';
    signal r_addr : std_logic_vector(15 downto 0) := (others => '0');
    signal r_data : std_logic_vector(7 downto 0);
    -- RAM
    signal m_en, m_we : std_logic := '0';
    signal m_addr : std_logic_vector(15 downto 0) := (others => '0');
    signal m_din, m_dout : std_logic_vector(7 downto 0) := (others => '0');
    -- VRAM
    signal v_ce, v_we : std_logic := '0';
    signal v_addr, vb_addr : std_logic_vector(10 downto 0) := (others => '0');
    signal v_din, v_dout, vb_dout : std_logic_vector(7 downto 0) := (others => '0');
begin
    clk <= not clk after CLK_PERIOD / 2;

    u_dec : entity work.address_decoder_v2
        port map (mar_addr => d_addr, mem_read => d_rd, mem_write => d_wr,
                  rom_ce => rom_ce, ram_ce => ram_ce, vram_ce => vram_ce, io_sel => io_sel);
    u_rom : entity work.rom_4kx8
        port map (clk => clk, rom_ce => r_ce, mar_addr => r_addr, rom_data => r_data);
    u_ram : entity work.ram_8kx8
        port map (clk => clk, enable => m_en, write_enabled => m_we, mar_addr_in => m_addr,
                  data_in => m_din, data_out => m_dout);
    u_vram : entity work.vram_2kx8
        port map (clk => clk, a_ce => v_ce, a_we => v_we, a_addr => v_addr, a_din => v_din,
                  a_dout => v_dout, b_addr => vb_addr, b_dout => vb_dout);

    stimulus : process
        variable a : integer;
        variable er, em, ev, ei : std_logic;
        variable n : integer;
        variable seed : unsigned(15 downto 0);

        procedure tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;
    begin
        -- ---------------------------------------------------------- decodificador (exaustivo)
        for addr in 0 to 65535 loop
            a := addr;
            d_addr <= std_logic_vector(to_unsigned(addr, 16));
            for req in 0 to 3 loop
                d_rd <= '1' when (req mod 2) = 1 else '0';
                d_wr <= '1' when (req / 2) = 1 else '0';
                wait for 1 ns;
                er := '0'; em := '0'; ev := '0'; ei := '0';
                if a <= 16#0FFF# and req mod 2 = 1 then er := '1'; end if;
                if a >= 16#4000# and a <= 16#5FFF# and req /= 0 then em := '1'; end if;
                if a >= 16#8000# and a <= 16#87FF# and req /= 0 then ev := '1'; end if;
                if a >= 16#F000# and a <= 16#F007# and req /= 0 then ei := '1'; end if;
                assert rom_ce = er and ram_ce = em and vram_ce = ev and io_sel = ei
                    report "decodificador errado no endereco " & integer'image(a) & " req=" & integer'image(req)
                    severity failure;
            end loop;
        end loop;
        d_rd <= '0'; d_wr <= '0';

        -- ---------------------------------------------------------- ROM: confere os 4096 endereços
        r_ce <= '1';
        for addr in 0 to 4095 loop
            r_addr <= std_logic_vector(to_unsigned(addr, 16));
            tick;
            assert r_data = ROM_IMAGE(addr)
                report "ROM errada no endereco " & integer'image(addr) severity failure;
        end loop;
        -- bits altos do endereço são ignorados (decodificador já filtra)
        r_addr <= x"1000"; tick;
        assert r_data = ROM_IMAGE(0) report "ROM deveria ignorar bits altos" severity failure;
        -- latência de 1 ciclo e retenção sem ce
        r_addr <= x"0000"; tick;
        r_ce <= '0'; r_addr <= x"0001"; tick; tick;
        assert r_data = ROM_IMAGE(0) report "ROM mudou com rom_ce=0" severity failure;

        -- ---------------------------------------------------------- RAM
        m_en <= '1'; m_we <= '1';
        seed := x"ACE1";
        for i in 0 to 255 loop
            m_addr <= std_logic_vector(to_unsigned(16#4000# + i * 31, 16));
            m_din <= std_logic_vector(seed(7 downto 0));
            seed := seed(14 downto 0) & (seed(15) xor seed(13) xor seed(12) xor seed(10));
            tick;
        end loop;
        m_we <= '0';
        seed := x"ACE1";
        for i in 0 to 255 loop
            m_addr <= std_logic_vector(to_unsigned(16#4000# + i * 31, 16));
            tick;
            assert m_dout = std_logic_vector(seed(7 downto 0))
                report "RAM leu valor errado no indice " & integer'image(i) severity failure;
            seed := seed(14 downto 0) & (seed(15) xor seed(13) xor seed(12) xor seed(10));
        end loop;
        -- primeiro e último endereço da RAM
        m_we <= '1'; m_addr <= x"4000"; m_din <= x"11"; tick; m_addr <= x"5FFF"; m_din <= x"22"; tick; m_we <= '0';
        m_addr <= x"4000"; tick; assert m_dout = x"11" report "RAM 0x4000" severity failure;
        m_addr <= x"5FFF"; tick; assert m_dout = x"22" report "RAM 0x5FFF" severity failure;
        -- sem enable não grava nem lê
        m_en <= '0'; m_we <= '1'; m_addr <= x"4000"; m_din <= x"99"; tick; m_we <= '0'; tick;
        assert m_dout = x"22" report "RAM mudou a saida sem enable" severity failure;
        m_en <= '1'; m_addr <= x"4000"; tick;
        assert m_dout = x"11" report "RAM gravou sem enable" severity failure;
        m_en <= '0';

        -- ---------------------------------------------------------- VRAM
        -- estado inicial: espaços (0x20)
        vb_addr <= std_logic_vector(to_unsigned(100, 11)); tick; tick;
        assert vb_dout = x"20" report "VRAM deveria iniciar com espacos" severity failure;
        -- a CPU escreve; o vídeo lê
        v_ce <= '1'; v_we <= '1';
        for i in 0 to 39 loop
            v_addr <= std_logic_vector(to_unsigned(i, 11));
            v_din <= std_logic_vector(to_unsigned(65 + (i mod 26), 8));
            tick;
        end loop;
        v_we <= '0';
        for i in 0 to 39 loop
            vb_addr <= std_logic_vector(to_unsigned(i, 11));
            tick;
            assert vb_dout = std_logic_vector(to_unsigned(65 + (i mod 26), 8))
                report "porta B da VRAM leu errado na celula " & integer'image(i) severity failure;
        end loop;
        -- a CPU também consegue ler de volta
        v_addr <= std_logic_vector(to_unsigned(5, 11)); tick;
        assert v_dout = std_logic_vector(to_unsigned(65 + 5, 8)) report "porta A da VRAM" severity failure;
        -- escrita da CPU em uma célula enquanto o vídeo lê outra
        v_we <= '1'; v_addr <= std_logic_vector(to_unsigned(1000, 11)); v_din <= x"5A";
        vb_addr <= std_logic_vector(to_unsigned(3, 11)); tick; v_we <= '0';
        assert vb_dout = std_logic_vector(to_unsigned(65 + 3, 8)) report "leitura de video durante escrita" severity failure;
        vb_addr <= std_logic_vector(to_unsigned(1000, 11)); tick;
        assert vb_dout = x"5A" report "escrita em 1000 nao apareceu no video" severity failure;
        v_ce <= '0';

        report "Todos os testes das memorias v2 passaram" severity note;
        finish;
    end process;
end architecture simulation;
