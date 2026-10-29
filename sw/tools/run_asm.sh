#!/usr/bin/env bash
# Monta um programa .asm e o roda na CPU v2 simulada (Questa), mostrando o que ele escreve na UART.
# Não altera hw/v2/memory/rom_image_pkg.vhd (a ROM do projeto): usa uma pasta temporária.
#
# Uso:  sw/tools/run_asm.sh programa.asm [-i arquivo_de_entrada] [-n max_ciclos] [-b ciclos_por_bit] [-g pausa_em_bits] [-l listagem.lst]
#   -i  arquivo cujas linhas são "digitadas" na UART (cada linha + Enter)
#   -n  limite de ciclos de clock (padrão 3.000.000)
#   -b  ciclos de clock por bit da UART (padrão 16; a placa real usa 5208 a 9600 baud ou 434 a 115200)
#   -g  pausa, em bits, entre os caracteres digitados (padrão 30; 0 = sem pausa)
#   -l  grava a listagem do montador (endereço, bytes e fonte lado a lado)
#   -t N   rastreia os N primeiros ciclos de clock (uma linha por ciclo: estado, PC, MAR, DBUS, registradores, flags)
#   -f M   com -t: começa o rastreio no ciclo M (padrão 1)
set -eu
QUESTA_BIN="${QUESTA_BIN:-$HOME/altera_lite/25.1std/questa_fse/bin}"
export PATH="$QUESTA_BIN:$PATH"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
[ $# -ge 1 ] || { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }
SRC="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"; shift
RXF=""; MAXC=3000000; CPB=16; GAP=30; LST=""; TRT=0; TRF=1
while getopts "i:n:b:g:l:t:f:" o; do
  case "$o" in
    i) RXF="$(cd "$(dirname "$OPTARG")" && pwd)/$(basename "$OPTARG")" ;;
    n) MAXC="$OPTARG" ;; b) CPB="$OPTARG" ;; g) GAP="$OPTARG" ;;
    l) LST="$(cd "$(dirname "$OPTARG")" && pwd)/$(basename "$OPTARG")" ;;
    t) TRT="$OPTARG" ;; f) TRF="$OPTARG" ;;
    *) exit 1 ;;
  esac
done
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT

ASMARGS=(--rom-pkg "$WORK/rom_image_pkg.vhd"); [ -n "$LST" ] && ASMARGS+=(--lst "$LST")
python3 "$ROOT/sw/tools/asm.py" "$SRC" "${ASMARGS[@]}"

H="$ROOT/hw"
FILES="v2/cpu/isa_v2_pkg.vhd v2/cpu/bus_sel_v2_pkg.vhd cpu/register_a.vhd cpu/register_b.vhd
 io/uart_tx.vhd io/uart_rx.vhd v2/cpu/program_counter16.vhd v2/cpu/memory_address_register16.vhd
 v2/cpu/instruction_register3.vhd v2/cpu/register_hl.vhd v2/cpu/stack_pointer.vhd v2/cpu/addr_mux.vhd
 v2/cpu/alu_v2.vhd v2/cpu/bus_mux_v2.vhd v2/cpu/control_unit_v2.vhd v2/cpu/step_control.vhd
 v2/memory/address_decoder_v2.vhd v2/memory/rom_4kx8.vhd v2/memory/ram_8kx8.vhd
 v2/memory/vram_2kx8.vhd v2/video/font_rom_8x8.vhd v2/video/video_text.vhd v2/io/ps2_rx.vhd
 v2/io/io_peripherals_v2.vhd v2/cpu_system_v2.vhd v2/tb_run_program.vhd"
cd "$WORK"
vlib work >/dev/null
# o pacote da ROM gerado vem antes de quem o usa (rom_4kx8)
( cd "$H" && vcom -work "$WORK/work" -2008 "$WORK/rom_image_pkg.vhd" $FILES ) >"$WORK/vcom.txt" 2>&1 || {
  echo "ERRO de compilacao:"; grep -E "Error" "$WORK/vcom.txt" | head; exit 1; }
GEN=(-GCPB="$CPB" -GMAX_CYCLES="$MAXC" -GRX_GAP="$GAP" -GTRACE_FROM="$TRF" -GTRACE_TO="$TRT")
[ -n "$RXF" ] && GEN+=(-GRX_FILE="$RXF")
vsim -c -work "$WORK/work" "${GEN[@]}" -do "run -all; quit -f" tb_run_program 2>&1 \
  | grep -E "^# (TX>|\[|ciclo|[0-9]+ +(> )?S_|\*\* (Error|Failure|Fatal))" | sed 's/^# //'
