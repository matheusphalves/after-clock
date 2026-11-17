#!/usr/bin/env bash
# Teste automático da prévia do monitor: monta, roda a sessão de teste na CPU simulada e confere a saída.
# Uso: sw/boot/test_monitor.sh        (retorna 0 se tudo passou)
set -u
cd "$(dirname "$0")/../.."
OUT="$(sw/tools/run_asm.sh sw/boot/monitor.asm -i sw/boot/sessao_teste.txt -d 40000 -L 60000 -n 3000000 2>&1)"
falhas=0
confere() {   # confere "descrição" "texto esperado"
  if printf '%s\n' "$OUT" | grep -qF -- "$2"; then printf '  ok      %s\n' "$1"
  else printf '  FALHOU  %s   (esperava: %s)\n' "$1" "$2"; falhas=$((falhas+1)); fi
}
confere "banner"                              "After Clock v2 - monitor (previa)"
confere "prompt"                              "TX> > L 4000"
confere "L: linhas ecoadas com o prompt ':'"  "TX> : 83 0F 40 98 16 00 40 2A 98 19 00 98 1C 00 09 4F"
confere "L: soma correta aceita"              "TX> OK"
confere "D: bytes carregados na RAM"          "4000: 83 0F 40 98 16 00 40 2A 98 19 00 98 1C 00 09 4F"
confere "G: programa executou e usou a tabela" "Ola do programa carregado na RAM! valor = 2A"
confere "L: soma errada recusada"             "ERRO: soma calculada = 06"
confere "M: hexadecimal invalido"             "Valor hexadecimal invalido."
confere "G sem endereco"                      "Falta o endereco."
if printf '%s\n' "$OUT" | grep -q "<0x"; then
  # <0xXX> = byte indefinido: só é esperado no D de posições nunca escritas, não nesta sessão
  printf '  FALHOU  a saida contem bytes nao imprimiveis\n'; falhas=$((falhas+1))
fi
if [ "$falhas" = 0 ]; then echo "PREVIA DO MONITOR: OK"; else echo "PREVIA DO MONITOR: $falhas falha(s)"; fi
exit "$falhas"
