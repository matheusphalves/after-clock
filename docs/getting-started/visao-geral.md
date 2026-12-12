# Visão geral do projeto

## O que é

O After Clock é um computador didático: cada bloco importante da máquina aparece no HDL e pode ser observado em simulação ou no painel frontal. A arquitetura foi inspirada no SAP-1, mas a versão atual já inclui endereçamento de 16 bits, sub-rotinas, pilha, vídeo e periféricos.

O topo oficial da placa principal é `after_clock_hw_top`, em `hw/after_clock_hw_top.vhd`. Ele instancia `cpu_system_v2` e liga o sistema a um dispositivo Cyclone IV E `EP4CE6E22C8N`, com clock de 50 MHz.

## Estado atual

| Parte | Estado |
|---|---|
| CPU v2 | Implementada em `hw/v2` e coberta por testbenches da regressão |
| CPU v1 | Implementada em `hw/cpu`, `hw/memory` e `hw/io`; mantida como plano B |
| Autoteste | Montado em `hw/v2/memory/rom_image_pkg.vhd` e usado pelo projeto principal |
| BIOS, bootloader e monitor | Implementados em `sw/sistema` |
| Aplicativos residentes | `OLA_SO` e `CALC`, empacotados pelo `build_sistema.py` |
| Snake | Programa em `sw/examples/snake.asm`, carregável pelo monitor |
| VGA, PS/2 e áudio | Blocos VHDL implementados e simulados |
| Painel frontal | Sinais de passo a passo e arquivos KiCad presentes; montagem física depende da bancada |
| Pinagem | Atribuída nos `.qsf` para a placa RZ-EasyFPGA A2.2/OMDAZZ, com sinais de expansão ainda pendentes |

## Placas e projetos Quartus

- `hw/after-clock-hw.qpf`: topo principal `after_clock_hw_top`, voltado à placa Cyclone IV com VGA, PS/2 e painel.
- `hw/kit/after_clock_kit.qpf`: programa de bring-up com autoteste, música e piano no kit.
- `hw/kit/after_clock_sistema.qsf`: revisão do kit com a ROM do sistema operacional.
- `hw/bringup/`: projetos menores para validar a placa antes do computador completo.

A síntese já produz arquivos em `output_files/`, mas um `.sof` existente não substitui uma nova compilação quando o HDL ou a ROM muda.

## Estrutura do repositório

```text
hw/v2/       CPU, memória, E/S, vídeo e testbenches atuais
hw/cpu/      CPU v1, mantida como plano B
hw/kit/      topologias do kit e imagens de ROM alternativas
sw/tools/    montador, geradores, simulador de assembly e testes
sw/sistema/  BIOS, bootloader, monitor e testes do SO
sw/apps/     aplicativos residentes
sw/examples/ exemplos, incluindo hello, ola_so e snake
notes/       especificações e anotações históricas
docs/        fonte Markdown da documentação MkDocs Material em português
```
