#!/usr/bin/env bash
# Teste automático do SISTEMA: monta BIOS + bootloader + SO, liga a CPU simulada do zero e confere:
#   o boot (teste de RAM, cópia do SO, soma), o prompt do SO, e os comandos L, D, G, M com um programa de usuário.
# Uso: sw/sistema/testar.sh        (retorna 0 se tudo passou; leva uns 2 minutos)
set -u
cd "$(dirname "$0")/../.."
ROM="$(mktemp --suffix=.vhd)"; trap 'rm -f "$ROM"' EXIT
python3 sw/tools/build_sistema.py --rom-pkg "$ROM" >/dev/null || { echo "ERRO na montagem do sistema"; exit 1; }
# a sessão digitada: usa o programa de usuário de exemplo (sw/examples/ola_so.asm), que chama a BIOS
python3 sw/tools/asm.py sw/examples/ola_so.asm --hex /tmp/ola_so_t.hex >/dev/null
SESSAO="$(mktemp)"
{ echo "L 4000"; python3 sw/tools/hex2load.py /tmp/ola_so_t.hex 2>/dev/null; echo "D 4000"; echo "G 4000"
  echo "L 4100"; echo "01 02 03"; echo ".FF"; echo "M 4200 12 ZZ"; echo "G"; } > "$SESSAO"
OUT="$(sw/tools/run_asm.sh - -R "$ROM" -i "$SESSAO" -d 2000000 -g 20 -w -L 60000 -n 7000000 2>&1)"
rm -f "$SESSAO"
falhas=0
confere() {
  if printf '%s\n' "$OUT" | grep -qF -- "$2"; then printf '  ok      %s\n' "$1"
  else printf '  FALHOU  %s   (esperava: %s)\n' "$1" "$2"; falhas=$((falhas+1)); fi
}
confere "bootloader: banner"                 "After Clock v2 - bootloader"
confere "bootloader: teste de RAM"           "Testando a RAM... ok"
confere "bootloader: SO copiado e soma ok"   "Carregando o SO (ROM -> RAM)... ok"
confere "bootloader: entrega o controle"     "Iniciando o SO."
confere "SO: banner (veio da RAM)"           "After Clock v2 - SO (monitor)"
confere "SO: prompt"                         "TX> > L 4000"
confere "L: carrega o programa do usuario"   "OK"
confere "D: bytes carregados na RAM"         "4000: 83 0F 40 98 16 00 40 2A"
confere "G: o programa usa a BIOS"           "Ola do programa carregado na RAM! valor = 2A"
confere "L: soma errada recusada"            "ERRO: soma calculada = 06"
confere "M: hexadecimal invalido"            "Valor hexadecimal invalido."
confere "G sem endereco"                     "Falta o endereco."
if printf '%s\n' "$OUT" | grep -q "ERRO: RAM\|ERRO: a soma do SO"; then printf '  FALHOU  o bootloader acusou erro\n'; falhas=$((falhas+1)); fi
if [ "$falhas" = 0 ]; then echo "SISTEMA: OK"; else echo "SISTEMA: $falhas falha(s)"; fi
exit "$falhas"
