# Modos de endereçamento

A ISA não usa um byte separado de modo. O mnemônico determina como o operando é interpretado.

## Implícito e registrador

Instruções como `ADD`, `NOT`, `INC HL`, `PUSH A` e `MOV B,A` usam registradores fixos. Elas têm um byte e não carregam endereço adicional.

## Imediato

`LDI A,n`, `LDI B,n`, `LDI HL,nn` e `LDI SP,nn` carregam um valor codificado logo depois do opcode.

```asm
LDI A,0x2A
LDI HL,0x4000
```

## Direto absoluto

`LDA`, `STA`, `LDB` e os saltos usam o endereço de 16 bits que vem em little-endian.

```asm
LDA 0xF001       ; lê UART_STATUS
STA 0xF000       ; escreve UART_DATA
JMP inicio
```

## Indireto por HL

`LDA (HL)`, `STA (HL)` e `LDB (HL)` acessam o byte no endereço guardado em `HL`. `INC HL` e `DEC HL` permitem percorrer vetores e strings sem uma soma de 16 bits.

## Pilha e sub-rotinas

`PUSH A`, `POP A`, `CALL` e `RET` usam o endereço de `SP`. A pilha cresce para baixo a partir de `0x6000` no reset.
