; Lição 5: o ponteiro HL e o endereçamento indireto.
        LDI HL,0x4000
        LDI A,0x11
        STA (HL)        ; RAM[0x4000] = 0x11
        INC HL
        LDI A,0x22
        STA (HL)        ; RAM[0x4001] = 0x22
        LDI HL,0x4000
        LDA (HL)        ; A = RAM[0x4000] = 0x11
        INC HL
        LDB (HL)        ; B = RAM[0x4001] = 0x22
        HLT
