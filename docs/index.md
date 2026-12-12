# After Clock

O **After Clock** é um computador de 8 bits construído do zero em VHDL para FPGA. A montagem física combina uma CPU própria, memória mapeada, UART, GPIO e um painel frontal para acompanhar o ciclo de máquina. O HDL também implementa, como blocos opcionais, vídeo VGA de texto, teclado PS/2 e áudio; esses três blocos não fazem parte da montagem física planejada.

A implementação documentada aqui é a **CPU v2**, em `hw/v2/`. Ela tem dados de 8 bits, endereços de 16 bits, pilha, ponteiro `HL` e instruções de 1 a 3 bytes. A CPU v1 continua no repositório como plano B.

!!! warning "Duas imagens de ROM"
    O projeto principal (`hw/after-clock-hw.qpf`) usa `hw/v2/memory/rom_image_pkg.vhd`, que contém o autoteste. O sistema com BIOS, bootloader, monitor e aplicativos é gerado em `hw/kit/rom_sistema_pkg.vhd` e usa a revisão `after_clock_sistema`.

## Comece por aqui

- [Visão geral do projeto](getting-started/visao-geral.md): estado atual e organização do repositório.
- [Instalação e requisitos](getting-started/instalacao.md): ferramentas e primeiros comandos.
- [Arquitetura do computador](arquitetura/computador.md): visão do caminho de dados até os periféricos.
- [ISA v2](isa/formato.md): como as instruções são codificadas.
- [Montador](software/montador.md): como escrever e montar um programa.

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
