# ISA v2 e mapa de memória — CPU de 8 bits com endereços de 16 bits

Esta é a especificação da **CPU v2**, implementada em `hw/v2/` e verificada em simulação (ver
[Verificação](#verificação)). A CPU v1 (dados e endereços de 8 bits, `notes/isa-e-mapa-memoria.md`) continua em
`hw/cpu/`, `hw/memory/` e `hw/io/` como **plano B**.

## O que mudou em relação à v1

| | v1 | v2 |
|---|---|---|
| Dados / endereços | 8 / 8 bits (256 endereços) | 8 / **16 bits** (64 KB de espaço) |
| Tamanho da instrução | fixo, 2 bytes | **1 a 3 bytes**, pelo opcode |
| Registradores | PC, MAR, IR, A, B | PC16, MAR16, IR (3 bytes), A, B, **HL**, **SP** |
| ULA | ADD SUB AND OR XOR NOT | + **SHL**, **SHR** |
| Pilha / sub-rotinas | não | **PUSH, POP, CALL, RET** |
| Endereçamento indireto | não | **LDA/STA/LDB (HL)**, INC/DEC HL |
| Memória | ROM 128 B, RAM 256 B | **ROM 4 KB**, **RAM 8 KB**, **VRAM 2 KB** |
| E/S | UART, GPIO | UART, GPIO, **PS/2, áudio, vídeo VGA de texto** |
| Depuração | — | **painel frontal** (passo a passo, LEDs de MAR/DBUS/estado) |

## Registradores

| Registrador | Largura | Função |
|---|---|---|
| `PC` | 16 | endereço da próxima instrução (reset = `0x0000`) |
| `MAR` | 16 | endereço enviado às memórias (as memórias o capturam e respondem 1 ciclo depois) |
| `IR` | 8 + 8 + 8 | opcode, `imm_lo` e `imm_hi` (o imediato de 16 bits é `imm_hi:imm_lo`) |
| `A` | 8 | acumulador; resultado das operações |
| `B` | 8 | segundo operando da ULA |
| `HL` | 16 | ponteiro de memória (reset = `0x0000`) |
| `SP` | 16 | ponteiro de pilha (reset = **`0x6000`**; a pilha cresce para baixo) |
| flags `Z C N V` | 1 cada | zero, carry, negativo, overflow (ver abaixo) |

## Codificação das instruções

Os **2 bits altos do opcode** dizem quantos bytes de operando vêm depois dele. Isso deixa a unidade de
controle simples (sem tabela de comprimentos):

| `opcode[7:6]` | Bytes de operando | Tamanho total |
|---|---|---|
| `00` | 0 | 1 byte |
| `01` | 1 (imediato de 8 bits) | 2 bytes |
| `10` | 2 (16 bits, **little-endian**: baixo, depois alto) | 3 bytes |
| `11` | reservado | tratado como `NOP` de 1 byte |

Exemplo: `LDA 0x4001` → `80 01 40`.

## Instruções

A coluna **Ciclos** foi **medida** no VHDL (clock a clock) com o sistema completo e inclui a busca. Foi medida
uma instrução de cada classe (por exemplo `ADD`, `SHL`, `LDI A`, `JMP`, `JZ`, `JNZ`, `CALL`, `RET`); as demais
da mesma classe seguem o mesmo caminho na FSM e têm o mesmo número.

| Opcode | Mnemônico | Bytes | Efeito | Flags | Ciclos |
|---|---|---|---|---|---|
| `00` | `NOP` | 1 | nada | — | 5 |
| `01` | `HLT` | 1 | para a CPU até o reset | — | — |
| `02` | `LDA (HL)` | 1 | `A ← [HL]` | — | 7 |
| `03` | `STA (HL)` | 1 | `[HL] ← A` | — | 6 |
| `04` | `LDB (HL)` | 1 | `B ← [HL]` | — | 7 |
| `05` | `INC HL` | 1 | `HL ← HL + 1` | — | 5 |
| `06` | `DEC HL` | 1 | `HL ← HL − 1` | — | 5 |
| `07` | `PUSH A` | 1 | `SP ← SP − 1; [SP] ← A` | — | 7 |
| `08` | `POP A` | 1 | `A ← [SP]; SP ← SP + 1` | — | 7 |
| `09` | `RET` | 1 | `PC ← pop16` (baixo, depois alto) | — | 10 |
| `0A` | `MOV B,A` | 1 | `B ← A` | — | 5 |
| `20` | `ADD` | 1 | `A ← A + B` | Z C N V | 5 |
| `21` | `SUB` | 1 | `A ← A − B` | Z C N V | 5 |
| `22` | `CMP` | 1 | calcula `A − B` só para as flags (A não muda) | Z C N V | 5 |
| `23` | `AND` | 1 | `A ← A and B` | Z C N V | 5 |
| `24` | `OR` | 1 | `A ← A or B` | Z C N V | 5 |
| `25` | `XOR` | 1 | `A ← A xor B` | Z C N V | 5 |
| `26` | `NOT` | 1 | `A ← not A` | Z C N V | 5 |
| `27` | `SHL` | 1 | `A ← A << 1`; `C` = bit 7 antigo | Z C N V | 5 |
| `28` | `SHR` | 1 | `A ← A >> 1` (entra 0); `C` = bit 0 antigo | Z C N V | 5 |
| `40` | `LDI A,n` | 2 | `A ← n` | — | 7 |
| `41` | `LDI B,n` | 2 | `B ← n` | — | 7 |
| `80` | `LDA end` | 3 | `A ← [end]` | — | 12 |
| `81` | `STA end` | 3 | `[end] ← A` | — | 11 |
| `82` | `LDB end` | 3 | `B ← [end]` | — | 12 |
| `83` | `LDI HL,nn` | 3 | `HL ← nn` | — | 10 |
| `84` | `LDI SP,nn` | 3 | `SP ← nn` | — | 10 |
| `90` | `JMP end` | 3 | `PC ← end` | — | 10 |
| `91` | `JZ end` | 3 | salta se `Z = 1` | — | 10 |
| `92` | `JNZ end` | 3 | salta se `Z = 0` | — | 10 |
| `93` | `JC end` | 3 | salta se `C = 1` | — | 10 |
| `94` | `JN end` | 3 | salta se `N = 1` | — | 10 |
| `98` | `CALL end` | 3 | `push16(PC); PC ← end` (empilha alto, depois baixo) | — | 16 |

Os saltos levam o mesmo número de ciclos tomados ou não: a decisão só liga ou não o carregamento do PC.
Opcodes não listados agem como `NOP`.

### Flags

- **Z**: resultado igual a zero.
- **N**: bit 7 do resultado.
- **C** em `ADD`: "vai um" do bit 7. Em `SUB`/`CMP`: `1` significa **sem empréstimo** (`A ≥ B`, sem sinal).
  Em `SHL`/`SHR`: o bit que saiu.
- **V**: overflow em complemento de dois (`ADD` e `SUB`); `0` nas demais.
- Só as instruções da ULA alteram as flags. Cargas, gravações, saltos e pilha não as alteram.

### Pilha

A pilha cresce para baixo e `SP` aponta para o último byte empilhado. `PUSH` decrementa e depois grava; `POP` lê e
depois incrementa. Com `SP = 0x6000` no reset, o primeiro `PUSH` grava em `0x5FFF`, o último endereço da RAM.
`CALL` grava o byte **alto** do endereço de retorno em `SP−1` e o **baixo** em `SP−2`, de modo que na memória
fica em little-endian (`[SP] = baixo`, `[SP+1] = alto`). O endereço de retorno é o da instrução seguinte ao `CALL`.

## Ciclo de busca e execução

Cada estado da FSM dura 1 ciclo de clock. A memória responde 1 ciclo depois do pedido; por isso a unidade de
controle memoriza qual memória respondeu (`mem_src`) para escolher a fonte do `BUS_MUX` no ciclo seguinte.

| Estado | O que faz |
|---|---|
| `S_MAR` | `MAR ← PC` |
| `S_RD` | pede a leitura; `PC ← PC + 1` |
| `S_LD` | `IR.opcode`, `IR.imm_lo` ou `IR.imm_hi` ← byte lido |
| `S_DEC` | após o opcode: `MAR ← PC` por antecipação; vai a `S_RD` (há operando) ou a `S_EXEC` |
| `S_EXEC` | executa em 1 ciclo ou inicia o acesso à memória |
| `S_X1`…`S_X6` | ciclos extras de `LDA/STA/LDB`, `PUSH/POP`, `CALL`, `RET` |
| `S_HALT` | `HLT`: só o reset sai |

Uma instrução de 1 byte com execução simples leva 5 ciclos. O 1º byte de operando acrescenta 2 ciclos (`S_RD`,
`S_LD`) e o 2º acrescenta 3 (`S_MAR`, `S_RD`, `S_LD`): daí 7 ciclos para `LDI A,n` e 10 para um salto.

## Mapa de memória (16 bits)

| Faixa | Alvo | Observações |
|---|---|---|
| `0x0000–0x0FFF` | **ROM 4 KB** | vetor de reset em `0x0000`; escrever aqui não tem efeito |
| `0x4000–0x5FFF` | **RAM 8 KB** | sem reset (o conteúdo sobrevive a um reset da CPU); pilha no topo |
| `0x8000–0x87FF` | **VRAM 2 KB** | texto 40×30 usa `0x8000–0x84AF` |
| `0xF000–0xF007` | **E/S** | ver tabela abaixo |
| demais | nenhum | leitura devolve `0x00`; escrita é ignorada |

O decodificador (`address_decoder_v2`) liga um alvo por vez, só quando há pedido de leitura ou escrita.

## Registradores de E/S

| Endereço | Nome | Leitura | Escrita |
|---|---|---|---|
| `0xF000` | `UART_DATA` | último byte recebido (e **limpa** RX_VALID e FRAMING_ERROR) | envia o byte, se `TX_READY = 1` |
| `0xF001` | `UART_STATUS` | bit0 `RX_VALID`, bit1 `TX_READY`, bit2 `FRAMING_ERROR` | ignorada |
| `0xF002` | `GPIO_IN` | teclas e chaves (sincronizadas) | ignorada |
| `0xF003` | `GPIO_OUT` | valor atual dos LEDs | define os LEDs |
| `0xF004` | `PS2_DATA` | último scancode (e **limpa** PS2_VALID e PS2_ERROR) | ignorada |
| `0xF005` | `PS2_STATUS` | bit0 `PS2_VALID`, bit1 `PS2_ERROR` | ignorada |
| `0xF006` | `AUDIO` | valor atual do DAC | define o DAC de 8 bits |
| `0xF007` | `VIDEO_CTRL` | bit7 `VBLANK`; bits 5:0 = `{fundo, texto}` | bits 2:0 cor do texto, 5:3 cor do fundo |

Cada acesso à E/S dura **um ciclo**. Isso importa porque ler `UART_DATA` ou `PS2_DATA` consome o dado.
Se dois bytes chegarem sem leitura entre eles, o mais recente prevalece (não há aviso de overrun).

### Vídeo de texto

- Tela VGA 640×480 a 60 Hz, **40 colunas × 30 linhas**; cada célula tem 16×16 pixels (fonte 8×8 ampliada 2×).
- O caractere da coluna `c` e linha `l` fica em `0x8000 + l × 40 + c` (um byte, código de 0 a 255).
- Códigos `0x20–0x7E`: ASCII. Códigos `0x80–0x95`: gráficos próprios (blocos, comida, corpo e cabeça da cobra, bordas).
- Cores de 1 bit por canal (`{R,G,B}`): padrão texto verde (`010`) sobre fundo preto (`000`).
- `VBLANK` (bit 7 de `VIDEO_CTRL`) vale 1 nas linhas fora da área visível: serve para sincronizar o jogo a 60 Hz.
- A VRAM começa cheia de espaços (`0x20`).

### Teclado PS/2

O receptor entrega os bytes **brutos** do conjunto de scancodes 2 (inclusive os prefixos `0xF0` = tecla solta e
`0xE0` = tecla estendida); a decodificação é feita em software. Verifica start, paridade ímpar e stop.

## Painel frontal e passo a passo

`step_control` permite, sem gatear o clock (um único domínio de clock), congelar a CPU:

| `run_sw` | `instr_sw` | Comportamento |
|---|---|---|
| 1 | — | executa livre |
| 0 | 0 | cada aperto de `step_btn` libera **1 ciclo** |
| 0 | 1 | cada aperto libera **1 instrução** (para no início da seguinte) |

O botão passa por debounce. Os LEDs mostram `MAR[15:0]` (barramento de endereços), `DBUS[7:0]` (dados), o estado
da FSM (4 bits) e o LED de `HALT`.

## Montador e exemplo

`sw/tools/asm.py` monta a ISA v2 e gera a imagem da ROM em VHDL, Intel HEX e listagem. Aceita rótulos, `ORG`,
`EQU`, `DB`, `DW`, `DS`, e expressões com `+`/`-` e `<`/`>` (byte baixo/alto).

```bash
python3 sw/tools/asm.py sw/selftest/selftest_v2.asm --rom-pkg hw/v2/memory/rom_image_pkg.vhd --lst saida.lst
```

Exemplo (testado no sistema simulado: a string sai pela UART e a CPU para no `HLT`), de `sw/examples/hello.asm`:

```asm
UART_DATA  EQU 0xF000
UART_STAT  EQU 0xF001

        ORG 0x0000
        LDI HL,msg              ; HL aponta para o primeiro caractere
next:   LDA (HL)                ; A = caractere
        LDI B,0
        CMP                     ; é o zero final?
        JZ fim
espera: LDA UART_STAT           ; espera a UART ficar livre (TX_READY, bit 1)
        LDI B,2
        AND
        JZ espera
        LDA (HL)                ; A foi alterado pelo teste: relê o caractere
        STA UART_DATA
        INC HL
        JMP next
fim:    HLT

msg:    DB "Ola, After Clock!", 13, 10, 0
```

## Verificação

- `hw/run_tests.sh` roda 16 testbenches no Questa (9 da v1 e 7 da v2: datapath, memórias, PS/2, E/S, vídeo,
  sistema completo e topo da FPGA). O de vídeo compara a saída pixel a pixel (1,69 milhão de amostras) com uma
  imagem calculada de forma independente.
- O autoteste `sw/selftest/selftest_v2.asm` (415 bytes) roda do reset ao `HLT` no computador completo e cobre
  todas as classes de instrução, `CALL`/`RET` para endereços acima de `0xFF`, pilha, ponteiro HL, VRAM e E/S.
- **Teste de mutação:** 15 defeitos injetados na unidade de controle e no pacote da ISA (saltos com a flag errada,
  `CMP` gravando em A, `RET` trocando os bytes, etc.); o autoteste detectou os 15.
- `python3 -m unittest sw/tools/test_asm.py` testa o montador.
- Síntese no Quartus (Cyclone IV E EP4CE6E22C8): **868 elementos lógicos (14%)**, 394 registradores,
  **147 Kbit de memória (53%)**, 67 pinos, **Fmax ≈ 65 MHz** (folga de 4,6 ns a 50 MHz).

## Limitações conhecidas

- Sem interrupções: a E/S é por *polling*.
- Sem soma de 16 bits nem `ADC`: contas com endereços usam `INC/DEC HL` em laço.
- O mapa de pinos físicos (`.qsf`) ainda depende do pinout da placa.
- A fonte de vídeo tem só caracteres de 8×8 ampliados (sem cores por caractere).

## Créditos

A fonte `hw/v2/video/font_rom_8x8.vhd` (glifos `0x20–0x7E`) vem de `font8x8_basic`, de Daniel Hepper, em domínio
público, derivada das fontes VGA públicas de Marcel Sondaar / IBM (<https://github.com/dhepper/font8x8>). Os
gráficos `0x80–0x95` são do projeto. O arquivo é gerado por `sw/tools/gen_font.py`.
