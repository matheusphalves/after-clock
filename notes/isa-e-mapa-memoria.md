# ISA e mapa de memória — proposta mínima

> **Este documento descreve a ISA v1** (instruções fixas de 2 bytes, endereços de 8 bits), implementada em `hw/cpu`,
> `hw/memory` e `hw/io` e mantida como plano B. A **ISA v2** (instruções de 1 a 3 bytes, endereços de 16 bits,
> pilha, ponteiro HL, deslocamentos) está em [`isa-v2.md`](isa-v2.md).

Este documento fixa uma primeira especificação para integrar os módulos HDL existentes e construir o protótipo FPGA. A CPU mantém dados e endereços de 8 bits. O mapa abaixo é unificado: cada endereço seleciona ROM, RAM ou E/S. A proposta é pequena de propósito; carga de programas pela serial, pilha e sub-rotinas ficam para uma revisão posterior.

## Objetivo do conjunto mínimo

A ISA deve permitir que a máquina:

1. inicie no vetor de reset e execute bootloader próprio;
2. consulte a UART e imprima um prompt do monitor;
3. selecione uma aplicação residente na ROM, copie sua imagem para RAM e transfira a execução;
4. leia entrada e escreva saída pela UART ou por GPIO;
5. retorne ao monitor por um salto para um endereço fixo.

O monitor pode executar diretamente da ROM. A aplicação é executada da RAM. O bootloader usa uma sequência fixa de cópia, gerada por macro do montador; isso evita exigir registradores de ponteiro ou instrução de cópia em bloco na primeira CPU. O carregamento de binários enviados pelo terminal serial fica como extensão.

## Codificação de instruções

Cada instrução ocupa exatamente **2 bytes**:

```text
Byte 0: opcode (8 bits)
Byte 1: operando (8 bits)
```

O PC aponta para o byte do opcode e avança **2** após cada instrução. Saltos carregam no PC o endereço absoluto indicado no operando. Para instruções sem operando, o byte 1 deve ser `0x00` e é ignorado. Instruções e constantes ocupam bytes na mesma memória endereçável; o montador deve calcular endereços e destinos de salto em bytes.

Essa codificação privilegia um decodificador simples. A capacidade é limitada: uma região de 64 bytes contém no máximo 32 instruções. Por isso, o monitor e as aplicações devem ser curtos.

## Instruções

| Opcode | Mnemônico | Operando | Efeito |
|---|---|---|---|
| `0x00` | `NOP` | `0x00` | Não altera estado arquitetural; PC avança 2. |
| `0x01` | `HLT` | `0x00` | Para a CPU e mantém o estado até reset. |
| `0x10` | `LDI A, imm` | valor imediato | `A ← imm`. |
| `0x11` | `LDI B, imm` | valor imediato | `B ← imm`. |
| `0x12` | `LDA addr` | endereço absoluto | `A ← memória[addr]`; pode ler ROM, RAM ou registrador de E/S. |
| `0x13` | `STA addr` | endereço absoluto | `memória[addr] ← A`; grava em RAM ou registrador de E/S; escrita em ROM é proibida/ignorada. |
| `0x14` | `LDB addr` | endereço absoluto | `B ← memória[addr]`. |
| `0x20` | `ADD` | `0x00` | `A ← A + B`; atualiza Z/C/N/V. |
| `0x21` | `SUB` | `0x00` | `A ← A − B`; atualiza Z/C/N/V. |
| `0x22` | `CMP` | `0x00` | Calcula `A − B` somente para atualizar flags; A não muda. |
| `0x23` | `AND` | `0x00` | `A ← A AND B`; atualiza flags. |
| `0x24` | `OR` | `0x00` | `A ← A OR B`; atualiza flags. |
| `0x25` | `XOR` | `0x00` | `A ← A XOR B`; atualiza flags; Z permite testar igualdade. |
| `0x26` | `NOTA` | `0x00` | `A ← NOT A`; atualiza flags. |
| `0x30` | `JMP addr` | destino absoluto | `PC ← addr`. O destino deve apontar para opcode. |
| `0x31` | `JZ addr` | destino absoluto | Salta se Z=1; senão PC avança 2. |
| `0x32` | `JNZ addr` | destino absoluto | Salta se Z=0; senão PC avança 2. |
| `0x33` | `JC addr` | destino absoluto | Salta se C=1; senão PC avança 2. |
| `0x34` | `JN addr` | destino absoluto | Salta se N=1; senão PC avança 2. |

`JZ`/`JNZ` permitem polling da UART e comparação de comandos. `CMP` e as instruções lógicas podem ser feitas pela ULA atual; a unidade de controle decide se carrega ou não o resultado em A.

### Convenção das flags

- **Z:** resultado da operação igual a zero.
- **N:** bit 7 do resultado.
- **C em ADD:** carry para fora do bit 7.
- **C em SUB/CMP:** `1` significa sem borrow (`A ≥ B` como valores sem sinal).
- **V:** overflow em complemento de dois.
- As flags são atualizadas em `ADD`, `SUB`, `CMP` e operações lógicas, usando o controle `flags_write` da ULA. Instruções de carga, armazenamento e salto não as alteram.

## Acesso à memória e E/S

`LDA`, `LDB` e `STA` fazem acesso usando o operando como endereço absoluto. O controle carrega esse endereço no MAR; a saída do MAR liga diretamente à entrada de endereço da RAM, e também vai ao decodificador, que habilita exatamente um alvo. A leitura da RAM tem latência de um ciclo; a FSM deve aguardar o dado antes de carregar A/B ou IR.

A UART é acessada por registradores mapeados em memória. Ler `UART_DATA` consome o byte recebido quando `RX_VALID=1`; escrever nesse endereço transmite o byte quando `TX_READY=1`. O monitor consulta o status antes de ler/escrever, evitando espera bloqueante no hardware.

## Mapa inicial de 256 endereços

| Intervalo | Alvo | Uso |
|---|---|---|
| `0x00–0x3F` | ROM | Vetor de reset, bootloader e monitor. O vetor de reset é `0x00`. |
| `0x40–0x7F` | ROM | Imagens fixas de aplicações e/ou dados constantes para cópia. |
| `0x80–0xBF` | RAM | Código da aplicação carregada; até 64 bytes (32 instruções). |
| `0xC0–0xDF` | RAM | Dados e buffers; 32 bytes. |
| `0xE0` | UART | `UART_DATA`: leitura RX e escrita TX. |
| `0xE1` | UART | `UART_STATUS`: bit 0 `RX_VALID`, bit 1 `TX_READY`, bit 2 `FRAMING_ERROR`; demais bits zero. |
| `0xE2` | GPIO opcional | `GPIO_IN`: leitura de chaves/botões sincronizados. |
| `0xE3` | GPIO opcional | `GPIO_OUT`: escrita de LEDs. |
| `0xE4–0xFF` | Reservado | Não usar nesta revisão. |

O mapa reserva 128 bytes para ROM, 96 bytes de RAM acessível pela CPU e 4 endereços de E/S. Embora o bloco HDL de RAM tenha 256 × 8 bits, nesta revisão só os endereços `0x80–0xDF` são selecionados como RAM; a conexão física de endereço MAR→RAM continua direta, enquanto o enable da RAM depende da faixa decodificada. Os endereços `0x00–0x7F` selecionam ROM e nunca devem habilitar escrita na RAM.

## Boot e retorno ao monitor

1. Reset coloca `PC=0x00`; fetch seleciona a ROM.
2. O bootloader inicializa o estado necessário e deixa o monitor pronto na ROM.
3. Ao receber o comando de execução, a rotina de cópia lê a imagem selecionada na faixa `0x40–0x7F` e grava seus bytes na faixa `0x80–0xBF`.
4. Como não há registradores de índice na ISA mínima, o montador expande a diretiva `.COPY origem, destino, tamanho` em pares `LDA origem+i` / `STA destino+i`. A imagem precisa ser pequena para essa cópia caber na ROM.
5. O bootloader salta para o início da aplicação em RAM (por exemplo, `0x80`). Para terminar, a aplicação executa `JMP` para o endereço documentado da entrada do monitor em ROM.

O monitor mínimo pode oferecer comando de uma tecla, como `R` para executar, em vez de um shell com texto completo. O programa-vitrine deve ser curto e demonstrar entrada e saída. Um carregador serial de novos binários exige um protocolo e mais código; não faz parte desta primeira ISA.

## Consequências e validações necessárias

- O PC pode manter o incremento de 1 byte já implementado. Como cada instrução ocupa 2 bytes, a FSM faz dois passos de fetch: lê o opcode no endereço atual e incrementa; lê o operando no endereço seguinte e incrementa novamente. Assim, ao começar a execução, o PC já aponta para a próxima instrução. Se um desvio for tomado, `pc_load` carrega `load_value` com o endereço de destino e tem prioridade sobre o incremento. Não é necessário adicionar um incremento de 2 ao PC.
- O IR está implementado em `hw/cpu/instruction_register.vhd` como dois registradores independentes de 8 bits (`opcode` e `operand`), com sinais de carga separados (`load_opcode` e `load_operand`). A FSM deve esperar cada leitura síncrona e carregar o campo correto.
- A ULA atual tem `alu_op` de 3 bits e implementa as operações necessárias; a unidade de controle deve mapear os opcodes `0x20–0x26` para esses códigos.
- PC, MAR, ROM, RAM e decodificador compartilham endereços de 8 bits. A RAM física não será toda visível no mapa desta revisão.
- Confirmar o tamanho real do bootloader, monitor e imagens montadas; 64 bytes de ROM para boot/monitor e 64 bytes para imagens podem exigir redução do monitor ou formato de instruções mais compacto.
- O mapa e a ISA devem ser revistos depois de simular o primeiro programa e medir bytes/instruções. Eles são uma especificação inicial integrada, não um requisito imutável.
