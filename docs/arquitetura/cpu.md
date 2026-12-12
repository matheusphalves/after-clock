# Arquitetura da CPU

A CPU v2 é uma máquina de 8 bits com endereços de 16 bits. O datapath está distribuído em `hw/v2/cpu/` e é orquestrado pela FSM de `control_unit_v2.vhd`.

## Estado visível

| Bloco | Largura | Reset | Papel |
|---|---:|---:|---|
| `PC` | 16 | `0x0000` | próxima instrução |
| `MAR` | 16 | `0x0000` | endereço do acesso atual |
| `IR` | 24 | zerado | opcode e dois bytes de operando |
| `A` | 8 | — | acumulador |
| `B` | 8 | — | segundo operando da ULA |
| `HL` | 16 | `0x0000` | ponteiro para acesso indireto |
| `SP` | 16 | `0x6000` | topo lógico da pilha |
| `Z,C,N,V` | 1 cada | zero | flags da ULA |

## Controle

A FSM tem os estados `S_MAR`, `S_RD`, `S_LD`, `S_DEC`, `S_EXEC`, `S_X1` a `S_X6` e `S_HALT`. Cada estado dura um ciclo de clock quando `ce=1`. Opcodes não definidos seguem o caminho de uma operação sem efeito e funcionam como `NOP`.

O opcode determina o número de bytes da instrução pelos dois bits mais altos: `00` significa um byte, `01` dois bytes e `10` três bytes. A classe `11` é reservada e é tratada como `NOP` de um byte.

## Limites atuais

A implementação não possui interrupções, multiplicação, soma nativa de 16 bits ou FIFO para UART/PS/2. O receptor PS/2 existe no HDL como opção, mas não será instalado na montagem física. Programas que precisam desses recursos fazem polling e usam laços com `INC HL`/`DEC HL`.
