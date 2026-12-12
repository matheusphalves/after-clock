#!/usr/bin/env bash
# Simula o teste de placa no Questa (pasta temporária; não deixa arquivos).  Uso: hw/bringup/run_sim.sh
set -u
export PATH="${QUESTA_BIN:-$HOME/altera_lite/25.1std/questa_fse/bin}:$PATH"
cd "$(dirname "$0")"
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
( cd "$W" && vlib work >/dev/null )
vcom -work "$W/work" -2008 ../io/uart_tx.vhd ../io/uart_rx.vhd board_test.vhd tb_board_test.vhd >"$W/o.txt" 2>&1 || { grep -E "Error" "$W/o.txt" | head; exit 1; }
cd "$W" && out="$(vsim -c -work "$W/work" -do "run -all; quit -f" tb_board_test 2>&1)"
if echo "$out" | grep -qE "Failure|Fatal|Error:"; then echo "$out" | grep -E "Failure|Fatal|Error:" | head -3; echo "TESTE DE PLACA: FALHOU"; exit 1
elif echo "$out" | grep -q "passaram"; then echo "$out" | grep "passaram" | sed 's/^# \*\* Note: //'; echo "TESTE DE PLACA: OK"
else echo "sem mensagem de sucesso"; exit 1; fi
