; Fibonacci ate o limite de 8 bits
;
; Imprime a sequencia de Fibonacci em hexadecimal, separada por virgula,
; parando antes de estourar 8 bits. O ultimo termo que cabe e 233 (0xE9);
; o proximo seria 377, que nao cabe num byte.
;
; Saida esperada (hexa):
;   01, 01, 02, 03, 05, 08, 0D, 15, 22, 37, 59, 90, E9
;
; Termina com RET, voltando ao monitor.
;
; Montar: python3 sw/tools/asm.py sw/examples/fibonacci.asm --hex /tmp/fib.hex
; Rodar : enviar com sw/tools/send_uart.py e executar com G 4000.

SYS_PUTC       EQU 0x0010
SYS_PRINT_HEX  EQU 0x0019
SYS_PUTS       EQU 0x0016
SYS_PUTNL      EQU 0x001C
CR             EQU 13
LF             EQU 10

FA         EQU 0x4F00      ; termo atual "a"
FB         EQU 0x4F01      ; proximo termo "b"
TMP        EQU 0x4F02      ; guarda a soma
PRIMEIRO   EQU 0x4F03      ; 1 enquanto nao imprimimos nenhum termo ainda

        ORG 0x4000

start:
        LDI HL,titulo
        CALL SYS_PUTS

        LDI A,1
        STA FA                 ; a = 1
        STA FB                 ; b = 1
        STA PRIMEIRO           ; ainda nao imprimiu nada

loop:
        ; imprime a virgula e o espaco, menos antes do primeiro termo
        LDA PRIMEIRO
        LDI B,0
        CMP
        JZ sep                 ; se PRIMEIRO == 0, ja imprimiu antes: poe separador
        LDI A,0
        STA PRIMEIRO           ; marca que o primeiro ja saiu
        JMP mostra
sep:
        LDI A,','
        CALL SYS_PUTC
        LDI A,' '
        CALL SYS_PUTC
mostra:
        LDA FA
        CALL SYS_PRINT_HEX     ; imprime o termo atual em hexa

        ; calcula a proxima soma: TMP = a + b
        LDA FA
        LDB FB
        ADD
        JC fim                 ; se estourou 8 bits (carry), para
        STA TMP

        ; anda a dupla: a = b ; b = soma
        LDA FB
        STA FA
        LDA TMP
        STA FB
        JMP loop

fim:
        CALL SYS_PUTNL
        RET

titulo: DB CR, LF, "Fibonacci (8 bits, hexa):", CR, LF, 0
