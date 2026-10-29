# After Clock

Um computador de **8 bits** construído do zero em **VHDL** para uma FPGA Cyclone IV (EP4CE6E22C8N, 50 MHz), com CPU
própria inspirada no SAP-1, memórias, E/S serial e um painel frontal para depurar o ciclo de máquina ao vivo. A
**fase 1** usa o terminal serial do notebook como tela e teclado; a **fase 2** (opcional) liga o vídeo VGA de texto e o
teclado PS/2, já descritos em VHDL. Projeto Garagem (IFSP): do bit ao jogo.

## Estado

| | |
|---|---|
| **CPU v2** (dados 8 bits, endereços 16 bits, pilha, ponteiro HL) | implementada e testada em simulação (`hw/v2`) |
| **CPU v1** (8 bits, 256 endereços) | implementada e testada; **plano B** (`hw/cpu`, `hw/memory`, `hw/io`) |
| Síntese (EP4CE6) | 868 elementos lógicos (14%), 147 Kbit de memória (53%), Fmax ≈ 65 MHz |
| Montador (`sw/tools/asm.py`) | pronto; 8 testes |
| Bootloader, monitor e programa-vitrine (Snake no terminal serial) | **a fazer** (hoje a ROM guarda um autoteste) |
| VGA de texto e teclado PS/2 | implementados e simulados; **fase 2**, fora do caminho crítico |
| Pinos da placa e PCB de expansão | **a fazer** (dependem do pinout da placa) |

## Estrutura

```text
hw/                  hardware em VHDL e projeto do Quartus
  cpu/ memory/ io/   CPU v1 (plano B): PC, MAR, IR, A, B, ULA, mux, unidade de controle, ROM, RAM, UART...
  v2/                CPU v2: cpu/ (datapath e controle), memory/, io/ (PS/2, E/S), video/ (VGA de texto)
  cpu_system.vhd     computador completo v1          v2/cpu_system_v2.vhd   computador completo v2
  after_clock_hw_top.vhd   topo da FPGA (usa a v2)    run_tests.sh   roda todos os testbenches
sw/
  tools/             asm.py (montador), gen_font.py (fonte de vídeo), gen_drawio_v2.py, test_asm.py
  selftest/          autoteste da CPU v2 (assembly)    examples/   programas de exemplo
notes/               especificações (ISA v1 e v2, componentes, proposta) e o diagrama .drawio
docs/                documentação interativa: abra docs/index.html no navegador (inclui um simulador)
```

## Como usar

Requisitos: Quartus Prime Lite 25.1 (com o Questa instalado em `~/altera_lite`), Python 3 e Node.js (só para o
simulador da documentação).

```bash
hw/run_tests.sh              # todos os testbenches (v1 e v2); também aceita "v1" ou "v2"
python3 -m unittest sw/tools/test_asm.py     # testes do montador
node docs/test/cpu-sim.test.js               # testes do simulador da documentação

# montar um programa e gravá-lo como imagem da ROM da v2
python3 sw/tools/asm.py sw/examples/hello.asm --rom-pkg hw/v2/memory/rom_image_pkg.vhd --lst hello.lst
```

Para compilar para a FPGA: abra `hw/after-clock-hw.qpf` no Quartus. Antes de gravar na placa, descomente e
preencha as atribuições de pinos no fim de `hw/after_clock_hw_top.qsf` (ver `notes/componentes-hardware-fpga.md`).
`rom_image_pkg.vhd` guarda hoje o autoteste (`sw/selftest/selftest_v2.asm`); remontar com outro programa muda o que a
máquina executa ao ligar.

## Documentação

- [`docs/index.html`](docs/index.html): visão geral, arquitetura, **simulador interativo**, componentes VHDL, FPGA e
  sistema operacional, com alternador entre a CPU v2 e a v1 (o simulador executa só a v1; a especificação da v2 também está em `notes/isa-v2.md`).
- [`notes/isa-v2.md`](notes/isa-v2.md): ISA, mapa de memória e registradores de E/S da CPU v2.
- [`notes/componentes-hardware-fpga.md`](notes/componentes-hardware-fpga.md): cada bloco e seu estado de implementação.
- [`notes/proposta-garagem.md`](notes/proposta-garagem.md): proposta do projeto (13 campos).
- [`notes/guia-de-estudos.md`](notes/guia-de-estudos.md): roteiro para dominar a arquitetura, com exercícios resolvidos.
- [`notes/lista-de-compras.md`](notes/lista-de-compras.md): o que comprar e quando.
- [`notes/licoes-arquitetura-v2.md`](notes/licoes-arquitetura-v2.md): 8 lições para entender a CPU v2 vendo cada ciclo (`sw/licoes/`, rastreio com `run_asm.sh -t`).
- [`notes/bootloader-licoes.md`](notes/bootloader-licoes.md): lições para escrever o bootloader e o monitor, com a bancada `sw/tools/run_asm.sh`.
- `notes/C1AOP - Desenho arquitetural - revisado.drawio`: diagramas (a primeira página é a v2).

## Créditos

A fonte de vídeo (`font8x8_basic`) é de Daniel Hepper, em domínio público, derivada das fontes VGA públicas de Marcel
Sondaar / IBM (<https://github.com/dhepper/font8x8>). Referência do SAP-1: Malvino, A. P.; Brown, J. A. *Digital
Computer Electronics*, 3. ed., McGraw-Hill, 1993, cap. 10.
