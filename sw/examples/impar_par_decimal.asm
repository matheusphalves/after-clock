; Par ou impar - versao que le um inteiro DECIMAL do teclado
;
; O usuario digita os digitos (0 a 9) e termina com Enter.
; O programa converte os digitos em um byte, testa o bit 0 e responde
; PAR ou IMPAR. Depois volta a pedir outro numero. Q encerra.
;
; Limite: numeros de 0 a 255 (8 bits). Valores maiores estouram.
;
; Montar:  python3 sw/tools/asm.py sw/examples/impar_par_decimal.asm --hex /tmp/ip.hex
; Rodar na FPGA: enviar com sw/tools/send_uart.py e executar com G.

SYS_PUTC   EQU 0x0010
SYS_GETC   EQU 0x0013
SYS_PUTS   EQU 0x0016
SYS_PUTNL  EQU 0x001C
CR         EQU 13

NUM        EQU 0x4F00      ; numero sendo montado
DIG        EQU 0x4F01      ; digito atual
ORIG       EQU 0x4F02      ; guarda o valor original durante o vezes10
DOBRO      EQU 0x4F03      ; guarda NUM*2 durante o vezes10
QUIT       EQU 0x4F04      ; 1 quando o usuario digitou Q

        ORG 0x4000

main:
        LDI A,0
        STA QUIT               ; comeca sem pedido de sair
        LDI HL,txt_pede
        CALL SYS_PUTS          ; "Digite um numero (Q sai): "
        CALL ler_numero        ; devolve o numero em A; marca QUIT se foi Q
        LDA QUIT
        LDI B,0
        CMP
        JNZ sair               ; se QUIT != 0, encerra
        LDA NUM
        LDI B,0x01
        AND                    ; isola o bit 0
        LDI B,0
        CMP                    ; liga Z se o bit 0 for 0
        JZ eh_par

        LDI HL,txt_impar
        CALL SYS_PUTS
        JMP main
eh_par:
        LDI HL,txt_par
        CALL SYS_PUTS
        JMP main

sair:
        LDI HL,txt_fim
        CALL SYS_PUTS
        RET

; ler_numero: le digitos ate o Enter e devolve o numero em A.
; Se o primeiro caractere for Q ou q, salta para "sair".
ler_numero:
        LDI A,0
        STA NUM
ln_loop:
        CALL SYS_GETC
        PUSH A
        LDI B,'Q'
        CMP
        JZ ln_quit
        LDI B,'q'
        CMP
        JZ ln_quit
        LDI B,CR
        CMP
        JZ ln_fim              ; Enter encerra o numero
        POP A
        CALL SYS_PUTC          ; eco do digito
        LDI B,'0'
        SUB                    ; '0'..'9' -> 0..9
        STA DIG
        LDA NUM
        CALL vezes10           ; NUM = NUM * 10
        LDB DIG
        ADD                    ; + digito
        STA NUM
        JMP ln_loop
ln_fim:
        POP A                  ; descarta o Enter
        CALL SYS_PUTNL
        LDA NUM
        RET
ln_quit:
        POP A                  ; descarta o Q
        LDI A,1
        STA QUIT               ; sinaliza "sair" e retorna normalmente
        CALL SYS_PUTNL
        RET

; vezes10: A = A * 10, usando (A<<3) + (A<<1).
vezes10:
        STA ORIG               ; guarda o A original
        SHL                    ; A*2
        STA DOBRO              ; DOBRO = A*2
        LDA ORIG
        SHL
        SHL
        SHL                    ; A*8
        LDB DOBRO
        ADD                    ; A*8 + A*2 = A*10
        RET

txt_pede:   DB "Digite um numero (Q sai): ", 0
txt_par:    DB "PAR", CR, 10, 0
txt_impar:  DB "IMPAR", CR, 10, 0
txt_fim:    DB "Ate mais!", CR, 10, 0
