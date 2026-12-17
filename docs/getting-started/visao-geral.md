# Visão geral do projeto

<div class="grid cards" markdown>

-   :material-bullseye-arrow: __Objetivos e recursos__

    ---

    O que a máquina faz e quais blocos existem no HDL.

    [:octicons-arrow-right-24: Objetivos e recursos](objetivos-recursos.md)

-   :material-download: __Instalação e requisitos__

    ---

    Ferramentas, dependências e primeiros comandos.

    [:octicons-arrow-right-24: Instalação e requisitos](instalacao.md)

-   :material-chip: __Arquitetura__

    ---

    O caminho de dados até os periféricos.

    [:octicons-arrow-right-24: Arquitetura do computador](../arquitetura/computador.md)

</div>

## O que é

O After Clock é um computador didático: cada bloco importante da máquina aparece no HDL e pode ser observado em simulação ou no painel frontal. A arquitetura foi inspirada no SAP-1, mas a versão atual já inclui endereçamento de 16 bits, sub-rotinas e pilha. A montagem física planejada usa UART, GPIO e painel frontal; vídeo VGA, teclado PS/2 e áudio permanecem implementados no HDL como opções que não serão montadas.

O topo oficial da placa principal é `after_clock_hw_top`, em `hw/after_clock_hw_top.vhd`. Ele instancia `cpu_system_v2` e liga o sistema a um dispositivo Cyclone IV E `EP4CE6E22C8N`, com clock de 50 MHz.

O computador roda na placa RZ-EasyFPGA A2.2 (OMDAZZ):

![Placa FPGA RZ-EasyFPGA A2.2 com o chip Cyclone IV, conectores JTAG, AS, UART e os headers P1/P2](../assets/placa-fpga.jpeg)

Os pontos que você vai usar o tempo todo:

- **JTAG** grava o `.sof`, uma configuração temporária que some ao desligar.
- **AS** grava o `.pof` na flash, uma configuração permanente que faz o computador iniciar sozinho ao ligar.
- **UART** (conector DB9) é o terminal: faz o papel de teclado e tela pela serial.
- **P1 e P2** são os headers onde a placa de expansão com o painel frontal se encaixa.
- **RESET** reinicia a CPU, levando o `PC` de volta a `0x0000`.


## Estado atual

| Parte | Estado |
|---|---|
| CPU v2 | Implementada em `hw/v2` e coberta por testbenches da regressão |
| CPU v1 | Implementada em `hw/cpu`, `hw/memory` e `hw/io`; mantida como plano B |
| Autoteste | Montado em `hw/v2/memory/rom_image_pkg.vhd` e usado pelo projeto principal |
| BIOS, bootloader e monitor | Implementados em `sw/sistema` |
| Aplicativos residentes | `OLA_SO` e `CALC`, empacotados pelo `build_sistema.py` |
| Snake | Programa em `sw/examples/snake.asm`, carregável pelo monitor |
| Blocos opcionais | VGA, PS/2 e áudio implementados e simulados no HDL, mas fora da montagem física |
| Painel frontal | Parte da montagem física; sinais de passo a passo e arquivos KiCad presentes |
| Pinagem | Atribuída nos `.qsf` para a placa RZ-EasyFPGA A2.2/OMDAZZ, com sinais de expansão ainda pendentes |

## Placas e projetos Quartus

- `hw/after-clock-hw.qpf`: topo principal `after_clock_hw_top`, com CPU v2, UART, GPIO e painel frontal para a montagem física; as interfaces VGA, PS/2 e áudio continuam disponíveis no HDL como blocos opcionais.
- `hw/kit/after_clock_kit.qpf`: programa de bring-up com autoteste, música e piano no kit.
- `hw/kit/after_clock_sistema.qsf`: revisão do kit com a ROM do sistema operacional.
- `hw/bringup/`: projetos menores para validar a placa antes do computador completo.

A síntese já produz arquivos em `output_files/`, mas um `.sof` existente não substitui uma nova compilação quando o HDL ou a ROM muda.

## Estrutura do repositório

```text
hw/v2/       CPU, memória, E/S, blocos opcionais e testbenches atuais
hw/cpu/      CPU v1, mantida como plano B
hw/kit/      topologias do kit e imagens de ROM alternativas
sw/tools/    montador, geradores, simulador de assembly e testes
sw/sistema/  BIOS, bootloader, monitor e testes do SO
sw/apps/     aplicativos residentes
sw/examples/ exemplos, incluindo hello, ola_so e snake
notes/       especificações e anotações históricas
docs/        fonte Markdown da documentação MkDocs Material em português
```
