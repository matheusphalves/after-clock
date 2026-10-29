; Lição 2: instruções de 1, 2 e 3 bytes.
        NOP             ; 1 byte
        LDI A,5         ; 2 bytes
        JMP fim         ; 3 bytes
        LDI A,99        ; nunca executa: o JMP pula esta linha
fim:    HLT
