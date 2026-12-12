#!/usr/bin/env bash
# Simula o computador do kit (CPU + programa de bring-up de TESTE) no Questa, em pasta temporária.
# Uso: hw/kit/run_sim.sh      (leva uns 1 a 2 minutos: a simulação faz uns 50 mil ciclos de clock por segundo)
set -u
export PATH="${QUESTA_BIN:-$HOME/altera_lite/25.1std/questa_fse/bin}:$PATH"
cd "$(dirname "$0")/.."
ROOT="$(pwd)/.."
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
python3 "$ROOT/sw/tools/asm.py" "$ROOT/sw/boot/bringup_cpu_test.asm" --rom-pkg "$W/rom_image_pkg.vhd" >/dev/null || exit 1
( cd "$W" && vlib work >/dev/null )
FILES="v2/cpu/isa_v2_pkg.vhd v2/cpu/bus_sel_v2_pkg.vhd cpu/register_a.vhd cpu/register_b.vhd io/uart_tx.vhd io/uart_rx.vhd
 v2/cpu/program_counter16.vhd v2/cpu/memory_address_register16.vhd v2/cpu/instruction_register3.vhd v2/cpu/register_hl.vhd
 v2/cpu/stack_pointer.vhd v2/cpu/addr_mux.vhd v2/cpu/alu_v2.vhd v2/cpu/bus_mux_v2.vhd v2/cpu/control_unit_v2.vhd
 v2/cpu/step_control.vhd v2/memory/address_decoder_v2.vhd v2/memory/rom_4kx8.vhd v2/memory/ram_8kx8.vhd v2/memory/vram_2kx8.vhd
 v2/video/font_rom_8x8.vhd v2/video/video_text.vhd v2/io/ps2_rx.vhd v2/io/io_peripherals_v2.vhd v2/cpu_system_v2.vhd
 kit/after_clock_kit_top.vhd kit/tb_kit.vhd"
vcom -work "$W/work" -2008 "$W/rom_image_pkg.vhd" $FILES >"$W/o.txt" 2>&1 || { grep -E "Error" "$W/o.txt" | head; exit 1; }
cd "$W" && out="$(vsim -c -work "$W/work" -do "run -all; quit -f" tb_kit 2>&1)"
echo "$out" | grep -E "Note: (autoteste|melodia|piano|kit|painel)" | sed 's/^# \*\* Note: //'
if echo "$out" | grep -qE "Failure|Fatal|Error:"; then echo "$out" | grep -E "Failure|Fatal|Error:" | head -3; echo "KIT: FALHOU"; exit 1
elif echo "$out" | grep -q "kit: 5 notas"; then echo "KIT: OK"
else echo "sem mensagem de sucesso"; exit 1; fi
