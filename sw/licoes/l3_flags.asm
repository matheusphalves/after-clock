; Lição 3: a ULA e as flags (Z C N V).
        LDI A,5
        LDI B,3
        SUB             ; 5 - 3 = 2    (sem empréstimo)
        LDI A,3
        LDI B,5
        SUB             ; 3 - 5 = 0xFE (houve empréstimo)
        LDI A,0xFF
        LDI B,1
        ADD             ; 0xFF + 1 = 0x00 (vai-um)
        LDI A,0x80
        LDI B,1
        SUB             ; -128 - 1: estouro com sinal
        HLT
