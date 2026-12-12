# Unidade lógico-aritmética (ULA)

A ULA está em `hw/v2/cpu/alu_v2.vhd`. O resultado é combinacional; as flags são registradas na borda de subida quando `flags_write=1`.

| Operação | Código interno | Resultado | Carry |
|---|---|---|---|
| `ADD` | `000` | `A + B` | vai-um do bit 7 |
| `SUB`/`CMP` | `001` | `A - B` | 1 significa sem empréstimo |
| `AND` | `010` | `A and B` | 0 |
| `OR` | `011` | `A or B` | 0 |
| `XOR` | `100` | `A xor B` | 0 |
| `NOT` | `101` | `not A` | 0 |
| `SHL` | `110` | deslocamento à esquerda | bit 7 antigo |
| `SHR` | `111` | deslocamento à direita, preenchendo 0 | bit 0 antigo |

As operações da ULA atualizam `Z`, `C`, `N` e `V`. `CMP` usa a subtração para atualizar as flags, mas a unidade de controle não carrega o resultado em `A`. `V` é overflow em complemento de dois para soma e subtração e zero nas demais operações.

Cargas, saltos, operações de pilha e acessos de memória não alteram as flags.
