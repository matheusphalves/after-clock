# After Quest

Jogo de exploração para o After Clock v2, executado no terminal serial.

```text
W/A/S/D   andar pelo mapa
Espaço    executar ação
R         reiniciar a campanha
Q         voltar ao SO
```

O jogo tem três mapas válidos armazenados no próprio programa. A fase é escolhida
pseudoaleatoriamente no início e novamente a cada avanço. O jogador encontra `K`,
pressiona Espaço para pegar a chave, chega a `D` e pressiona Espaço para abrir a porta.
Depois de três fases aparece a vitória final.

## Simulação

```bash
sw/games/after_quest/test_after_quest.sh
```

O programa monta em aproximadamente 2,5 KB e cabe na RAM de usuário de 4 KB.

## FPGA real

Com `after_clock_sistema.sof` carregado via JTAG, feche o `minicom` e execute:

```bash
cd /home/math/dev/ifsp/after-clock
sed 's/^DELAY_UNITS[[:space:]]\+EQU[[:space:]]\+[0-9]\+/DELAY_UNITS EQU 186/' \
  sw/games/after_quest/after_quest.asm > /tmp/after_quest_fpga.asm
python3 sw/tools/send_uart.py \
  /tmp/after_quest_fpga.asm \
  --run --interactive \
  --log /tmp/after_quest_uart.log
```

O remetente monta o programa, envia `L 4000`, confere o checksum e executa `G 4000`.
