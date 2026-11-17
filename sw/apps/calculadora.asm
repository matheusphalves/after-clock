; =====================================================================================
; Calculadora hexadecimal residente na ROM do After Clock.
;
; Uso pelo SO:
;   P       lista os aplicativos
;   R 1     copia este programa para 0x4000 e executa
;
; A calculadora lê uma expressão de cinco caracteres, sem Enter:
;   0A+03  -> 0D
;   0A-03  -> 07
;
; A entrada e a saída usam a BIOS na ROM. O programa termina com RET e devolve o controle ao SO.
; =====================================================================================
SYS_PUTC       EQU 0x0010
SYS_GETC       EQU 0x0013
SYS_PUTS       EQU 0x0016
SYS_PRINT_HEX  EQU 0x0019
SYS_PUTNL      EQU 0x001C
CR             EQU 13
LF             EQU 10

; Variáveis da calculadora: ficam na área alta da RAM de aplicativos.
CALC_LEFT      EQU 0x4FF0
CALC_OP        EQU 0x4FF1
CALC_RIGHT     EQU 0x4FF2
CALC_TMP       EQU 0x4FF3

        ORG 0x4000

start:
        LDI HL,title
        CALL SYS_PUTS
        LDI HL,prompt
        CALL SYS_PUTS
        CALL read_byte
        STA CALC_LEFT

        CALL SYS_GETC
        PUSH A
        CALL SYS_PUTC           ; eco do operador
        POP A
        STA CALC_OP

        CALL read_byte
        STA CALC_RIGHT

        LDI A,' '
        CALL SYS_PUTC
        LDI A,'='
        CALL SYS_PUTC
        LDI A,' '
        CALL SYS_PUTC

        LDA CALC_OP
        LDI B,'+'
        CMP
        JZ do_add
        LDI B,'-'
        CMP
        JZ do_sub

        LDI HL,bad_op
        CALL SYS_PUTS
        RET

do_add:
        LDA CALC_LEFT
        LDB CALC_RIGHT
        ADD
        JMP show_result

do_sub:
        LDA CALC_LEFT
        LDB CALC_RIGHT
        SUB

show_result:
        CALL SYS_PRINT_HEX
        CALL SYS_PUTNL
        RET

; read_byte: lê dois dígitos hexadecimais, ecoa os dois e retorna A = byte.
read_byte:
        CALL SYS_GETC
        PUSH A
        CALL SYS_PUTC
        POP A
        CALL hex_nibble
        SHL
        SHL
        SHL
        SHL
        STA CALC_TMP

        CALL SYS_GETC
        PUSH A
        CALL SYS_PUTC
        POP A
        CALL hex_nibble
        MOV B,A
        LDA CALC_TMP
        OR
        RET

; hex_nibble: A = '0'..'9','A'..'F','a'..'f'; retorna A = 0..15.
; Entrada inválida retorna zero. A comparação usa C=1 quando A >= B.
hex_nibble:
        LDI B,'a'
        CMP
        JC hn_lower
        JMP hn_case_done
hn_lower:
        LDI B,0x20
        SUB
hn_case_done:
        LDI B,'0'
        CMP
        JC hn_ge_zero
        JMP hn_bad
hn_ge_zero:
        LDI B,'9'+1
        CMP
        JC hn_not_digit
        LDI B,'0'
        SUB
        RET
hn_not_digit:
        LDI B,'A'
        CMP
        JC hn_ge_a
        JMP hn_bad
hn_ge_a:
        LDI B,'F'+1
        CMP
        JC hn_bad
        LDI B,'A'-10
        SUB
        RET
hn_bad:
        LDI A,0
        RET

title:   DB CR, LF, "Calculadora hexadecimal", CR, LF, 0
prompt:  DB "Expr (HH+HH): ", 0
bad_op:  DB CR, LF, "Use + ou -.", CR, LF, 0
