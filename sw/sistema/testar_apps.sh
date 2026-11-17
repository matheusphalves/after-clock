#!/usr/bin/env bash
# Testa a biblioteca residente: lista, copia CALC, executa, copia OLA_SO e rejeita índice inválido.
set -u
cd "$(dirname "$0")/../.."
ROM="$(mktemp --suffix=.vhd)"
trap 'rm -f "$ROM" /tmp/after_clock_apps_session.txt' EXIT
python3 sw/tools/build_sistema.py --rom-pkg "$ROM" >/dev/null || { echo "ERRO na montagem"; exit 1; }
cat >/tmp/after_clock_apps_session.txt <<'EOF'
P
R 1
0A+03
R 0
R 2
EOF
OUT="$(sw/tools/run_asm.sh - -R "$ROM" -i /tmp/after_clock_apps_session.txt -w -d 2000000 -L 60000 -g 20 -n 10000000 2>&1)"
falhas=0
confere() {
  if printf '%s\n' "$OUT" | grep -qF -- "$2"; then printf '  ok      %s\n' "$1"
  else printf '  FALHOU  %s   (esperava: %s)\n' "$1" "$2"; falhas=$((falhas+1)); fi
}
confere "P: título"                 "Aplicativos na ROM:"
confere "P: OLA_SO"                 "00: OLA_SO"
confere "P: CALC"                   "01: CALC"
confere "R 1: calculadora"           "Calculadora hexadecimal"
confere "CALC: 0A+03"              "0A+03 = 0D"
confere "R 0: OLA_SO"              "Ola do programa carregado na RAM! valor = 2A"
confere "R inválido"               "Indice de aplicativo invalido."
if printf '%s\n' "$OUT" | grep -qE "ERRO: RAM|ERRO: a soma|FALHOU|Error|Failure"; then
  printf '  FALHOU  boot/simulacao acusou erro\n'; falhas=$((falhas+1))
fi
if [ "$falhas" = 0 ]; then echo "APPS: OK"; else echo "APPS: $falhas falha(s)"; fi
exit "$falhas"
