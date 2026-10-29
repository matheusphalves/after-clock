; Lição 7: um laço de contagem regressiva (desvio condicional).
        LDI A,3
        LDI B,1
laco:   SUB             ; A = A - 1  (e atualiza Z)
        JNZ laco        ; enquanto A não for zero, volta
        HLT
