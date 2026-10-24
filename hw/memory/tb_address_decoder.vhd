library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity tb_address_decoder is
end entity tb_address_decoder;

architecture simulation of tb_address_decoder is
    signal mar_addr  : std_logic_vector(7 downto 0) := (others => '0');
    signal mem_read  : std_logic := '0';
    signal mem_write : std_logic := '0';
    signal rom_ce    : std_logic;
    signal ram_ce    : std_logic;
    signal io_sel    : std_logic;
begin
    dut : entity work.address_decoder
        port map (
            mar_addr  => mar_addr,
            mem_read  => mem_read,
            mem_write => mem_write,
            rom_ce    => rom_ce,
            ram_ce    => ram_ce,
            io_sel    => io_sel
        );

    stimulus : process
        variable a        : integer;
        variable exp_rom  : std_logic;
        variable exp_ram  : std_logic;
        variable exp_io   : std_logic;
        variable count    : integer;
    begin
        -- Varredura exaustiva: 256 endereços x 4 combinações de requisição.
        -- O resultado esperado é calculado de forma independente do DUT.
        for addr in 0 to 255 loop
            for req in 0 to 3 loop
                a := addr;
                mar_addr  <= std_logic_vector(to_unsigned(addr, 8));
                mem_read  <= '1' when (req mod 2) = 1 else '0';
                mem_write <= '1' when (req / 2) = 1 else '0';
                wait for 1 ns;

                exp_rom := '0';
                exp_ram := '0';
                exp_io  := '0';
                if a <= 127 and req mod 2 = 1 then
                    exp_rom := '1';          -- ROM: só leitura
                elsif a >= 128 and a <= 223 and req /= 0 then
                    exp_ram := '1';          -- RAM: leitura ou escrita
                elsif a >= 224 and a <= 227 and req /= 0 then
                    exp_io := '1';           -- E/S: leitura ou escrita
                end if;

                assert rom_ce = exp_rom
                    report "rom_ce incorreto no endereco " & integer'image(a) &
                           " req=" & integer'image(req)
                    severity failure;
                assert ram_ce = exp_ram
                    report "ram_ce incorreto no endereco " & integer'image(a) &
                           " req=" & integer'image(req)
                    severity failure;
                assert io_sel = exp_io
                    report "io_sel incorreto no endereco " & integer'image(a) &
                           " req=" & integer'image(req)
                    severity failure;

                -- Nunca mais de um alvo selecionado ao mesmo tempo.
                count := 0;
                if rom_ce = '1' then count := count + 1; end if;
                if ram_ce = '1' then count := count + 1; end if;
                if io_sel = '1' then count := count + 1; end if;
                assert count <= 1
                    report "mais de um alvo selecionado no endereco " & integer'image(a)
                    severity failure;
            end loop;
        end loop;

        -- Casos de fronteira explícitos, para documentar o mapa.
        mem_read <= '1'; mem_write <= '0';
        mar_addr <= x"7F"; wait for 1 ns;
        assert rom_ce = '1' and ram_ce = '0' report "0x7F deve ser ROM" severity failure;
        mar_addr <= x"80"; wait for 1 ns;
        assert rom_ce = '0' and ram_ce = '1' report "0x80 deve ser RAM" severity failure;
        mar_addr <= x"DF"; wait for 1 ns;
        assert ram_ce = '1' and io_sel = '0' report "0xDF deve ser RAM" severity failure;
        mar_addr <= x"E0"; wait for 1 ns;
        assert ram_ce = '0' and io_sel = '1' report "0xE0 deve ser E/S" severity failure;
        mar_addr <= x"E3"; wait for 1 ns;
        assert io_sel = '1' report "0xE3 deve ser E/S" severity failure;
        mar_addr <= x"E4"; wait for 1 ns;
        assert rom_ce = '0' and ram_ce = '0' and io_sel = '0'
            report "0xE4 e reservado e nao deve selecionar alvo" severity failure;

        -- Escrita em ROM não ativa a ROM (nem outro alvo).
        mem_read <= '0'; mem_write <= '1';
        mar_addr <= x"10"; wait for 1 ns;
        assert rom_ce = '0' and ram_ce = '0' and io_sel = '0'
            report "escrita em ROM nao deveria ativar alvo" severity failure;

        report "Todos os testes de address_decoder passaram" severity note;
        finish;
    end process;
end architecture simulation;
