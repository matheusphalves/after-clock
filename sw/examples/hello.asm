; Escreve uma string terminada em zero na UART, percorrendo-a com o ponteiro HL.
UART_DATA  EQU 0xF000
UART_STAT  EQU 0xF001

        ORG 0x0000
        LDI HL,msg              ; HL aponta para o primeiro caractere
next:   LDA (HL)                ; A = caractere
        LDI B,0
        CMP                     ; é o zero final?
        JZ fim
espera: LDA UART_STAT           ; espera a UART ficar livre (TX_READY, bit 1)
        LDI B,2
        AND
        JZ espera
        LDA (HL)                ; A foi estragado pelo teste: relê o caractere
        STA UART_DATA
        INC HL
        JMP next
fim:    HLT

msg:    DB "Ola, After Clock!", 13, 10, 0
