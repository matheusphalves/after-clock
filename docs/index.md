# After Clock

O **After Clock** é um computador de 8 bits construído do zero em VHDL para FPGA. A montagem física combina uma CPU própria, memória mapeada, UART, GPIO e um painel frontal para acompanhar o ciclo de máquina. O HDL também implementa, como blocos opcionais, vídeo VGA de texto, teclado PS/2 e áudio; esses três blocos não fazem parte da montagem física planejada.

A implementação documentada aqui é a **CPU v2**, em `hw/v2/`. Ela tem dados de 8 bits, endereços de 16 bits, pilha, ponteiro `HL` e instruções de 1 a 3 bytes. A CPU v1 continua no repositório como plano B.

[Visão geral :material-arrow-right:](getting-started/visao-geral.md){ .md-button .md-button--primary }
[Arquitetura :material-arrow-right:](arquitetura/computador.md){ .md-button }
[Como enviar um programa :material-arrow-right:](software/programas.md){ .md-button }

## Acesso rápido

<div class="grid cards" markdown>

-   :material-chip: __Arquitetura__

    ---

    O caminho de dados, o caminho de endereço e o ciclo de busca e execução.

    [:octicons-arrow-right-24: Arquitetura do computador](arquitetura/computador.md)

-   :material-code-tags: __ISA e opcodes__

    ---

    Formato das instruções, códigos de operação e modos de endereçamento.

    [:octicons-arrow-right-24: Formato das instruções](isa/formato.md)

-   :material-console: __Software do sistema__

    ---

    BIOS, bootloader e o monitor que recebe e executa programas.

    [:octicons-arrow-right-24: Sistema operacional](software/sistema-operacional.md)

-   :material-gamepad-variant: __Programas e jogos__

    ---

    Montar, enviar pela UART e executar Snake, After Quest e os seus `.asm`.

    [:octicons-arrow-right-24: Programas e exemplos](software/programas.md)

-   :material-developer-board: __Montagem e FPGA__

    ---

    Placa, painel frontal, gravação por JTAG e AS e o terminal serial.

    [:octicons-arrow-right-24: Montagem do hardware](desenvolvimento/montagem.md)

-   :material-book-open-variant: __Referência__

    ---

    Especificações técnicas, glossário e perguntas frequentes.

    [:octicons-arrow-right-24: Especificações](referencia/especificacoes.md)

</div>

!!! warning "Duas imagens de ROM"
    O projeto principal (`hw/after-clock-hw.qpf`) usa `hw/v2/memory/rom_image_pkg.vhd`, que contém o autoteste. O sistema com BIOS, bootloader, monitor e aplicativos é gerado em `hw/kit/rom_sistema_pkg.vhd` e usa a revisão `after_clock_sistema`.

## Verificação rápida

```bash
python3 -m unittest sw/tools/test_asm.py
hw/run_tests.sh v2
```

O segundo comando requer o Questa instalado com o Quartus Prime Lite. A documentação registra o estado dos testes e da implementação; ela não substitui os arquivos HDL, que são a fonte de verdade do comportamento.

## Fonte de verdade

Quando uma página divergir de uma implementação, confira nesta ordem:

1. `hw/v2/cpu/isa_v2_pkg.vhd` para opcodes e flags;
2. `hw/v2/memory/address_decoder_v2.vhd` para o mapa de memória;
3. `hw/v2/io/io_peripherals_v2.vhd` para os registradores de E/S;
4. `hw/v2/cpu_system_v2.vhd` e `hw/after_clock_hw_top.vhd` para as conexões do sistema;
5. `sw/tools/asm.py` para a sintaxe aceita pelo montador.
