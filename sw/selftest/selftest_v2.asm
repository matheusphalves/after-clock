; Autoteste da CPU v2 (After Clock). Montar com:
;   python3 sw/tools/asm.py sw/selftest/selftest_v2.asm --rom-pkg hw/v2/memory/rom_image_pkg.vhd
;
; Cada etapa que passa grava um marcador em GPIO_OUT (01..0A). No fim envia 'J' pela UART e
; grava 0xA5. Se alguma checagem falhar, a CPU para (HLT) no rótulo "fail" sem gravar 0xA5.
; Espera GPIO_IN = 0x25 (o testbench usa esse valor).

RAM_BASE   EQU 0x4000
VRAM       EQU 0x8000
UART_DATA  EQU 0xF000
UART_STAT  EQU 0xF001
GPIO_IN    EQU 0xF002
GPIO_OUT   EQU 0xF003
PS2_DATA   EQU 0xF004
PS2_STAT   EQU 0xF005
AUDIO      EQU 0xF006
VIDEO_CTRL EQU 0xF007

        ORG 0x0000

; ---- T1: LDI, ADD, STA/LDA por endereço de 16 bits, CMP, JZ tomado, JN não tomado
        LDI A,5
        LDI B,3
        ADD
        STA RAM_BASE
        LDI A,0
        LDA RAM_BASE
        LDI B,8
        CMP
        JZ t1a
        JMP fail
t1a:    JN fail
        LDI A,1
        STA GPIO_OUT

; ---- T2: SUB com borrow e negativo; JC não tomado; JNZ/JN tomados
        LDI A,3
        LDI B,5
        SUB
        JC fail
        JNZ t2a
        JMP fail
t2a:    JN t2b
        JMP fail
t2b:    LDI B,0xFE
        CMP
        JNZ fail
        CMP                     ; CMP não pode alterar A: comparar de novo dá o mesmo resultado
        JNZ fail
        LDI A,2
        STA GPIO_OUT

; ---- T3: ADD com carry e resultado não zero (C=1, Z=0)
        LDI A,0xFF
        LDI B,2
        ADD
        JC t3a
        JMP fail
t3a:    JZ fail
        LDI A,3
        STA GPIO_OUT

; ---- T4: AND, OR, XOR, NOT encadeados
        LDI A,0xF0
        LDI B,0x3C
        AND
        OR
        XOR
        NOT
        LDI B,0xFF
        CMP
        JNZ fail
        LDI A,4
        STA GPIO_OUT

; ---- T5: deslocamentos e suas flags
        LDI A,0x81
        SHL                     ; A = 0x02, C = 1 (bit 7 expulso)
        JC t5a
        JMP fail
t5a:    LDI B,2
        CMP
        JNZ fail
        LDI A,0x01
        SHR                     ; A = 0x00, C = 1, Z = 1
        JC t5b
        JMP fail
t5b:    JZ t5c
        JMP fail
t5c:    LDI A,0x40
        SHL                     ; A = 0x80, C = 0, N = 1
        JC fail
        JN t5d
        JMP fail
t5d:    LDI A,5
        STA GPIO_OUT

; ---- T6: ponteiro HL (LDI HL, STA (HL), INC/DEC HL, LDA (HL), LDB (HL))
        LDI HL,0x4100
        LDI A,0x11
        STA (HL)
        INC HL
        LDI A,0x22
        STA (HL)
        INC HL
        LDI A,0x33
        STA (HL)
        DEC HL
        DEC HL                  ; HL = 0x4100
        LDA (HL)
        LDI B,0x11
        CMP
        JNZ fail
        INC HL
        INC HL                  ; HL = 0x4102
        LDB (HL)                ; B = 0x33
        LDI A,0x33
        CMP
        JNZ fail
        LDA RAM_BASE+0x101      ; leitura por endereço absoluto do meio
        LDI B,0x22
        CMP
        JNZ fail
        LDI HL,0x40FF
        INC HL                  ; vira 0x4100: o carry passa para o byte alto
        LDA (HL)
        LDI B,0x11
        CMP
        JNZ fail
        LDI A,6
        STA GPIO_OUT

; ---- T7: pilha (PUSH/POP); o 1º PUSH grava em 0x5FFF
        LDI A,0x5A
        PUSH A
        LDI A,0xA5
        PUSH A
        LDI A,0
        POP A                   ; A = 0xA5
        LDI B,0xA5
        CMP
        JNZ fail
        POP A                   ; A = 0x5A
        LDI B,0x5A
        CMP
        JNZ fail
        LDA 0x5FFF
        LDI B,0x5A
        CMP
        JNZ fail
        LDA 0x5FFE
        LDI B,0xA5
        CMP
        JNZ fail
        LDI A,7
        STA GPIO_OUT

; ---- T8: CALL/RET aninhados, salto e chamada para endereços acima de 0xFF
        CALL sub1
        LDI B,0x88              ; sub1 deixa A = 0x77 + 0x11
        CMP
        JNZ fail
        JMP far_a               ; destino em 0x0300
back_a: LDA 0x4010
        LDI B,0xC3              ; far_a gravou 0xC3 aqui
        CMP
        JNZ fail
        CALL far_sub            ; destino em 0x0400
        LDI B,0x99
        CMP
        JNZ fail
        LDI A,0x3C              ; pilha deve estar vazia: o PUSH volta a gravar em 0x5FFF
        PUSH A
        LDA 0x5FFF
        LDI B,0x3C
        CMP
        JNZ fail
        POP A
        LDI A,8
        STA GPIO_OUT

; ---- T9: RAM de vídeo (escrita e leitura pela CPU)
        LDI A,'H'
        STA VRAM
        LDI A,'I'
        STA VRAM+1
        LDA VRAM
        LDI B,'H'
        CMP
        JNZ fail
        LDA VRAM+1
        LDI B,'I'
        CMP
        JNZ fail
        LDI A,9
        STA GPIO_OUT

; ---- T10: registradores de E/S (GPIO_IN, AUDIO, VIDEO_CTRL)
        LDA GPIO_IN
        LDI B,0x25
        CMP
        JNZ fail
        LDI A,0x80
        STA AUDIO
        LDA AUDIO
        LDI B,0x80
        CMP
        JNZ fail
        LDA VIDEO_CTRL          ; bits 5:0 = {bg, fg}; padrão 000 010
        LDI B,0x3F
        AND
        LDI B,0x02
        CMP
        JNZ fail
        LDI A,10
        STA GPIO_OUT

; ---- fim: envia 'J' pela UART (espera TX_READY) e sinaliza sucesso
wait_tx: LDA UART_STAT
        LDI B,2
        AND
        JZ wait_tx
        LDI A,'J'
        STA UART_DATA
        LDI A,0xA5
        STA GPIO_OUT
        HLT
fail:   HLT

; ---- sub-rotinas e código em endereços altos
        ORG 0x0200
sub1:   LDI A,0x77
        CALL sub2
        RET
sub2:   LDI B,0x11
        ADD
        RET

        ORG 0x0300
far_a:  LDI A,0xC3
        STA 0x4010
        JMP back_a

        ORG 0x0400
far_sub: LDI A,0x99
        RET
