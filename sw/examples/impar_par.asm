; Par ou impar - versao com numero fixo

SYS_PUTS    EQU 0X0016

ORG 0X4000

start:
    LDI A,0x02      ; numero de teste (impar)
    LDI B,0x01      ; mascara do bit 0
    AND             ; A <-A AND 0x01 (sobra 0 ou 1)
                    ; 0x00  se o número era par 
                    ; 0x01  se o número era ímpar
    LDI B,0x00
    CMP             ; compara com 0; liga Z se resultado for 0
    JZ eh_par       ; Z=1 significa bit 0 era 0 -> par

    LDI HL,txt_impar
    CALL SYS_PUTS
    RET

eh_par:
    LDI HL,txt_par
    CALL SYS_PUTS
    RET

txt_par:    DB "PAR", 13, 10, 0
txt_impar:  DB "IMPAR", 13, 10, 0