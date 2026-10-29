; Lição 6: pilha, CALL e RET.
        LDI A,0x7E
        PUSH A          ; SP: 0x6000 -> 0x5FFF ; RAM[0x5FFF] = 0x7E
        LDI A,0
        POP A           ; A = 0x7E de volta ; SP: 0x5FFF -> 0x6000
        CALL sub        ; guarda o endereço de volta na pilha e salta
        HLT
sub:    LDI A,0x55
        RET
