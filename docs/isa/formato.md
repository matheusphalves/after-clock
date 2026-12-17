# Formato das instruções

<div class="grid cards" markdown>

-   :material-format-list-numbered: __Opcodes__

    ---

    Tabela completa de códigos de operação da CPU v2.

    [:octicons-arrow-right-24: Códigos de operação](opcodes.md)

-   :material-map-marker: __Endereçamento__

    ---

    Imediato, direto e indireto por `HL`.

    [:octicons-arrow-right-24: Modos de endereçamento](enderecamento.md)

-   :material-sync: __Ciclo de execução__

    ---

    Os estados da busca e da execução, ciclo a ciclo.

    [:octicons-arrow-right-24: Ciclo de execução](ciclo.md)

</div>

A ISA v2 usa instruções de 1, 2 ou 3 bytes. O opcode ocupa sempre o primeiro byte. Os dois bits mais altos determinam quantos bytes de operando devem ser buscados.

| `opcode[7:6]` | Operando | Tamanho total |
|---|---|---:|
| `00` | nenhum | 1 byte |
| `01` | imediato de 8 bits | 2 bytes |
| `10` | imediato de 16 bits | 3 bytes |
| `11` | reservado, tratado como `NOP` | 1 byte |

Um imediato de 16 bits é armazenado em little-endian, com o byte baixo antes do byte alto. Assim, `LDA 0x4001` é codificado como `80 01 40`.

O `IR` guarda o opcode, `imm_lo` e `imm_hi`. O comprimento também é calculado pelo montador em `sw/tools/asm.py` e pela função `operand_bytes` de `isa_v2_pkg.vhd`.

!!! note
    Os nomes nos exemplos de assembly usam a sintaxe do montador, por exemplo `LDI A,0x2A`, `LDI HL,msg` e `STA 0xF000`.
