# Lições de arquitetura — CPU v2

> Aprender a CPU **vendo ela trabalhar**. Cada lição tem um programa pequeno em `sw/licoes/`; você roda, lê o rastreio ciclo a ciclo, e responde perguntas **antes** de ver as respostas.
> Todas as saídas mostradas aqui foram geradas pelo VHDL real na simulação, e as respostas foram conferidas contra elas.
> Complementa `notes/guia-de-estudos.md` (a teoria) e `notes/bootloader-licoes.md` (o software).

## Como rodar

```bash
sw/tools/run_asm.sh sw/licoes/l1_ldi.asm -t 100
```

`-t N` imprime uma linha por ciclo de clock, até `N` ciclos ou até o `HLT`. A bancada lê os sinais internos da CPU sem alterá-la.

## Como ler o rastreio

```
ciclo   estado  PC   MAR  DBUS=fonte        IR A  B  HL   SP   ZCNV sinais ligados
3       S_LD   0001 0000 40=ROM     00 00 00 0000 6000 .... load_opcode
```

| Coluna | O que é |
|---|---|
| `ciclo` | número do ciclo de clock (o `>` marca o início de uma instrução) |
| `estado` | estado da unidade de controle (`S_MAR`, `S_RD`, `S_LD`, `S_DEC`, `S_EXEC`, `S_X1…S_X6`, `S_HALT`) |
| `PC`, `MAR`, `HL`, `SP` | registradores de 16 bits |
| `DBUS=fonte` | o valor no barramento de dados e **quem** o está colocando (`ROM`, `RAM`, `A`, `ULA`, `IMM_LO`, `PC_LO`, `PC_HI`, `nada`) |
| `IR` | o opcode da instrução atual |
| `A`, `B` | registradores de dados |
| `ZCNV` | as flags (uma letra acesa = flag ligada, ponto = desligada) |
| `sinais ligados` | o que a unidade de controle manda fazer **neste ciclo** |

**A regra mais importante:** os valores da linha são os que existem **durante** o ciclo. As ações dos “sinais ligados” só têm efeito na **borda de subida que encerra o ciclo**; por isso o resultado aparece na linha **seguinte**. Exemplo: o `load_a` do ciclo 7 só se vê em `A` no ciclo 8.

---

## Lição 1 — O ciclo de busca *(1 instrução)*

**Arquivo:** `sw/licoes/l1_ldi.asm` (`LDI A,5` e `HLT`). Rode com `-t 12`.

```
1     > S_MAR  0000 0000 00=nada    00 00 00 0000 6000 .... mar_load(PC)
2       S_RD   0000 0000 00=nada    00 00 00 0000 6000 .... pc_inc mem_read
3       S_LD   0001 0000 40=ROM     00 00 00 0000 6000 .... load_opcode
4       S_DEC  0001 0000 00=nada    40 00 00 0000 6000 .... mar_load(PC)
5       S_RD   0001 0001 00=nada    40 00 00 0000 6000 .... pc_inc mem_read
6       S_LD   0002 0001 05=ROM     40 00 00 0000 6000 .... load_imm_lo
7       S_EXEC 0002 0001 05=IMM_LO  40 00 00 0000 6000 .... load_a
8     > S_MAR  0002 0001 00=nada    40 05 00 0000 6000 .... mar_load(PC)
```

**Leia devagar, ciclo a ciclo**
- **Ciclo 1 (`S_MAR`):** o MAR vai receber o PC (`mar_load(PC)`). O MAR ainda vale `0000`.
- **Ciclo 2 (`S_RD`):** o MAR já vale `0000`. A CPU pede a leitura (`mem_read`) e manda o PC somar 1 (`pc_inc`).
- **Ciclo 3 (`S_LD`):** o PC já vale `0001`. A ROM responde com `40` (o opcode de `LDI A`), que aparece no DBUS com fonte `ROM`. O IR guarda (`load_opcode`).
- **Ciclo 4 (`S_DEC`):** o IR já mostra `40`. A CPU vê que `LDI A` tem 1 byte de operando e já prepara o MAR para o próximo byte.
- **Ciclos 5–6:** repete a leitura, agora para o operando. O DBUS mostra `05`, e `load_imm_lo` o guarda.
- **Ciclo 7 (`S_EXEC`):** o DBUS tem `05` vindo do `IMM_LO` (o operando guardado no IR), e `load_a` copia para A.
- **Ciclo 8:** `A` já vale `05`. Começa a próxima instrução.

**Perguntas**
1. Por que a leitura leva 3 ciclos (`S_MAR`, `S_RD`, `S_LD`) em vez de 1?
2. Em que ciclo o PC passa a valer `0001`? Por quê, e não antes?
3. No ciclo 7, quem coloca o `05` no DBUS: a ROM ou o IR?
4. Quantos ciclos dura `LDI A,5`? E o que seria uma instrução de 1 byte?

**Respostas**
1. A memória é síncrona: o endereço entra num ciclo e o dado só sai no seguinte. O `S_MAR` coloca o endereço no MAR, o `S_RD` pede a leitura e o `S_LD` recebe o byte.
2. No ciclo 3. A ação `pc_inc` está ligada no ciclo 2 e só vale na borda que o encerra.
3. O IR (fonte `IMM_LO`). O byte veio da ROM no ciclo 6, foi guardado em `imm_lo`, e agora é reaproveitado.
4. 7 ciclos (ciclos 1 a 7). Uma instrução de 1 byte (como `NOP`) dura 5: `S_MAR`, `S_RD`, `S_LD`, `S_DEC` e `S_EXEC`.

---

## Lição 2 — Instruções de 1, 2 e 3 bytes

**Arquivo:** `sw/licoes/l2_tamanhos.asm`. Rode com `-t 40`.

```
        NOP             ; 1 byte
        LDI A,5         ; 2 bytes
        JMP fim         ; 3 bytes
        LDI A,99        ; nunca executa
fim:    HLT
```

**O que observar:** conte quantos ciclos há entre cada `>` (início de instrução).

| Instrução | Ciclos | Estados |
|---|---|---|
| `NOP` | 5 | MAR, RD, LD, DEC, EXEC |
| `LDI A,5` | 7 | … + RD, LD |
| `JMP fim` | 10 | … + MAR, RD, LD |

No `JMP`, olhe o ciclo 22: `pc_load16` carrega o PC com `0008`, e no ciclo 23 o PC já vale `0008`. A instrução `LDI A,99` (em `0006`–`0007`) **nunca é lida**.

**Perguntas**
1. Como a CPU sabe, no `S_DEC`, se deve ler mais um byte? Olhe a coluna `IR` e os 2 bits mais altos.
2. O `LDI A,99` está na memória. Por que `A` termina valendo `05`?
3. Quantos ciclos teria um programa só de `NOP`s, 100 vezes? E de `JMP`s?

**Respostas**
1. Pelos 2 bits altos do opcode: `00` → 0 operandos, `01` → 1, `10` → 2. `40` = `01…` (1 byte), `90` = `10…` (2 bytes).
2. O `JMP` carregou o PC com o endereço do `HLT`; a CPU nunca leu o `LDI A,99`.
3. 500 ciclos (5 × 100) e 1000 (10 × 100).

---

## Lição 3 — A ULA e as flags

**Arquivo:** `sw/licoes/l3_flags.asm`. Rode com `-t 100` e olhe a coluna `ZCNV`.

```
        LDI A,5      LDI B,3     SUB    ; 5 - 3
        LDI A,3      LDI B,5     SUB    ; 3 - 5
        LDI A,0xFF   LDI B,1     ADD    ; 0xFF + 1
        LDI A,0x80   LDI B,1     SUB    ; -128 - 1
```

**O que acontece** (a flag aparece no ciclo **seguinte** ao `S_EXEC` com `flags_write`):

| Operação | A depois | Flags | Por quê |
|---|---|---|---|
| `5 − 3` | `02` | `.C..` | resultado 2; **C=1 = sem empréstimo** (A ≥ B) |
| `3 − 5` | `FE` | `..N.` | resultado negativo (bit 7); **C=0 = houve empréstimo** |
| `FF + 1` | `00` | `ZC..` | resultado zero (Z) e vai-um (C) |
| `80 − 1` | `7F` | `.C.V` | −128 − 1 não cabe em 8 bits com sinal: **V** (estouro) |

**Perguntas**
1. No `SUB`, o que significa `C=1`? Isso é igual ao `C` do `ADD`?
2. Por que `FF + 1` liga Z e C, mas `80 − 1` liga V e não liga Z?
3. Preveja as flags de `0x7F + 1` e de `4 − 4` (`CMP`). Depois confira (resposta abaixo).
4. Em que ciclo do `ADD` o resultado entra em A? E as flags?

**Respostas**
1. No `SUB`/`CMP`, `C=1` significa **sem empréstimo** (A ≥ B sem sinal). No `ADD`, `C=1` significa **vai-um**. São convenções diferentes na mesma flag.
2. `FF+1 = 00` (zero, e o vai-um sai do bit 7). `80−1 = 7F` (não é zero), e −128 menos 1 estoura o intervalo de −128 a 127.
3. `0x7F + 1 = 0x80`: `..NV` (negativo e estouro, pois 127 + 1 não cabe com sinal). `4 − 4 = 0`: `ZC..` (zero, sem empréstimo), e `CMP` não altera A, que continua 4. (Conferido na simulação.)
4. Os dois na mesma borda: `load_a` e `flags_write` ligam juntos no `S_EXEC`, e aparecem na linha seguinte.

---

## Lição 4 — Memória: escrever e ler a RAM

**Arquivo:** `sw/licoes/l4_memoria.asm`. Rode com `-t 60`.

```
        LDI A,0x2A
        STA 0x4000      ; grava
        LDI A,0         ; apaga A
        LDA 0x4000      ; lê de volta
        HLT
```

```
17      S_EXEC 0005 0004 00=nada    81 2A 00 ... mar_load(IMM16)
18      S_X1   0005 4000 2A=A       81 2A 00 ... mem_write
...
36      S_X1   000A 4000 00=nada    80 00 00 ... mem_read
37      S_X2   000A 4000 2A=RAM     80 00 00 ... load_a
```

**O que observar**
- **Escrita (`STA`):** o `S_EXEC` manda o endereço (do IR, `IMM16`) ao MAR. No `S_X1` o DBUS mostra `2A=A` (A é a fonte) e `mem_write` ativa. O MAR já vale `4000`.
- **Leitura (`LDA`):** `S_X1` pede a leitura; no `S_X2` o dado chega (`2A=RAM`) e `load_a` o copia para A.

> **Aviso:** a RAM não tem valor inicial. Se um programa **ler** uma posição antes de escrevê-la, a simulação mostra `XX` (valor indefinido) no registrador. Nas lições, sempre escrevemos antes de ler. Na FPGA real o conteúdo inicial também não deve ser assumido.

**Perguntas**
1. Por que o `STA` precisa de 11 ciclos e o `LDA` de 12?
2. Nos ciclos de busca, o DBUS mostra `ROM`. No `S_X2` do `LDA`, mostra `RAM`. Quem decide isso?
3. O endereço passa pelo DBUS (de 8 bits)? Por onde ele vai?

**Respostas**
1. Ambos fazem a busca de 3 bytes (9 ciclos), mais `S_EXEC` (manda o endereço ao MAR). O `STA` escreve em `S_X1` (total 11). O `LDA` precisa de mais um ciclo, porque o dado só chega um ciclo depois do pedido: lê em `S_X1` e carrega em `S_X2` (total 12).
2. A unidade de controle memoriza qual memória foi pedida (`mem_src`) e escolhe a fonte do `BUS_MUX` no ciclo seguinte (a coluna `fonte`).
3. Não. O endereço de 16 bits vai pelo `ADDR_MUX` direto ao MAR e às memórias; o DBUS carrega só dados de 8 bits.

---

## Lição 5 — O ponteiro HL

**Arquivo:** `sw/licoes/l5_hl.asm`. Rode com `-t 100`.

```
        LDI HL,0x4000   LDI A,0x11    STA (HL)    ; RAM[4000] = 11
        INC HL          LDI A,0x22    STA (HL)    ; RAM[4001] = 22
        LDI HL,0x4000   LDA (HL)                  ; A = 11
        INC HL          LDB (HL)                  ; B = 22
```

**O que observar** (veja `hl_load16`, `hl_inc` e `mar_load(HL)`):
- `hl_load16` carrega o HL com os 16 bits do IR (`4000`).
- `STA (HL)` usa `mar_load(HL)`: o endereço vem do HL, e **não** do IR. Por isso a instrução tem 1 byte só.
- `INC HL` leva o HL a `4001` (a coluna `HL`, uma linha depois).

**Perguntas**
1. Quantos bytes ocupa `STA (HL)` e quantos `STA 0x4000`? Qual é a vantagem do HL?
2. Num laço que preenche 256 posições, qual forma você usaria?
3. Quanto vale o HL depois de `LDI HL,0x40FF` e `INC HL`?

**Respostas**
1. 1 byte contra 3. O HL permite mudar o endereço sem escrever outra instrução: o mesmo código percorre uma região, andando com `INC HL`.
2. `STA (HL)` com `INC HL`: um laço curto. Com `STA end`, seria uma instrução diferente para cada endereço.
3. `0x4100`. O `+1` propaga o vai-um do byte baixo para o alto.

---

## Lição 6 — A pilha, `CALL` e `RET`

**Arquivo:** `sw/licoes/l6_pilha.asm`. Rode com `-t 80`.

```
        LDI A,0x7E
        PUSH A          ; SP 6000 -> 5FFF ; RAM[5FFF] = 7E
        LDI A,0
        POP A           ; A = 7E de volta
        CALL sub
        HLT
sub:    LDI A,0x55
        RET
```

**PUSH e POP** (colunas `SP` e `MAR`):
```
12      S_EXEC ... 6000 .... sp_dec
13      S_X1   ... 5FFF .... mar_load(SP)
14      S_X2   0003 5FFF 7E=A ... mem_write          <- guarda 7E em 5FFF
...
26      S_EXEC ... 5FFF .... mar_load(SP)
27      S_X1   ... 5FFF .... mem_read
28      S_X2   0006 5FFF 7E=RAM ... load_a sp_inc    <- devolve 7E e sobe o SP
```

**CALL** (endereço de retorno `0009`):
```
38      S_EXEC 0009 ... 6000 .... sp_dec
40      S_X2   0009 5FFF 00=PC_HI ... mem_write      <- byte ALTO do PC em 5FFF
41      S_X3   ...             sp_dec
43      S_X5   0009 5FFE 09=PC_LO ... mem_write      <- byte BAIXO do PC em 5FFE
44      S_X6   ...             pc_load16             <- salta para sub
```

**RET** (desfaz, na ordem inversa):
```
58      S_X2   0009 5FFE 09=RAM ... pc_load_lo sp_inc  <- lê o byte baixo (09)
61      S_X5   0009 5FFF 00=RAM ... pc_load_hi sp_inc  <- lê o byte alto (00)
```

**Perguntas**
1. O `CALL` empilha o endereço `0009`. Quais bytes ficam em `5FFF` e em `5FFE`? O que é “little-endian” aqui?
2. Por que o `CALL` guarda `0009` e não o endereço do próprio `CALL` (`0007`)?
3. Quanto vale o SP depois do `CALL`? E depois do `RET`?
4. O que acontece se uma sub-rotina fizer um `PUSH A` e nunca o `POP`, e depois executar `RET`?

**Respostas**
1. `[5FFF] = 00` (alto) e `[5FFE] = 09` (baixo). Little-endian é o endereço mais baixo (`5FFE`) guardando o byte menos significativo.
2. Porque na hora do `CALL` o PC já aponta para a instrução **seguinte** (o `HLT` em `0009`): ele é o ponto de retorno certo.
3. `5FFE` depois do `CALL` e `6000` depois do `RET`.
4. O `RET` desempilha o byte errado e monta um endereço de retorno lixo. A CPU salta para um lugar qualquer. Por isso cada `PUSH` precisa de um `POP`.

---

## Lição 7 — Um laço

**Arquivo:** `sw/licoes/l7_laco.asm`. Rode com `-t 70`.

```
        LDI A,3
        LDI B,1
laco:   SUB             ; A = A - 1, atualiza Z
        JNZ laco        ; enquanto A != 0, volta
        HLT
```

**O que observar:** o `S_EXEC` do `JNZ` (opcode `92`), três vezes:

```
29      S_EXEC 0008 0007 ... 92 02 01 ... .C.. pc_load16   <- A=2, Z=0: salta
44      S_EXEC 0008 0007 ... 92 01 01 ... .C.. pc_load16   <- A=1, Z=0: salta
59      S_EXEC 0008 0007 ... 92 00 01 ... ZC..             <- A=0, Z=1: NÃO salta
```

Nas duas primeiras o `pc_load16` aparece; na terceira, não, e o PC segue para o `HLT`.

**Perguntas**
1. O que `JNZ` olha para decidir? Em que ciclo essa informação foi gravada?
2. Quantos ciclos tem uma volta do laço (do `SUB` ao `SUB` seguinte)? E o programa inteiro?
3. Troque `LDI A,3` por `LDI A,0`. Preveja o que acontece (primeira volta: `0 − 1 = FF`).

**Respostas**
1. A flag Z, gravada pelo `SUB` (`flags_write`), que o `JNZ` lê na volta seguinte.
2. Uma volta com salto: 5 (`SUB`) + 10 (`JNZ`) = 15 ciclos (ciclo 19 → 34 → 49). O programa roda 64 ciclos.
3. `0 − 1 = FF`, e Z=0, então o laço só termina quando A voltar a ser zero, depois de 255 voltas. Rodado na simulação: a CPU parou com 3859 ciclos (255 voltas de 15 ciclos mais o início), contra 64 do programa original.

---

## Lição 8 — O mapa de memória

**Arquivo:** `sw/licoes/l8_mapa.asm`. Rode com `-t 130`.

```
        STA 0x0000   LDA 0x0000   ; ROM:  tenta escrever e ler
        STA 0x2000   LDA 0x2000   ; endereço sem memória
        STA 0x4000   LDA 0x4000   ; RAM
```

**O que acontece**

| Endereço | Escrevi `99`, o que a leitura devolve | Por quê |
|---|---|---|
| `0x0000` (ROM) | `40` (o primeiro byte do programa) | a ROM ignora escritas |
| `0x2000` (nada) | `00` | sem memória ali, o DBUS fica em zero (`00=nada`) |
| `0x4000` (RAM) | `99` | RAM guarda |

No rastreio, os `LDA` ficam assim: `0x0000` → `40=ROM`, `0x2000` → `00=nada`, `0x4000` → `99=RAM`.

**Perguntas**
1. Por que a leitura de `0x0000` devolve `40` e não `99`?
2. A CPU dá algum erro ao ler `0x2000`? Como o programa saberia que não há memória ali?
3. Em que região colocar uma variável? Por que não na ROM?

**Respostas**
1. A ROM só responde à leitura; a escrita é ignorada. `40` é o opcode do primeiro `LDI A,0x99` do programa.
2. Não há erro: devolve `00`. O programa não tem como saber, e é por isso que o mapa de memória precisa ser conhecido de antemão.
3. Na RAM (`0x4000–0x5FFF`). A ROM não grava, e a pilha também fica na RAM (no topo).

---

## Revisão final: responda sem olhar

1. Descreva, ciclo a ciclo, `LDA 0x4001`.
2. O que a unidade de controle faz no `S_DEC`? Por que ele existe?
3. Por que a CPU tem dois caminhos, um de endereços de 16 bits e um de dados de 8?
4. O que `mem_src` resolve?
5. Como `CALL`/`RET` usam a pilha? Quantos ciclos cada um leva?
6. Qual é a diferença entre `C` no `ADD` e no `SUB`?
7. Como o painel frontal consegue parar a CPU “no meio” de uma instrução?

**Dica da 7:** o sinal `ce` congela a unidade de controle, que não muda de estado e mantém as saídas inativas. O clock continua correndo.

## Exercícios livres

1. Escreva um programa que preencha `0x4000–0x4003` com `0xAA` usando HL e confira no rastreio os 4 `mem_write`.
2. Escreva uma sub-rotina `dobra` que faz `A = A + A` e chame-a duas vezes seguidas. Use o rastreio para ver o endereço de retorno na pilha.
3. Faça um programa com `CALL` aninhado (uma sub-rotina que chama outra). Quanto vale o SP no ponto mais fundo?
4. Compare no rastreio `LDA 0x4000` e `LDA (HL)`: quantos ciclos economiza o segundo, e por quê? (Resposta, medida no rastreio: 12 contra 7. O `LDA (HL)` tem 1 byte, então a busca pula as duas leituras do endereço; só que o `LDI HL` anterior custa 10, então o HL só compensa quando o ponteiro é reaproveitado.)
