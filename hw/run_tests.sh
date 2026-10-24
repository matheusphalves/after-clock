#!/usr/bin/env bash
# Regressão do hardware: compila e roda TODOS os testbenches (v1 e v2) no Questa.
# Uso:  hw/run_tests.sh            (todos)      hw/run_tests.sh v2   (só a v2)     hw/run_tests.sh v1
# Requer o Questa do Quartus Lite (ajuste QUESTA_BIN se estiver em outro lugar).
set -u
QUESTA_BIN="${QUESTA_BIN:-$HOME/altera_lite/25.1std/questa_fse/bin}"
export PATH="$QUESTA_BIN:$PATH"
cd "$(dirname "$0")"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
which="${1:-all}"

# (nome do testbench) — a ordem de compilação dos arquivos fica nas listas abaixo
V1_FILES="cpu/bus_sel_pkg.vhd cpu/isa_pkg.vhd cpu/program_counter.vhd cpu/memory_address_register.vhd
 cpu/instruction_register.vhd cpu/register_a.vhd cpu/register_b.vhd cpu/alu.vhd cpu/bus_mux.vhd
 cpu/control_unit.vhd memory/address_decoder.vhd memory/rom_128x8.vhd memory/ram_256x8.vhd
 io/uart_tx.vhd io/uart_rx.vhd io/io_peripherals.vhd cpu_system.vhd
 cpu/tb_program_counter.vhd cpu/tb_memory_address_register.vhd cpu/tb_alu.vhd cpu/tb_bus_mux.vhd
 memory/tb_address_decoder.vhd memory/tb_rom_128x8.vhd io/tb_uart.vhd io/tb_io_peripherals.vhd tb_cpu_system.vhd"
V1_TESTS="tb_program_counter tb_memory_address_register tb_alu tb_bus_mux tb_address_decoder tb_rom_128x8 tb_uart tb_io_peripherals tb_cpu_system"

V2_FILES="v2/cpu/isa_v2_pkg.vhd v2/cpu/bus_sel_v2_pkg.vhd cpu/register_a.vhd cpu/register_b.vhd
 io/uart_tx.vhd io/uart_rx.vhd v2/cpu/program_counter16.vhd v2/cpu/memory_address_register16.vhd
 v2/cpu/instruction_register3.vhd v2/cpu/register_hl.vhd v2/cpu/stack_pointer.vhd v2/cpu/addr_mux.vhd
 v2/cpu/alu_v2.vhd v2/cpu/bus_mux_v2.vhd v2/cpu/control_unit_v2.vhd v2/cpu/step_control.vhd
 v2/memory/rom_image_pkg.vhd v2/memory/address_decoder_v2.vhd v2/memory/rom_4kx8.vhd v2/memory/ram_8kx8.vhd
 v2/memory/vram_2kx8.vhd v2/video/font_rom_8x8.vhd v2/video/video_text.vhd v2/io/ps2_rx.vhd
 v2/io/io_peripherals_v2.vhd v2/cpu_system_v2.vhd
 v2/cpu/tb_datapath_v2.vhd v2/memory/tb_memory_v2.vhd v2/io/tb_ps2_rx.vhd v2/io/tb_io_v2.vhd
 v2/video/tb_video_text.vhd v2/tb_cpu_system_v2.vhd after_clock_hw_top.vhd tb_top.vhd"
V2_TESTS="tb_datapath_v2 tb_memory_v2 tb_ps2_rx tb_io_v2 tb_video_text tb_cpu_system_v2 tb_top"

fail=0
run_suite() {
  local name="$1" files="$2" tests="$3"
  echo "=== $name"
  rm -rf "$WORK/work" && (cd "$WORK" && vlib work >/dev/null)
  if ! vcom -work "$WORK/work" -2008 $files 2>"$WORK/err.txt" >"$WORK/out.txt"; then
    echo "ERRO de compilação:"; grep -E "Error" "$WORK/out.txt" | head; fail=1; return
  fi
  for t in $tests; do
    out="$(cd "$WORK" && vsim -c -work "$WORK/work" -do "run -all; quit -f" "$t" 2>&1)"   # roda no diretório temporário (o vsim cria "transcript")
    if echo "$out" | grep -qE "Failure|Fatal|Error:"; then
      printf "  FALHOU  %-28s %s\n" "$t" "$(echo "$out" | grep -E 'Failure|Fatal|Error:' | head -1 | sed 's/# \*\* //' | cut -c1-90)"
      fail=1
    elif echo "$out" | grep -qE "passaram|passou"; then
      printf "  ok      %s\n" "$t"
    else
      printf "  ???     %-28s (sem mensagem de sucesso)\n" "$t"; fail=1
    fi
  done
}

[ "$which" = "all" ] || [ "$which" = "v1" ] && run_suite "CPU v1 (8 bits, plano B)" "$V1_FILES" "$V1_TESTS"
[ "$which" = "all" ] || [ "$which" = "v2" ] && run_suite "CPU v2 (endereços de 16 bits)" "$V2_FILES" "$V2_TESTS"

echo
if [ "$fail" = 0 ]; then echo "TODOS OS TESTES PASSARAM"; else echo "HÁ FALHAS"; fi
exit "$fail"
