# Guia de estudos — dominar a arquitetura do After Clock

> Objetivo: ao final você consegue explicar, sem consultar, **como a máquina executa uma instrução do reset até o resultado**, justificar cada decisão de projeto e responder perguntas na Mostra e no artigo.
> Tudo aqui se refere à **CPU v2** (dados de 8 bits, endereços de 16 bits). A v1 é o plano B e serve de aquecimento.
> Respostas dos exercícios estão no fim de cada seção. **Tente antes de olhar.**
> Convenção: *(implementado)* existe no repositório e passa nos testes; *(planejado)* ainda não existe.

## Como usar este guia

1. Siga a ordem das seções 1 a 8. Cada uma termina com perguntas de autoavaliação.
2. Estude **com os arquivos abertos** (a seção 9 dá a ordem de leitura do VHDL).
3. A seção 11 é um calendário sugerido até a chegada da placa (9 a 19/11).
4. Anote suas dúvidas em um arquivo à parte. Dúvida registrada vira pergunta para mim ou para o professor.

---

## 1. Base: números, bytes e hexadecimal

**Conceitos**
- **Bit** guarda 0 ou 1. **Byte** = 8 bits = 256 valores (0 a 255, `0x00` a `0xFF`).
- **Hexadecimal:** cada dígito representa 4 bits. `0x4001` = `0100 0000 0000 0001`.
- **Complemento de dois:** forma de representar números negativos em 8 bits. `0xFF` sem sinal vale 255; com sinal vale −1. A ULA soma igual nos dois casos; o que muda é a leitura (flags **C** para sem sinal, **V** para com sinal).
- **Little-endian:** um valor de 16 bits fica na memória com o **byte baixo primeiro**. `0x4001` vira `01 40`.
- **Dados de 8 bits, endereços de 16 bits:** cada posição guarda 1 byte; há 2¹⁶ = 65.536 posições. Os registradores de 16 bits (PC, MAR, HL, SP) só guardam **endereços**. Ver `notes/isa-v2.md`.

**Exercícios**
1. Escreva `0x4001` em binário e `1000` em hexadecimal. Como `1000` ficaria na memória em little-endian?
2. Quantas posições de memória um endereço de 12 bits alcança? E de 13 bits? (Relacione com a ROM de 4 KB e a RAM de 8 KB.)

**Respostas**
1. `0100 0000 0000 0001`. `1000` = `0x03E8`; na memória: `E8 03`.
2. 2¹² = 4.096 (a ROM) e 2¹³ = 8.192 (a RAM). O decodificador usa os bits altos para escolher o dispositivo; os baixos escolhem a posição dentro dele.

---

## 2. Base: lógica digital e VHDL

**Conceitos**
- **Combinacional:** a saída depende só das entradas (mux, decodificador, ULA).
- **Sequencial:** guarda estado e muda só na **borda de subida do clock** (registradores, contadores, FSM).
- **Clock de 50 MHz** = 20 ns por ciclo. **Reset síncrono, ativo em ‘1’:** só vale na borda do clock.
- **VHDL descreve circuito, não programa.** `entity` é a caixa, `architecture` o interior, `signal` um fio ou registrador. Dentro de `process (clk)`, `x <= valor` só vale **depois** da borda. Todos os registradores mudam juntos.
- **FSM** (máquina de estados): a unidade de controle. Em cada ciclo está em um estado e decide o próximo.
- **Multiplexador (mux):** escolhe uma entre várias fontes. É assim que o barramento de dados é compartilhado, sem *tri-state* interno.

**Autoavaliação**
- Por que um `process` com `rising_edge(clk)` vira flip-flops e um `with … select` vira só portas lógicas?
- O que acontece se dois registradores lerem o mesmo sinal na mesma borda em que ele muda?

(O segundo ponto é a chave de tudo: cada um lê o valor **de antes** da borda.)

---

## 3. A arquitetura em uma página

```
                    ADDR_SEL
 PC ─┐                  │
 HL ─┼─► ADDR_MUX ─► MAR ─► (endereço de 16 bits) ─► decodificador ─► ROM / RAM / VRAM / E/S
 SP ─┤                                                  │
 IMM16 (do IR) ─┘                                       ▼
                                      dados de 8 bits ▲ ▼
 A ◄──►┐                                                │
 B ◄───┼──────────────  DBUS (8 bits)  ◄─ BUS_MUX ◄─────┘  (9 fontes, escolhidas por BUS_SEL)
 IR ◄──┤                      ▲
 ULA ──┘                      │
                    Unidade de controle (FSM): decide TODOS os sinais, ciclo a ciclo
```

**Duas ideias a fixar**
1. **Dois caminhos:** endereços (16 bits) vão do `ADDR_MUX` ao MAR e às memórias; dados (8 bits) usam o DBUS. O endereço não passa pelo DBUS.
2. **A unidade de controle é o único “cérebro”.** Todo o resto é obediente: se o sinal `load_a` está ligado, A carrega o que estiver no DBUS naquele ciclo. Quem decide quem fala no DBUS é o `BUS_SEL`.

**Tabela dos componentes (arquivos em `hw/v2/`)**

| Bloco | Função em uma frase | Arquivo |
|---|---|---|
| PC | endereço da próxima instrução; soma 1, carrega 16 bits (salto) ou por bytes (`RET`) | `cpu/program_counter16.vhd` |
| MAR | endereço enviado às memórias | `cpu/memory_address_register16.vhd` |
| ADDR_MUX | escolhe PC, HL, SP ou IMM16 como endereço | `cpu/addr_mux.vhd` |
| IR | opcode + até 2 bytes de operando (`imm_lo`, `imm_hi`) | `cpu/instruction_register3.vhd` |
| A, B | registradores de dados de 8 bits | `../cpu/register_a.vhd`, `register_b.vhd` |
| HL | ponteiro de 16 bits | `cpu/register_hl.vhd` |
| SP | ponteiro da pilha (reset `0x6000`) | `cpu/stack_pointer.vhd` |
| ULA | ADD, SUB, AND, OR, XOR, NOT, SHL, SHR + flags | `cpu/alu_v2.vhd` |
| BUS_MUX | escolhe a fonte do DBUS | `cpu/bus_mux_v2.vhd` |
| Unidade de controle | FSM de 12 estados | `cpu/control_unit_v2.vhd` |
| Passo a passo | congela a CPU com o sinal `ce` | `cpu/step_control.vhd` |
| Decodificador | liga ROM, RAM, VRAM ou E/S | `memory/address_decoder_v2.vhd` |
| Memórias | ROM 4 KB, RAM 8 KB, VRAM 2 KB | `memory/` |
| E/S | UART, GPIO, PS/2, áudio, controle de vídeo | `io/io_peripherals_v2.vhd` |
| Vídeo, PS/2 | **fase 2**, implementados e simulados | `video/`, `io/ps2_rx.vhd` |
| Topo e sistema | ligação de tudo | `cpu_system_v2.vhd`, `../after_clock_hw_top.vhd` |

**Autoavaliação (responda em voz alta)**
- Por que os endereços não passam pelo DBUS?
- Quem decide que A vai carregar um valor neste ciclo?
- Para que serve o `ADDR_MUX`? Por que não havia na v1?

---

## 4. Instruções, tamanhos e flags

**Codificação:** os 2 bits altos do opcode dizem quantos bytes de operando seguem: `00` → 0, `01` → 1, `10` → 2 (little-endian), `11` → reservado (age como NOP). A tabela completa está em `notes/isa-v2.md` e na aba Arquitetura de `docs/index.html`.

**Flags (Z, C, N, V)**
- **Z:** resultado igual a 0. **N:** bit 7 do resultado. **C:** vai-um (no `SUB`/`CMP`, `C = 1` significa *sem empréstimo*, isto é, A ≥ B sem sinal). **V:** estouro em complemento de dois.
- Só as instruções de ULA mudam as flags. `AND`, `OR`, `XOR`, `NOT`, `SHL`, `SHR` deixam **V = 0**; `SHL` e `SHR` colocam em **C** o bit que saiu.
- Os saltos condicionais olham as flags **do último cálculo**: `JZ` (Z=1), `JNZ` (Z=0), `JC` (C=1), `JN` (N=1).

**Exercícios (calcule antes de conferir)**
1. Codifique em bytes: `STA 0x4000`, `LDI B,2`, `JNZ 0x0010`, `LDI HL,0x8000`, `CALL 0x0100`, `SHL`.
2. `A=0xFF`, `B=0x01`, `ADD`: quanto vale A e quais as flags?
3. `A=3`, `B=5`, `CMP`: quanto vale A depois? Quais as flags? `JC` salta?
4. `A=0x80`, `B=0x01`, `SUB`: resultado e flags? Por que V=1?
5. `A=0x81`, `SHL`: resultado e carry?

**Respostas**
1. `81 00 40` · `41 02` · `92 10 00` · `83 00 80` · `98 00 01` · `27`.
2. A = `0x00`; Z=1, C=1, N=0, V=0 (−1 + 1 = 0 sem estouro com sinal).
3. A continua 3 (CMP não grava). 3 − 5 = `0xFE`: Z=0, **C=0** (houve empréstimo), N=1, V=0. `JC` **não** salta.
4. `0x7F`; Z=0, C=1, N=0, **V=1**: −128 − 1 = −129 não cabe em 8 bits com sinal.
5. `0x02`, carry = 1 (o bit 7 antigo).

---

## 5. O ciclo de máquina, passo a passo

Esta é a seção mais importante: o que você vai mostrar no painel frontal.

**Os estados da busca (um ciclo de clock cada)**

| Estado | O que faz |
|---|---|
| `S_MAR` | MAR ← PC (pelo `ADDR_MUX`) |
| `S_RD` | pede a leitura à memória e **PC ← PC + 1** |
| `S_LD` | o byte chegou (a memória responde 1 ciclo depois); guarda no IR: opcode, depois `imm_lo`, depois `imm_hi` |
| `S_DEC` | depois do opcode: olha `opcode[7:6]`. Se há operando, já faz MAR ← PC e volta a `S_RD` |
| `S_EXEC` | executa (ou inicia `S_X1…S_X6`) e volta a `S_MAR` |

**Sequências que você deve saber de cor** (conferidas contra a FSM e contra os ciclos medidos)

| Instrução | Estados | Ciclos |
|---|---|---|
| `ADD` (1 byte) | MAR, RD, LD, DEC, **EXEC** | 5 |
| `LDI A,5` | MAR, RD, LD, DEC, RD, LD, **EXEC** | 7 |
| `JMP end` | busca de 3 bytes (9 ciclos) + **EXEC** (PC ← imm16) | 10 |
| `STA end` | busca de 3 bytes (9) + EXEC (MAR ← imm16) + X1 (grava A) | 11 |
| `LDA end` | busca de 3 bytes (9) + EXEC (MAR ← imm16) + X1 (lê) + X2 (A ← dado) | 12 |
| `PUSH A` | busca (4) + EXEC (SP−1) + X1 (MAR ← SP) + X2 (grava A) | 7 |
| `POP A` | busca (4) + EXEC (MAR ← SP) + X1 (lê) + X2 (A ← dado, SP+1) | 7 |
| `CALL end` | busca de 3 bytes (9) + EXEC (SP−1) + X1 (MAR←SP) + X2 (grava PC alto) + X3 (SP−1) + X4 (MAR←SP) + X5 (grava PC baixo) + X6 (PC ← end) | 16 |
| `RET` | busca (4) + EXEC (MAR←SP) + X1 (lê) + X2 (PC baixo, SP+1) + X3 (MAR←SP) + X4 (lê) + X5 (PC alto, SP+1) | 10 |

**Por que a leitura demora 1 ciclo?** As memórias são síncronas: o dado só aparece **no ciclo seguinte** ao pedido. Por isso `S_RD` pede e `S_LD` recebe. A unidade de controle guarda de qual memória pediu (`mem_src`) para escolher a fonte do BUS_MUX no ciclo seguinte.

**Por que cada acesso à E/S dura um ciclo?** Ler `UART_DATA` ou `PS2_DATA` **consome** o dado. Um acesso de dois ciclos o consumiria duas vezes.

**Exercício**
1. Faça, num papel, a tabela de ciclos de `LDA 0x4001`: para cada ciclo, o estado, o valor do PC, o valor do MAR e o que está no DBUS. Considere `A=0`, RAM[`0x4001`] = `0x2A` e a instrução em `0x0010`.
2. Por que o `CALL` dura 16 ciclos e o `JMP` 10? O que o `CALL` faz a mais?
3. Quantas instruções por segundo a 50 MHz, se cada uma levasse 10 ciclos?

**Respostas**
1. Resumo: ciclos 1–3 lêem o opcode em `0x0010` (`0x80`); PC passa a `0x11`. 4: `S_DEC` carrega MAR com `0x11`. 5–6 lêem `imm_lo` (`0x01`), PC=`0x12`. 7–9 (`S_MAR`, `S_RD`, `S_LD`) lêem `imm_hi` (`0x40`), PC=`0x13`. 10 (`S_EXEC`): MAR ← `0x4001`. 11 (`S_X1`): pede a leitura da RAM. 12 (`S_X2`): DBUS = `0x2A`, A ← `0x2A`. Total 12.
2. O `CALL` empilha o endereço de retorno em duas gravações de 1 byte (mais o ajuste do SP e do MAR em cada uma) antes de saltar.
3. 50.000.000 ÷ 10 = 5 milhões por segundo.

---

## 6. Memória e E/S

**Mapa de memória** *(implementado)*

| Faixa | Alvo |
|---|---|
| `0x0000–0x0FFF` | ROM 4 KB (só leitura; vetor de reset em `0x0000`) |
| `0x4000–0x5FFF` | RAM 8 KB (programas, dados; **pilha** no topo) |
| `0x8000–0x87FF` | VRAM 2 KB (fase 2) |
| `0xF000–0xF007` | E/S (8 registradores) |
| demais | leitura devolve `0x00`, escrita ignorada |

**Registradores de E/S (resumo):** `F000` UART_DATA · `F001` UART_STATUS (bit0 RX_VALID, bit1 TX_READY, bit2 FRAMING_ERROR) · `F002` GPIO_IN · `F003` GPIO_OUT · `F004` PS2_DATA · `F005` PS2_STATUS · `F006` AUDIO · `F007` VIDEO_CTRL.

**Pilha:** cresce para baixo a partir de `0x6000`. O primeiro `PUSH` grava em `0x5FFF`. O `CALL` guarda o endereço de retorno em **little-endian**: o byte baixo fica no endereço mais baixo.

**Exercícios**
1. Para cada endereço, diga qual dispositivo responde: `0x4A10`, `0x1000`, `0x8000`, `0xF003`, `0xF008`, `0x5FFF`, `0x6000`.
2. O SP vale `0x6000`. Um `CALL 0x0100` está em `0x0010`. Qual é o endereço de retorno? O que fica na memória e quanto vale o SP?
3. Por que o programa precisa ler `UART_STATUS` antes de enviar um caractere?

**Respostas**
1. RAM · nenhum (devolve `0x00`) · VRAM · GPIO_OUT · nenhum · RAM · nenhum.
2. A instrução tem 3 bytes, então o retorno é `0x0013`. `[0x5FFF] = 0x00` (alto), `[0x5FFE] = 0x13` (baixo); SP = `0x5FFE`.
3. A UART demora para enviar um byte; se você escrever antes de `TX_READY = 1`, o byte é perdido.

---

## 7. UART e a comunicação com o notebook

**Formato 8N1:** 1 bit de start (0), 8 bits de dados (**bit menos significativo primeiro**), 1 bit de stop (1). Em repouso a linha fica em 1.
**Temporização:** `CLKS_PER_BIT = 50.000.000 ÷ baud`. A 9600 baud são 5208 ciclos por bit; um byte (10 bits) dura cerca de 1,04 ms.
**Polling:** a CPU não tem interrupções, então pergunta com `LDA UART_STATUS` e testa os bits antes de ler ou escrever. O receptor guarda **um byte só**; se outro chegar antes de você ler, o antigo é perdido e **não há aviso** (só o bit de erro de formato).

**Terminal do notebook (fase 1, planejado):** o notebook roda um terminal serial (por exemplo `picocom -b 9600 /dev/ttyUSB0`). A “tela” do Snake é feita com **sequências ANSI** enviadas como texto:

| Sequência | Efeito |
|---|---|
| `ESC [ 2 J` | limpa a tela |
| `ESC [ linha ; coluna H` | move o cursor (linha e coluna começam em 1) |
| `ESC [ ? 25 l` | esconde o cursor |

`ESC` é o byte `0x1B`. As setas do teclado chegam como `ESC [ A` (cima), `B` (baixo), `C` (direita) e `D` (esquerda): **três bytes seguidos**.

**Exercícios**
1. A 115200 baud, quantos ciclos de clock dura um bit e um byte? Quantas instruções (de uns 8 ciclos) cabem no tempo de um byte?
2. Por que 3 bytes seguidos de uma seta podem ser um problema para o receptor de 1 byte? Cite duas soluções.
3. Que sequência move o cursor para a linha 6, coluna 11, e desenha um `#`?

**Respostas**
1. 50.000.000 ÷ 115.200 ≈ 434 ciclos por bit; um byte ≈ 4.340 ciclos ≈ 86,8 µs. Cabem uns 540 instruções.
2. Se o programa estiver ocupado e não ler o primeiro byte antes do segundo chegar, perde-se um. Soluções: conferir o RX enquanto espera o TX; usar teclas de 1 byte (WASD); acrescentar um FIFO pequeno em hardware.
3. `ESC [ 6 ; 11 H #` (bytes: `1B 5B 36 3B 31 31 48 23`).

---

## 8. O software que falta (para você projetar e dominar)

*(planejado)* Os três programas da fase 1. Não existem ainda; esta seção é o roteiro.

**8.1 Bootloader (ROM, `0x0000`)**
Inicializa a pilha (`LDI SP,0x6000` já é o padrão do reset), a UART e o GPIO, escreve o banner e salta para o monitor.

**8.2 Rotinas do sistema (tabela de saltos fixa na ROM)**
`putc`, `getc`, `puts`, `gotoxy`, `tone`, `delay`. Os programas chamam por `CALL` a endereços fixos, então o monitor pode mudar sem quebrar os programas.

**8.3 Monitor**
Laço de leitura de comando. Comandos de uma letra: `L` carregar, `G` executar, `D` despejar, `M` modificar, `?` ajuda. Precisa de **rotinas de apoio**: imprimir um byte em hexadecimal, ler quatro dígitos hexadecimais e montar um endereço de 16 bits, comparar caracteres.

**8.4 Carregador serial**
Protocolo (a definir por você): endereço de destino (2 bytes), tamanho (2 bytes), dados, **checksum** (soma dos bytes). O monitor confere o checksum e só então grava na RAM e, se pedido, salta (`CALL 0x4000`).

**8.5 Snake**
Estruturas: a cobra como fila de posições (coluna e linha, 1 byte cada), a direção, a comida e o placar. Laço: atraso (`delay`), ler tecla se houver, mover a cabeça, testar colisão, apagar a cauda, desenhar a cabeça. Números acima de 255 (um placar grande) exigem 2 bytes e soma em duas partes, por software.

**Exercícios de projeto**
1. Escreva em português estruturado o laço do monitor (sem assembly) e liste as sub-rotinas de apoio que você precisaria.
2. Quantos bytes tem a mensagem de um movimento do Snake no terminal (apagar a cauda e desenhar a cabeça), supondo posições como `ESC [ 12 ; 34 H` + 1 caractere? A 115200 baud, quanto tempo leva?
3. Defina o formato do pacote do carregador. Que erros ele precisa detectar?

**Respostas (item 2)**
`ESC [ 12 ; 34 H` = 8 bytes (`1B 5B 31 32 3B 33 34 48`) + 1 caractere = 9 bytes; duas posições (cauda e cabeça) ≈ 18 bytes. A 115200 baud: 18 × 86,8 µs ≈ 1,6 ms. A 9600 baud: ≈ 19 ms, ainda aceitável para um jogo.

---

## 9. Como ler o código VHDL (ordem sugerida)

Leia cada arquivo procurando: **entradas, saídas, o que muda na borda do clock**.

1. `v2/cpu/isa_v2_pkg.vhd` e `bus_sel_v2_pkg.vhd`: os nomes (opcodes, fontes do barramento).
2. `v2/cpu/program_counter16.vhd`, `memory_address_register16.vhd`, `addr_mux.vhd`, `instruction_register3.vhd`: o caminho do endereço.
3. `v2/cpu/register_hl.vhd`, `stack_pointer.vhd`, `alu_v2.vhd`, `bus_mux_v2.vhd`: o resto do datapath.
4. `v2/memory/address_decoder_v2.vhd` e `rom_4kx8.vhd`: como a memória responde.
5. **`v2/cpu/control_unit_v2.vhd`**: a FSM. Leia **em duas passagens**: primeiro a parte que muda de estado, depois a que ativa sinais em cada estado.
6. `v2/io/io_peripherals_v2.vhd` e `../io/uart_tx.vhd`, `uart_rx.vhd`.
7. `v2/cpu_system_v2.vhd`: ligações. Siga o `dbus` e o `mar_addr` pelo arquivo.
8. `after_clock_hw_top.vhd`: reset de energização, polaridades, pinos.
9. Depois, os testbenches (`tb_*.vhd`): são a melhor documentação de “o que cada módulo promete”.

**Para ver funcionar**
```bash
hw/run_tests.sh v2                      # roda os 7 testbenches da v2
python3 sw/tools/asm.py sw/examples/hello.asm --lst /tmp/hello.lst   # monta e gera a listagem
cat /tmp/hello.lst                      # endereços, bytes e fonte lado a lado
```
A listagem mostra, instrução por instrução, quais bytes o montador gerou. Compare com a seção 4. Para **ver cada ciclo** (estado, PC, MAR, DBUS, registradores e flags), use o rastreador: `sw/tools/run_asm.sh programa.asm -t 100` (ver `notes/licoes-arquitetura-v2.md`). Formas de onda no Questa ainda não estão configuradas *(planejado)*.

---

## 10. Perguntas que a banca pode fazer (responda sem olhar)

1. Por que dados de 8 bits e endereços de 16 bits? Por que não tudo em 8?
2. O que cada registrador faz (PC, MAR, IR, A, B, HL, SP)?
3. O que é o `ADDR_MUX` e por que ele existe?
4. Descreva a busca de uma instrução de 3 bytes.
5. Como a CPU sabe quantos bytes uma instrução tem?
6. Por que a leitura da memória leva 1 ciclo a mais?
7. O que é `mem_src` e por que a unidade de controle precisa dele?
8. Como funcionam `CALL` e `RET`? Onde fica o endereço de retorno, e em que ordem?
9. Para que servem as flags? Qual a diferença entre C e V?
10. Como o decodificador escolhe ROM, RAM ou E/S?
11. Por que o painel frontal consegue parar a CPU sem mexer no clock?
12. Como o bootloader inicia sozinho depois de desligar e ligar?
13. Como o carregador serial garante que o programa chegou inteiro?
14. Como vocês testaram o hardware antes da placa chegar? O que são os testes de mutação?
15. O que é o plano B (v1) e quando você o adotaria?

**Dicas de resposta**
- (11) A CPU é uma FSM sincronizada ao clock; o sinal `ce` congela o estado e mantém as saídas inativas. O clock continua correndo.
- (12) O programa de boot está na ROM da FPGA, que é configurada a partir da flash (modo AS) quando a placa liga.
- (14) Veja `notes/isa-v2.md` (seção Verificação) e a aba “Glossário e testes” de `docs/index.html`.

---

## 11. Calendário sugerido (26/10 a 19/11)

| Período | Estudar / fazer |
|---|---|
| 26 a 29/10 | **Proposta (prioridade)**. Em paralelo, seções 1 a 4 deste guia |
| 30/10 a 2/11 | Seções 5 e 6: faça os exercícios de ciclo e de memória no papel. Releia `control_unit_v2.vhd` |
| 3 a 8/11 | Seções 7 e 8: projete o monitor e o carregador no papel, depois comece o assembly (com testbench de UART) |
| 9 a 19/11 | Chegada da placa: pinout, autoteste nos LEDs, eco pela serial (seção 12) |
| 20/11 a 9/12 | Monitor e carregador na placa, Snake, painel na protoboard |

---

## 12. Quando a placa chegar: o que conferir

- **Chip e flash:** o EP4CE6E22C8N (e o chip de flash: EPCS16 ou EPCS4) está no `.qsf` e na gravação.
- **Pinos e polaridades:** `reset_n` ativo em ‘0’? LEDs acendem com ‘0’ ou ‘1’ (`LED_ACTIVE_LOW`)? O autoteste só passa se tudo estiver certo.
- **Primeiro teste:** o autoteste acende os marcadores `01` a `0A` e termina em `0xA5` em `GPIO_OUT`. Os 4 LEDs da placa mostram só os 4 bits baixos.
- **Serial:** loopback do adaptador (pinos 2 e 3) e depois eco pela FPGA. Se TX/RX estiverem trocados, inverta os pinos no `.qsf`.
- **Pinos não usados:** configure como “entrada em tri-state” no Quartus. As portas de VGA e PS/2 que ficarem sem pino (fase 1) devem ser marcadas como pino virtual no `.qsf` (`set_instance_assignment -name VIRTUAL_PIN ON -to vga_hs`, etc.) ou removidas do topo, para o Quartus não ligá-las a pinos que vão a outros chips da placa. *(planejado; ainda não aplicado ao `.qsf`)*

---

## 13. Leituras e vídeos (referências a confirmar)

*Citações de memória, sem links: confirme título e edição antes de citar no artigo.*
- Malvino, A. P.; Brown, J. A. *Digital Computer Electronics*, 3. ed., cap. 10 (SAP-1). Já citado no projeto.
- Harris, D.; Harris, S. *Digital Design and Computer Architecture* (arquitetura de computadores, FSMs, memória).
- Chu, P. P. *FPGA Prototyping by VHDL Examples* (VHDL em FPGA, UART, VGA).
- Série de vídeos “8-bit computer” de Ben Eater (CPU de 8 bits com barramento, passo a passo).
- Manuais do Z80 e do 6502 (outras CPUs de 8 bits com endereços de 16 bits).
- Intel/Altera, *Cyclone IV Device Handbook* (recursos do EP4CE6).

---

## 14. Mapa de onde está cada coisa

| Quero… | Veja |
|---|---|
| A tabela completa de instruções e ciclos | `notes/isa-v2.md` |
| Os diagramas | `notes/C1AOP - Desenho arquitetural - revisado.drawio` (1ª página = v2) |
| A documentação interativa | `docs/index.html` (alternador v2/v1) |
| Cada bloco em detalhe | `notes/componentes-hardware-fpga.md` |
| A proposta | `notes/proposta-garagem.md` |
| O que comprar | `notes/lista-de-compras.md` |
| Rodar os testes | `hw/run_tests.sh`, `python3 -m unittest sw/tools/test_asm.py` |
| Montar um programa | `python3 sw/tools/asm.py <arquivo>.asm --lst x.lst` |
