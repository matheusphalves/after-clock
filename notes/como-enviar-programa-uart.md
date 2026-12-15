# Carregar e executar um programa pela UART

Este procedimento foi testado na FPGA real com a revisão `after_clock_sistema.sof`, o cabo USB–RS232 FTDI e a porta `/dev/ttyUSB0`.

## 1. Preparar a placa

1. Programe `hw/kit/output_files/after_clock_sistema.sof` pela opção **JTAG**, não AS/flash.
2. Conecte o cabo USB–RS232 à porta DB9 da placa.
3. Deixe a placa ligada e o monitor no prompt `> `, ou aperte RESET antes de executar o remetente.
4. Nunca conecte ou desconecte o cabo JTAG com a placa ligada.

O `.sof` é volátil. Depois de desligar a placa, ele precisa ser carregado novamente. Este procedimento não grava a flash.

## 2. O remetente

O arquivo `sw/tools/send_uart.py` faz quatro tarefas:

1. chama o montador `sw/tools/asm.py`;
2. lê a imagem Intel HEX e calcula o checksum da carga;
3. envia o comando `L`, uma linha de bytes por vez, esperando o prompt `: `;
4. envia `G` e mostra a saída do programa.

Ele usa somente a biblioteca padrão do Python. Não precisa instalar `pyserial`.

A pausa entre caracteres existe porque a UART do hardware guarda apenas um byte recebido. O remetente não cola a carga inteira de uma vez.

## 3. Teste pequeno

O `ola_so.asm` é um bom primeiro teste:

```bash
cd /home/math/dev/ifsp/after-clock
python3 sw/tools/send_uart.py sw/examples/ola_so.asm --run
```

A saída esperada contém:

```text
Carga:  58 bytes em 0x4000; checksum .79
OK
Ola do programa carregado na RAM! valor = 2A
```

O fluxo interno é equivalente a:

```text
L 4000
: 83 0F 40 ...
: ...
: .79
OK
> G 4000
Ola do programa carregado na RAM! valor = 2A
```

O programa chama a BIOS pelos endereços fixos e termina com `RET`, devolvendo o controle ao monitor.

## 4. Snake na FPGA

O `DELAY_UNITS = 1` do arquivo original foi escolhido para a simulação. Na placa de 50 MHz, ele deixa o jogo rápido demais. Para o primeiro teste físico, crie uma cópia temporária com `DELAY_UNITS = 186`:

```bash
sed 's/^DELAY_UNITS[[:space:]]\+EQU[[:space:]]\+[0-9]\+/DELAY_UNITS EQU 186/' \
  sw/examples/snake.asm > /tmp/snake_fpga.asm
```

O arquivo original não é alterado. Confira a constante:

```bash
grep -n DELAY_UNITS /tmp/snake_fpga.asm
```

Para jogar manualmente pelo teclado do terminal:

```bash
python3 sw/tools/send_uart.py /tmp/snake_fpga.asm \
  --run --interactive --log /tmp/snake_uart.log
```

Depois que a tela aparecer, use:

```text
W  sobe
A  esquerda
S  desce
D  direita
Q  sai
```

Para sair do modo de encaminhamento sem enviar uma tecla ao jogo, use `Ctrl-C`.

## 5. Teste automático reproduzível

O remetente também pode enviar uma sequência programada. O ponto significa “não enviar tecla”. Este teste foi executado na placa e fez a cobra marcar um ponto:

```bash
python3 sw/tools/send_uart.py /tmp/snake_fpga.asm \
  --run \
  --keys 's........q' \
  --key-start 0.65 \
  --key-gap 0.10 \
  --timeout 30 \
  --log /tmp/snake_uart_real.log
```

A saída da UART deve conter:

```text
Carga:  1085 bytes em 0x4000; checksum .C8
Pontos: 0
Pontos: 1
```

A sequência começa depois de 0,65 s para permitir que a tela seja inicializada. Depois, a cobra vira para baixo e alcança a comida. A tecla `Q` termina o jogo e o monitor volta a mostrar `> `.

## 6. O protocolo explicado

O programa está em `0x4000`, a área reservada para programas do usuário:

```text
ROM     0x0000-0x0FFF   BIOS, bootloader e imagem do SO
RAM     0x4000-0x4FFF   programa enviado pelo comando L
RAM     0x5100-0x59FF   SO, copiado da ROM durante o boot
```

Quando o remetente monta o Snake, ele obtém 1085 bytes. O monitor recebe:

```text
L 4000
```

O monitor então imprime `: ` e espera uma linha. Cada linha contém até 16 bytes hexadecimais. Depois de cada linha, o monitor imprime novamente `: `.

A última linha é o checksum:

```text
.C8
```

O monitor compara `C8` com a soma dos 1085 bytes, módulo 256. Se estiver correto, responde `OK` e imprime o prompt `> `. Só então o remetente envia:

```text
G 4000
```

O monitor faz um salto para o programa na RAM. O Snake usa a BIOS para escrever no terminal, mas lê as teclas diretamente da UART durante o jogo.

## 7. Se algo der errado

- **Timeout esperando `> `:** aperte RESET, aguarde um instante e execute o remetente novamente.
- **Checksum diferente:** não edite as linhas manualmente; o remetente monta e calcula `.CC` sozinho.
- **Caracteres perdidos:** reduza a velocidade? Não. Aumente `--char-delay`, por exemplo para `--char-delay 0.012`.
- **Snake termina imediatamente:** confira se foi usada a cópia com `DELAY_UNITS = 186` e se o primeiro comando foi enviado depois da inicialização.
- **Nenhuma saída:** confirme `/dev/ttyUSB0`, 9600 baud, cabo RS-232 e a revisão `after_clock_sistema.sof` carregada.
