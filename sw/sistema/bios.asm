; =====================================================================================
; After Clock — BIOS (na ROM)
;
; A BIOS é a camada mais baixa do software: fala direto com o hardware (UART) e oferece ao resto do sistema,
; e aos programas, um conjunto de chamadas em ENDEREÇOS FIXOS. O SO e os programas nunca acessam a UART direto:
; eles fazem  CALL SYS_PUTC  etc. Assim a BIOS pode mudar por dentro sem quebrar ninguém.
; =====================================================================================

        ORG 0x0000
reset:  JMP boot                ; o reset começa aqui (PC = 0x0000): vai ao bootloader

; ---- Tabela de chamadas do sistema: cada entrada é um JMP de 3 bytes para a rotina
        ORG BIOS_TAB
tab_putc:      JMP putc         ; 0x0010  A = caractere
tab_getc:      JMP getc         ; 0x0013  devolve A = caractere (espera)
tab_puts:      JMP puts         ; 0x0016  HL = texto terminado em 0
tab_print_hex: JMP print_hex    ; 0x0019  A = byte, imprime 2 dígitos hexa
tab_putnl:     JMP putnl        ; 0x001C  CR + LF
tab_putspace:  JMP putspace     ; 0x001F  imprime um espaço

        ORG BIOS_CODE
; ---- Entrada e saída pela UART --------------------------------------------------------
; putc: envia A pela UART, esperando a UART ficar livre.   Altera B.
putc:   PUSH A
putc_espera:
        LDA UART_STAT
        LDI B,TX_READY
        AND
        JZ putc_espera
        POP A
        STA UART_DATA
        RET

; getc: espera chegar um caractere e devolve em A.   Altera B.
getc:   LDA UART_STAT
        LDI B,RX_VALID
        AND
        JZ getc
        LDA UART_DATA
        RET

putnl:  LDI A,CR
        CALL putc
        LDI A,LF
        CALL putc
        RET

putspace:
        LDI A,SPACE
        CALL putc
        RET

; puts: envia o texto apontado por HL (termina em 0).   Altera A, B, HL.
puts:   LDA (HL)
        LDI B,0
        CMP
        JZ puts_fim
        CALL putc
        INC HL
        JMP puts
puts_fim:
        RET

; hexchar: A = valor 0..15  ->  A = caractere '0'..'9','A'..'F'.   Altera B.
hexchar:
        LDI B,10
        CMP
        JC hc_letra             ; A >= 10
        LDI B,'0'
        ADD
        RET
hc_letra:
        LDI B,'A'-10
        ADD
        RET

; print_hex: imprime A como dois dígitos hexadecimais.   Altera A, B.
print_hex:
        PUSH A
        SHR
        SHR
        SHR
        SHR                     ; nibble alto
        CALL hexchar
        CALL putc
        POP A
        LDI B,0x0F
        AND                     ; nibble baixo
        CALL hexchar
        CALL putc
        RET
bios_fim:
