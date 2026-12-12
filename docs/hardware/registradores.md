# Registradores

A CPU v2 usa os registradores abaixo:

| Registro | Largura | Função |
|---|---:|---|
| `A` | 8 bits | acumulador e destino da maioria das operações |
| `B` | 8 bits | segundo operando da ULA |
| `HL` | 16 bits | ponteiro para acesso indireto; pode ser incrementado e decrementado |
| `SP` | 16 bits | aponta para a pilha, que cresce para endereços menores |
| `IR` | 24 bits | guarda `opcode`, `imm_lo` e `imm_hi` |
| `PC` | 16 bits | endereço do próximo byte da instrução |
| `MAR` | 16 bits | endereço do acesso atual |

`register_a.vhd` e `register_b.vhd` são reutilizados entre a v1 e a v2. Os demais componentes específicos ficam em `hw/v2/cpu/`.

## Pilha

No reset, `SP=0x6000`. `PUSH A` decrementa o SP e grava em `[SP]`; `POP A` lê `[SP]` e depois incrementa. `CALL` empilha o endereço de retorno em dois bytes, alto primeiro nas operações e baixo em `SP`, mantendo a representação little-endian na memória. `RET` lê baixo e alto e carrega o PC.

A área normal da pilha ocupa `0x5C00–0x5FFF` no sistema operacional. O código deve evitar ultrapassar essa região.
