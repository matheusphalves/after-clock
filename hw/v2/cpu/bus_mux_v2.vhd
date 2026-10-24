library ieee;
use ieee.std_logic_1164.all;
use work.bus_sel_v2_pkg.all;

-- Multiplexador do barramento de dados da CPU v2 (combinacional, sem tri-state).
-- Escolhe uma única fonte por vez; códigos em bus_sel_v2_pkg.
-- Qualquer código não definido (ou BUS_NONE) resulta em 0x00.
entity bus_mux_v2 is
    port (
        bus_sel : in  std_logic_vector(3 downto 0);
        pc_lo   : in  std_logic_vector(7 downto 0);
        pc_hi   : in  std_logic_vector(7 downto 0);
        a_value : in  std_logic_vector(7 downto 0);
        alu_res : in  std_logic_vector(7 downto 0);
        rom_data: in  std_logic_vector(7 downto 0);
        ram_data: in  std_logic_vector(7 downto 0);
        vram_data: in std_logic_vector(7 downto 0);
        io_rdata: in  std_logic_vector(7 downto 0);
        imm_lo  : in  std_logic_vector(7 downto 0);
        dbus    : out std_logic_vector(7 downto 0)
    );
end entity bus_mux_v2;

architecture rtl of bus_mux_v2 is
begin
    with bus_sel select
        dbus <= pc_lo     when BUS_PC_LO,
                pc_hi     when BUS_PC_HI,
                a_value   when BUS_A,
                alu_res   when BUS_ALU,
                rom_data  when BUS_ROM,
                ram_data  when BUS_RAM,
                vram_data when BUS_VRAM,
                io_rdata  when BUS_IO,
                imm_lo    when BUS_IMM_LO,
                x"00"     when others;
end architecture rtl;
