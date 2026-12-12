# After Clock

Um computador de **8 bits** construído do zero em **VHDL** para FPGA Cyclone IV E (`EP4CE6E22C8N`, 50 MHz). A montagem física combina CPU própria inspirada no SAP-1, memória, E/S mapeada, UART, GPIO e um painel frontal para acompanhar o ciclo de máquina. O HDL também contém blocos opcionais de vídeo VGA de texto, teclado PS/2 e áudio, que não fazem parte da montagem física planejada.

A CPU v2 é a implementação oficial em `hw/v2`: dados de 8 bits, endereços de 16 bits, pilha e ponteiro `HL`. A CPU v1 permanece no repositório como plano B.

## Estado atual

| Parte | Estado |
|---|---|
| CPU v2 | Implementada e coberta pelos testbenches de `hw/run_tests.sh` |
| Montador | `sw/tools/asm.py`, com testes automatizados |
| Autoteste | ROM usada pelo projeto principal: `hw/v2/memory/rom_image_pkg.vhd` |
| Sistema | BIOS, bootloader, monitor, `OLA_SO` e `CALC` em `sw/sistema` |
| Exemplos | `hello`, `ola_so`, `snake` e lições em assembly |
| Periféricos da montagem | UART, GPIO e painel frontal |
| Blocos opcionais do HDL | PS/2, VGA de texto e áudio implementados, mas fora da montagem física |
| FPGA | Projetos Quartus para topo principal, bring-up e kit; pinos atribuídos nos `.qsf` |

A imagem do sistema operacional é uma configuração alternativa. Ela é gerada em `hw/kit/rom_sistema_pkg.vhd` e entra na revisão `after_clock_sistema`; o projeto principal continua usando o autoteste.

## Estrutura

```text
hw/v2/       CPU, memória, E/S, blocos opcionais e testbenches atuais
hw/cpu/      CPU v1, mantida como plano B
hw/kit/      projetos do kit e imagens de ROM alternativas
sw/tools/    montador, geradores, simulador de assembly e testes
sw/sistema/  BIOS, bootloader, monitor e testes do SO
sw/apps/     aplicativos residentes
sw/examples/ exemplos e programas carregáveis
notes/       especificações e material histórico
docs/        fonte Markdown da documentação MkDocs Material em português
```

## Como usar

Requisitos: Python 3; Quartus Prime Lite 25.1 e Questa para HDL; MkDocs Material para publicar esta documentação.

```bash
# documentação
python3 -m pip install mkdocs-material
mkdocs serve

# testes
python3 -m unittest sw/tools/test_asm.py
hw/run_tests.sh v2
sw/sistema/testar.sh
sw/sistema/testar_apps.sh

# montar um exemplo sem substituir a ROM oficial
python3 sw/tools/asm.py sw/examples/hello.asm --hex /tmp/hello.hex --lst /tmp/hello.lst

# gerar BIOS + bootloader + sistema + aplicativos
python3 sw/tools/build_sistema.py
```

Para sintetizar o topo principal, abra `hw/after-clock-hw.qpf`. Para o sistema operacional no kit, gere a ROM e compile `hw/kit/after_clock_sistema.qsf`.

## Documentação

A documentação atual está em [`docs/`](docs/) e é publicada com o `mkdocs.yml` da raiz:

```bash
python3 -m pip install mkdocs-material
mkdocs serve
```

As notas continuam disponíveis como material complementar, especialmente [`notes/isa-v2.md`](notes/isa-v2.md), [`notes/sistema-operacional.md`](notes/sistema-operacional.md), [`notes/guia-de-estudos.md`](notes/guia-de-estudos.md) e [`notes/C1AOP - Desenho arquitetural - revisado.drawio`](notes/C1AOP%20-%20Desenho%20arquitetural%20-%20revisado.drawio). Afirmações sobre pinagem, bootloader ou estado “a fazer” nessas notas podem ser históricas; confira o HDL, os `.qsf` e os scripts atuais.

## Créditos

A fonte do bloco de vídeo opcional `font8x8_basic` é de Daniel Hepper, em domínio público, derivada das fontes VGA públicas de Marcel Sondaar / IBM (<https://github.com/dhepper/font8x8>). A referência histórica do SAP-1 é Malvino, A. P.; Brown, J. A. *Digital Computer Electronics*, 3. ed., McGraw-Hill, 1993, cap. 10.
