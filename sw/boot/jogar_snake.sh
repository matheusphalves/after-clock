#!/usr/bin/env bash
# Liga o sistema do zero (bootloader -> SO), carrega o Snake pelo comando L, executa com G e reproduz a tela do jogo.
# Tudo roda na CPU v2 SIMULADA (VHDL no Questa); as jogadas vêm de teclas pré-definidas.
#
# Uso:  sw/boot/jogar_snake.sh [-k TECLAS] [-g GAP] [-a ATRASO] [-t]
#   -k  teclas digitadas durante o jogo, uma por intervalo; '.' = nenhuma. Padrão: ".....s......a....q" (desce, come a comida, vira à esquerda, sai)
#       A tecla de índice k (1, 2, ...) vale no passo k-2 do jogo.
#       W A S D movem a cobra, Q sai. Sem Q, o jogo segue até a cobra bater (ou acabar o tempo).
#   -g  ciclos de clock entre uma tecla e a seguinte (padrão 34500: com os ~1600 ciclos de enviar o byte, um passo do jogo)
#   -a  segundos entre quadros na animação (padrão 0.25)
#   -t  em vez de animar, imprime todos os quadros em texto
#   -s  guarda a saída bruta da UART em /tmp/snake_uart.log (sempre guarda; -s só avisa)
# Leva alguns minutos: a simulação faz uns 50 mil ciclos de clock por segundo.
set -eu
cd "$(dirname "$0")/../.."
KEYS=".....s......a....q"; KGAP=34500; ATRASO=0.25; TEXTO=""
while getopts "k:g:a:ts" o; do
  case "$o" in k) KEYS="$OPTARG" ;; g) KGAP="$OPTARG" ;; a) ATRASO="$OPTARG" ;; t) TEXTO="--texto" ;; s) ;; *) exit 1 ;; esac
done
python3 sw/tools/asm.py sw/examples/snake.asm --hex /tmp/snake.hex >/dev/null
{ echo "L 4000"; python3 sw/tools/hex2load.py /tmp/snake.hex --linha 20 2>/dev/null; echo "G 4000"; } > /tmp/snake_sessao.txt
echo "Simulando (carga de $(wc -l < /tmp/snake_sessao.txt) linhas + jogo)... isso demora."
python3 sw/tools/build_sistema.py --rom-pkg /tmp/sistema_rom.vhd >/dev/null || exit 1     # BIOS + bootloader + SO (monitor na RAM)
sw/tools/run_asm.sh - -R /tmp/sistema_rom.vhd -i /tmp/snake_sessao.txt -d 1100000 -g 20 -w -L 60000 \
    -k "$KEYS" -K "$KGAP" -D 30000 -x /tmp/snake_uart.log -n 40000000 | grep -E "^\[|rro"
python3 sw/tools/ansi_replay.py /tmp/snake_uart.log --desde-limpar --atraso "$ATRASO" $TEXTO
