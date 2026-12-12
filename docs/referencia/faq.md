# Perguntas frequentes

## A montagem física terá VGA, teclado PS/2 ou áudio?

Não. A montagem física terá CPU, memória, UART, GPIO e painel frontal. VGA de texto, PS/2 e áudio continuam implementados no HDL e documentados como blocos opcionais para simulação ou futuras variantes.

## Qual CPU é a oficial?

A v2. O topo `hw/after_clock_hw_top.vhd` instancia `hw/v2/cpu_system_v2.vhd`. A v1 continua compilável e testada como plano B.

## O projeto principal inicializa o sistema operacional?

Não por padrão. `hw/after-clock-hw.qpf` inclui `hw/v2/memory/rom_image_pkg.vhd`, cuja imagem é o autoteste. O sistema com BIOS, bootloader e monitor é gerado em `hw/kit/rom_sistema_pkg.vhd` e compilado com `hw/kit/after_clock_sistema.qsf`.

## Como gerar a ROM do sistema?

```bash
python3 sw/tools/build_sistema.py
```

O script monta `OLA_SO` e `CALC`, monta a imagem do monitor e grava o pacote VHDL em `hw/kit/rom_sistema_pkg.vhd`.

## Por que a documentação antiga fala que bootloader e Snake não existem?

O README e algumas notas foram escritos antes da implementação de `sw/sistema`. A documentação MkDocs descreve o estado atual; as notas antigas permanecem como material histórico e devem ser consultadas com cautela.

## Onde está a documentação do projeto?

A fonte Markdown está em `docs/` e o site é servido com `mkdocs serve`. Não há mais uma versão HTML/simulador separado no repositório.

## Existe projeto Logisim?

Não há arquivo `.circ` no repositório atual. Há diagramas Draw.io e o VHDL executável. Uma futura versão Logisim deverá declarar se reproduz a v1 ou a v2.

## Posso enviar dois bytes seguidos pela UART?

O receptor mantém apenas o byte mais recente até que o software leia `UART_DATA`. Use o status `RX_VALID` e leia o dado antes de enviar outro byte que não possa ser perdido.

## Um reset apaga a RAM?

Não. O reset zera registradores e periféricos, mas a RAM não possui limpeza síncrona no componente atual. O bootloader testa e inicializa as regiões que precisa usar.
