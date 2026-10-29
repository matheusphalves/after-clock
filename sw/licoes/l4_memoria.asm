; Lição 4: escrever na RAM e ler de volta.
        LDI A,0x2A
        STA 0x4000      ; RAM[0x4000] = 0x2A
        LDI A,0         ; apaga A para provar que o valor vem da RAM
        LDA 0x4000      ; A = RAM[0x4000]
        HLT
