library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity tb_rom_128x8 is
end entity tb_rom_128x8;

architecture simulation of tb_rom_128x8 is
    constant CLK_PERIOD : time := 10 ns;

    signal clk      : std_logic := '0';
    signal rom_ce   : std_logic := '0';
    signal mar_addr : std_logic_vector(7 downto 0) := (others => '0');
    signal rom_data : std_logic_vector(7 downto 0);
begin
    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.rom_128x8
        port map (
            clk      => clk,
            rom_ce   => rom_ce,
            mar_addr => mar_addr,
            rom_data => rom_data
        );

    stimulus : process
        procedure read_addr(addr : integer; expected : std_logic_vector(7 downto 0);
                            name : string) is
        begin
            mar_addr <= std_logic_vector(to_unsigned(addr, 8));
            rom_ce   <= '1';
            wait until rising_edge(clk);
            wait for 1 ns; -- latência de 1 ciclo: dado disponível após a borda
            assert rom_data = expected
                report "ROM errada em " & name
                severity failure;
        end procedure;
    begin
        -- Autoteste: primeiras instruções e o fim do programa.
        read_addr(0,  x"10", "0x00 (LDI A)");
        read_addr(1,  x"05", "0x01 (imediato 5)");
        read_addr(2,  x"11", "0x02 (LDI B)");
        read_addr(3,  x"03", "0x03 (imediato 3)");
        read_addr(4,  x"20", "0x04 (ADD)");
        read_addr(6,  x"13", "0x06 (STA)");
        read_addr(7,  x"C0", "0x07 (endereco 0xC0)");
        read_addr(16#76#, x"01", "0x76 (HLT do rotulo fail)");
        read_addr(16#7C#, x"01", "0x7C (HLT final)");

        -- Posições depois do programa valem NOP (0x00), inclusive o último endereço.
        read_addr(16#7E#, x"00", "0x7E (NOP)");
        read_addr(127,    x"00", "0x7F (NOP)");

        -- Latência: o dado só muda na borda seguinte, não combinacionalmente.
        rom_ce   <= '1';
        mar_addr <= x"00";
        wait until rising_edge(clk);
        wait for 1 ns;
        mar_addr <= x"04";
        wait for 1 ns;
        assert rom_data = x"10"
            report "ROM nao deveria ser combinacional" severity failure;
        wait until rising_edge(clk);
        wait for 1 ns;
        assert rom_data = x"20"
            report "ROM nao atualizou na borda seguinte" severity failure;

        -- Sem rom_ce, a saída mantém o último valor lido.
        rom_ce   <= '0';
        mar_addr <= x"00";
        wait until rising_edge(clk);
        wait for 1 ns;
        assert rom_data = x"20"
            report "ROM mudou com rom_ce desativado" severity failure;

        -- Só os 7 bits baixos do endereço contam (0x80 + n repete n).
        read_addr(16#84#, x"20", "0x84 (aliasing de 0x04, 7 bits)");

        report "Todos os testes de rom_128x8 passaram" severity note;
        finish;
    end process;
end architecture simulation;
