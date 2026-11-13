; Programa de usuário para o monitor: carregado na RAM com L e executado com G.
; Usa a tabela de chamadas do sistema (endereços fixos na ROM) e termina com RET.
;
;   python3 sw/tools/asm.py sw/examples/ola_so.asm --hex /tmp/ola.hex
;   python3 sw/tools/hex2load.py /tmp/ola.hex          (gera o texto para colar depois do comando L)
SYS_PUTC       EQU 0x0010
SYS_PUTS       EQU 0x0016
SYS_PRINT_HEX  EQU 0x0019
SYS_PUTNL      EQU 0x001C

        ORG 0x4000
        LDI HL,msg
        CALL SYS_PUTS           ; imprime o texto
        LDI A,0x2A
        CALL SYS_PRINT_HEX      ; imprime "2A"
        CALL SYS_PUTNL
        RET                     ; volta ao monitor

msg:    DB "Ola do programa carregado na RAM! valor = ", 0
