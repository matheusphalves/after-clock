# Códigos de operação

A tabela abaixo corresponde a `hw/v2/cpu/isa_v2_pkg.vhd` e à tabela do montador.

| Opcode | Instrução | Bytes | Efeito |
|---:|---|---:|---|
| `00` | `NOP` | 1 | não faz nada |
| `01` | `HLT` | 1 | para até o reset |
| `02` | `LDA (HL)` | 1 | `A ← [HL]` |
| `03` | `STA (HL)` | 1 | `[HL] ← A` |
| `04` | `LDB (HL)` | 1 | `B ← [HL]` |
| `05` / `06` | `INC HL` / `DEC HL` | 1 | incrementa/decrementa `HL` |
| `07` / `08` | `PUSH A` / `POP A` | 1 | usa a pilha |
| `09` | `RET` | 1 | recupera o PC da pilha |
| `0A` | `MOV B,A` | 1 | `B ← A` |
| `20–28` | `ADD SUB CMP AND OR XOR NOT SHL SHR` | 1 | ULA; atualiza flags |
| `40` / `41` | `LDI A,n` / `LDI B,n` | 2 | carrega imediato de 8 bits |
| `80–82` | `LDA end` / `STA end` / `LDB end` | 3 | acesso direto de 16 bits |
| `83` / `84` | `LDI HL,nn` / `LDI SP,nn` | 3 | carrega registrador de 16 bits |
| `90` | `JMP end` | 3 | salto incondicional |
| `91` / `92` | `JZ end` / `JNZ end` | 3 | salta com `Z=1` / `Z=0` |
| `93` / `94` | `JC end` / `JN end` | 3 | salta com `C=1` / `N=1` |
| `98` | `CALL end` | 3 | empilha retorno e salta |

Não existem `JNC`, `JNN` ou salto por overflow. Opcodes não listados agem como `NOP`.

## Flags

Só as instruções da ULA atualizam `Z`, `C`, `N` e `V`. Em subtração e comparação, `C=1` significa que não houve empréstimo, isto é, `A ≥ B` na comparação sem sinal. Em deslocamentos, `C` recebe o bit que saiu.
