# Bootloader e monitor — lições

> Roteiro para escrever, **aprendendo**, o software que roda na ROM. Cada lição tem: um objetivo, o que muda no código, como rodar na simulação, perguntas e exercícios. O código fica em `sw/boot/`.
> Convenção: *(feito)* existe e roda na simulação; *(a fazer)* ainda não existe.

## Como rodar qualquer programa na CPU simulada

```bash
sw/tools/run_asm.sh sw/boot/boot.asm -l /tmp/boot.lst
```

O script monta o `.asm`, compila a CPU em uma pasta temporária (a ROM do projeto **não** é alterada) e mostra o que o programa escreve na UART, linhas começando com `TX>`. Leva uns 3 segundos.

| Opção | Para quê |
|---|---|
| `-l arq.lst` | grava a **listagem**: endereço, bytes e fonte lado a lado (a melhor forma de entender o que o montador gerou) |
| `-i arq.txt` | "digita" as linhas do arquivo na UART de entrada, cada uma seguida de Enter (para testar o que o programa **lê**) |
| `-n N` | limite de ciclos de clock (padrão 3.000.000) |
| `-b N` | ciclos de clock por bit da UART (padrão 16; a placa real usa 5208 a 9600 baud) |
| `-g N` | pausa, em bits, entre os caracteres digitados (padrão 30) |
| `-t N` | rastreia os `N` primeiros ciclos (estado, PC, MAR, DBUS, A, B, HL, SP, flags). Ver `notes/licoes-arquitetura-v2.md` |
| `-f M` | com `-t`, começa o rastreio no ciclo `M` |

No fim, a bancada informa se a CPU parou (`HLT`) e em quantos ciclos, ou se o limite acabou (programa esperando entrada ou preso num laço).

## Roteiro

| # | Lição | Resultado | Estado |
|---|---|---|---|
| 1 | O menor bootloader | banner pela serial; pilha, `CALL`/`RET`, polling | *(feito)* |
| 2 | Receber caracteres (`getc`) e ecoar | o que você digita volta | *(a fazer)* |
| 3 | Imprimir um byte em hexadecimal | rotina que o monitor usará o tempo todo | *(a fazer)* |
| 4 | Ler uma linha e reconhecer comandos | monitor com `?` | *(a fazer)* |
| 5 | Comandos `D` (despejar) e `M` (modificar) | ler/escrever 16 bits de endereço digitados | *(a fazer)* |
| 6 | Carregador serial com checksum e `G` (executar) | enviar um programa do PC para a RAM e rodá-lo | *(a fazer)* |
| 7 | Tabela de chamadas do sistema | `putc`, `getc`, `puts`... em endereços fixos | *(a fazer)* |
| 8 | Gravar na ROM do projeto | adaptar `tb_cpu_system_v2` e `tb_top`, sintetizar | *(a fazer)* |

---

## Lição 1 — O menor bootloader *(feito)*

**Objetivo:** ao sair do reset, a CPU prepara a pilha, acende um marcador nos LEDs, imprime um banner pela serial e para.

**Arquivo:** `sw/boot/boot.asm` (91 bytes). Resultado esperado:

```
TX> 
TX> After Clock v2 - bootloader
TX> Pronto.
[CPU parou (HLT) apos 9254 ciclos de clock = 185 us a 50 MHz]
```

### O que você precisa entender

**1. Nomes em vez de números (`EQU`).** `UART_STAT EQU 0xF001` não gera nada na ROM; só deixa o montador trocar o nome pelo número. Assim `LDA UART_STAT` fica legível.

**2. Onde o programa começa (`ORG`).** Depois do reset o PC vale `0x0000`, então a primeira instrução do bootloader tem de estar em `0x0000`.

**3. Rótulos.** `puts:` marca um endereço (`0x0014` na listagem). `CALL puts` é só `98 14 00`: o opcode e o endereço em little-endian.

**4. A pilha e o `CALL`/`RET`.** O `CALL` guarda na pilha o endereço da instrução seguinte e salta; o `RET` volta para lá. Por isso a pilha tem de apontar para a RAM. Na nossa CPU o SP já começa em `0x6000`, então o `LDI SP,STACK_TOP` é **redundante**. Mantemos de propósito: o bootloader não deve depender de um detalhe do hardware.

**5. Polling.** Não existem interrupções. Para enviar um caractere, o programa lê `UART_STAT` repetidamente até o bit `TX_READY` virar 1. Escrever em `UART_DATA` antes disso perde o caractere.

**6. Máscara com `AND`.** `AND` calcula `A and B`. Com `B = 0x02`, só sobra o bit 1 de `A`. Se o resultado for zero, a UART está ocupada.

**7. `CMP` em vez de `SUB`.** `CMP` faz a conta só para atualizar as flags, e **não altera A**. Com `SUB`, o caractere seria destruído.

**8. Dados na ROM.** `DB 13, 10, "texto", 0` coloca bytes na ROM. 13 e 10 são retorno de carro e nova linha; o 0 final é o marcador de fim de string.

### Experimento: o que a pilha faz no `putc`

O `putc` começa com `PUSH A` e termina com `POP A`. Para ver por que, troque as duas por `NOP` e rode de novo. Resultado obtido na simulação:

```
TX> <0x02><0x02><0x02> ... (40 vezes)
```

O laço de espera usa `A` para ler e mascarar o status. Quando ele termina, `A` contém `0x02` (o resultado do `AND`), e é isso que vai para a UART, no lugar do caractere. O `PUSH A` guarda o caractere antes e o `POP A` o devolve depois.

### Perguntas para você responder (sem olhar o código)

1. Na listagem, `LDI HL,banner` virou `83 32 00`. Por que `32 00` e não `00 32`?
2. Por que o `puts` usa `JZ puts_fim` seguido de `RET` em outro lugar, em vez de um "retorno condicional"?
3. Quantos bytes o `putc` ocupa na ROM? Quantos ciclos de clock leva cada passada pelo laço de espera?
4. Por que o `puts` precisa de `LDI B,0` antes do `CMP` em cada passada?

### Exercícios

1. **Mude o banner** para incluir o seu nome. Rode e confira. O que muda na listagem (endereços e tamanho)?
2. **Troque os marcadores** dos LEDs (1 e 2) por outros valores e veja `GPIO_OUT` no fim da saída.
3. **Quebre de propósito:** apague o `INC HL`. O que acontece? (Preveja antes de rodar. Dica: use `-n 50000` para limitar.)
4. **Escreva `putnl`:** uma rotina que envia 13 e depois 10 chamando `putc`. Use-a no banner em vez de colocar 13, 10 no texto.
5. **Conte os ciclos:** o programa leva 9254 ciclos. Com 40 caracteres, quanto sobra por caractere? Por quê, se a UART real a 9600 baud levaria 52.080 ciclos por caractere? (Dica: veja o `-b`.)

### Respostas

**Perguntas**

1. Little-endian: o byte baixo vem primeiro. O endereço é `0x0032`.
2. A ISA só tem `RET` incondicional (não existe `RETZ`). Por isso o padrão é saltar com `JZ` para um `RET`.
3. 15 bytes (`0x0023` a `0x0031`). Cada passada do laço (`LDA`, `LDI B`, `AND`, `JZ`) leva 12 + 7 + 5 + 10 = 34 ciclos.
4. O `putc` faz `LDI B,TX_READY`, que sobrescreve o `B` com 2. Depois da volta, o `B` não vale mais 0, e o `CMP` do `puts` compararia o caractere com 2. Por isso o `LDI B,0` é refeito a cada passada.

**Exercícios** (os que têm resposta fixa)

3. Sem o `INC HL`, o `HL` não avança e o `puts` relê para sempre o primeiro caractere (o 13, que o terminal trata como retorno de carro). Rodado na simulação: a CPU enviou 220 bytes em 50.000 ciclos, nenhum texto apareceu e a bancada terminou com “limite de ciclos atingido”.
5. 9254 ÷ 40 ≈ 231 ciclos por caractere. A bancada usa 16 ciclos por bit, ou 160 por caractere, então a UART domina a conta. Na placa a 9600 baud cada caractere leva 52.080 ciclos, e o banner levaria cerca de 40 × 52.080 ≈ 2,1 milhões de ciclos (uns 42 ms). É a velocidade da UART, e não a da CPU, que limita a impressão.

Os exercícios 1, 2 e 4 não têm resposta única: o importante é rodar e comparar a listagem antes e depois.

---

## Lição 2 — Receber e ecoar *(a fazer)*

Roteiro: `getc` espera `RX_VALID` e devolve o byte em `A`; um laço lê e reenvia com `putc`. Teste com `-i` (o arquivo de entrada "digita" as linhas). O aluno escreve o esqueleto e confere no rastreio, começando por prever a listagem.
