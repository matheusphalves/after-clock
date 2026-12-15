# Programas e exemplos

## Exemplos montáveis

| Arquivo | Uso |
|---|---|
| `sw/examples/hello.asm` | saída simples pela UART e parada em `HLT` |
| `sw/examples/ola_so.asm` | chama a BIOS e demonstra execução a partir da RAM |
| `sw/examples/snake.asm` | jogo para a interface de texto; pode ser carregado com `L` |
| `sw/apps/calculadora.asm` | aplicativo residente `CALC` |
| `sw/selftest/selftest_v2.asm` | autoteste abrangente da CPU v2 |
| `sw/licoes/l1_ldi.asm` a `l8_mapa.asm` | exercícios graduais da arquitetura |

## Montar um exemplo

```bash
python3 sw/tools/asm.py sw/examples/hello.asm \
  --hex /tmp/hello.hex --lst /tmp/hello.lst
```

Para gerar uma ROM completa com `OLA_SO` e `CALC`:

```bash
python3 sw/tools/build_sistema.py --saida /tmp/after-clock-build
```

A listagem do sistema fica em `/tmp/after-clock-build/sistema.lst`.

## Snake e o perfil opcional de vídeo

O arquivo `sw/examples/snake.asm` usa a BIOS e sequências ANSI pela UART. Ele funciona no terminal serial da montagem física; os blocos de VRAM e vídeo VGA permanecem como variantes opcionais do HDL, não como requisito do jogo.
A implementação atual deve ser validada pelos testbenches VHDL em `hw/v2/` e pelos scripts do sistema em `sw/sistema/`.

## Enviar qualquer programa Assembly para a FPGA

O programa precisa ser montado para a área de aplicativos da RAM:

```asm
        ORG 0x4000
```

Para voltar ao monitor depois de terminar, o programa deve executar `RET`. Um programa que executa `HLT` para a
CPU e só volta a funcionar depois de RESET.

Antes de enviar:

- programe `hw/kit/output_files/after_clock_sistema.sof` via JTAG ou tenha a flash AS já gravada;
- deixe a CPU no prompt `>`; se ela estiver em `HALT`, pressione RESET;
- feche o `minicom`, porque `send_uart.py` precisa ser o único programa usando `/dev/ttyUSB0`.

O remetente monta o arquivo, envia `L 4000`, espera o prompt `: ` entre as linhas, envia o checksum e pode executar
`G 4000` automaticamente:

```bash
cd /home/math/dev/ifsp/after-clock
python3 sw/tools/send_uart.py \
  caminho/do/programa.asm \
  --port /dev/ttyUSB0 \
  --run --interactive \
  --log /tmp/programa_uart.log
```

O `--interactive` encaminha o teclado do terminal para o programa. Use `Ctrl-C` para encerrar o encaminhamento.
O programa pode tratar `Q` e executar `RET` para voltar ao prompt do SO.

### Snake

O Snake da simulação usa atraso 1. Para a placa real, gere uma cópia temporária com atraso 186:

```bash
sed 's/^DELAY_UNITS[[:space:]]\+EQU[[:space:]]\+[0-9]\+/DELAY_UNITS EQU 186/' \
  sw/examples/snake.asm > /tmp/snake_fpga.asm

python3 sw/tools/send_uart.py \
  /tmp/snake_fpga.asm \
  --run --interactive \
  --log /tmp/snake_uart.log
```

Controles: `W`, `A`, `S`, `D` e `Q`.

### After Quest

```bash
sed 's/^DELAY_UNITS[[:space:]]\+EQU[[:space:]]\+[0-9]\+/DELAY_UNITS EQU 186/' \
  sw/games/after_quest/after_quest.asm > /tmp/after_quest_fpga.asm

python3 sw/tools/send_uart.py \
  /tmp/after_quest_fpga.asm \
  --run --interactive \
  --log /tmp/after_quest_uart.log
```

Controles: `W/A/S/D` para andar, Espaço para agir, `R` para reiniciar e `Q` para voltar ao SO.

### Carregar sem executar imediatamente

Sem `--run`, o remetente apenas carrega o programa e espera o prompt:

```bash
python3 sw/tools/send_uart.py caminho/do/programa.asm
```

Depois abra o terminal e execute manualmente:

```bash
minicom -D /dev/ttyUSB0 -b 9600 -8 -o
```

No prompt do SO:

```text
G 4000
```

Não cole manualmente todas as linhas hexadecimais no terminal. A UART possui um buffer de recepção de um byte; o
`send_uart.py` controla o ritmo e espera o monitor responder antes de enviar a próxima linha.
