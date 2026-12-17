# Bootloader

O bootloader é o primeiro programa que roda quando a máquina liga. A ideia é a mesma de um computador real: um
código pequeno e confiável que prepara a máquina e carrega o sistema de verdade. Ele é `sw/sistema/boot.asm` e fica
na ROM a partir de `0x0200`. O vetor de reset da BIOS em `0x0000` salta para ele.

Por que ele existe em vez de rodar o SO direto da ROM: o enunciado pede um bootloader que **carregue** o sistema, e
copiar o SO para a RAM permite que ele rode de um lugar gravável. Antes de confiar no que vai executar, o
bootloader ainda testa a RAM e confere uma soma, como faria um bootloader sério.

## Sequência

1. Inicializa `SP` em `0x6000` e escreve marcadores em `GPIO_OUT`.
2. Testa a RAM do sistema com `0x55` e `0xAA`.
3. Copia a imagem do sistema operacional da ROM, a partir de `0x0700`, para `0x5100` na RAM.
4. Calcula e confere o checksum de 8 bits.
5. Salta para o monitor em `0x5100`.

Em caso de falha de RAM ou checksum, o bootloader escreve uma mensagem pela UART e entra em `HLT`. Os marcadores de progresso permitem localizar a etapa no GPIO.

## ROM usada

O fluxo do sistema é montado por:

```bash
python3 sw/tools/build_sistema.py
```

Por padrão, ele gera `hw/kit/rom_sistema_pkg.vhd`. Essa imagem não é usada pelo projeto principal `after-clock-hw.qpf`; ela entra na revisão de sistema em `hw/kit/after_clock_sistema.qsf`.

A montagem do sistema valida sobreposição, tamanho da imagem, diretório de aplicativos e endereços fixos da BIOS.
