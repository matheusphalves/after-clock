; Lição 8: o mapa de memória. Quem responde em cada região?
        LDI A,0x99
        STA 0x0000      ; tenta escrever na ROM
        LDI A,0
        LDA 0x0000      ; A = ?
        LDI A,0x99
        STA 0x2000      ; endereço sem nenhuma memória
        LDI A,0x77
        LDA 0x2000      ; A = ?
        LDI A,0x99
        STA 0x4000      ; RAM
        LDI A,0
        LDA 0x4000      ; A = ?
        HLT
