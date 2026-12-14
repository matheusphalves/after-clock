#!/usr/bin/env bash
# Teste básico do After Quest: carrega o jogo e verifica Q retornando ao SO.
set -u
cd "$(dirname "$0")/../../.."
ROM="$(mktemp --suffix=.vhd)"
HEX="$(mktemp --suffix=.hex)"
SESSION="$(mktemp)"
trap 'rm -f "$ROM" "$HEX" "$SESSION"' EXIT
python3 sw/tools/build_sistema.py --rom-pkg "$ROM" >/dev/null
python3 sw/tools/asm.py sw/games/after_quest/after_quest.asm --hex "$HEX" >/dev/null
{ echo 'L 4000'; python3 sw/tools/hex2load.py "$HEX" --linha 16 2>/dev/null; echo 'G 4000'; } >"$SESSION"
OUT="$(sw/tools/run_asm.sh - -R "$ROM" -i "$SESSION" -w -d 2000000 -L 60000 -g 20 -k q -D 200000 -K 40000 -n 25000000 2>&1)"
if printf '%s\n' "$OUT" | grep -qF 'After Quest encerrado.'; then
  echo 'AFTER QUEST: OK (Q retornou ao SO)'
  exit 0
fi
echo 'AFTER QUEST: falha no retorno ao SO'
exit 1
