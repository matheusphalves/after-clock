; Bring-up da CPU no kit RZ-EasyFPGA A2.2: AUTOTESTE (adaptado de sw/selftest/selftest_v2.asm) + MÚSICA + PIANO.
; GERADO por sw/tools/gen_bringup_cpu.py. NÃO edite à mão: mude o gerador.
; Montar: python3 sw/tools/asm.py sw/boot/bringup_cpu.asm --rom-pkg hw/kit/rom_image_pkg.vhd
;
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
        ; (a checagem de GPIO_IN = 0x25 foi retirada: a placa só tem 4 teclas)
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

; ---- fim do autoteste: tudo passou -> música e piano; qualquer falha cai em fail_handler
        JMP success
fail:   JMP fail_handler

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

; ====================================================================================================================
; PARTE NOVA (gerada por sw/tools/gen_bringup_cpu.py): depois do autoteste, a CPU toca uma música pelo buzzer e vira um piano.
; GPIO_OUT[3:0] = LEDs, GPIO_OUT[7] = buzzer. O som é gerado por SOFTWARE: o bit 7 é invertido a cada meio período da nota.
; Variáveis na RAM (0x4200...). A CPU não lê o HL: a tabela de notas é percorrida com HL + INC HL.
; ====================================================================================================================
LEDS    EQU 0x4200      ; nibble baixo = LEDs que o programa quer acesos
BZ      EQU 0x4201      ; 0x80 = o buzzer soa neste meio período, 0 = mudo
TM      EQU 0x4202      ; atraso = TM voltas externas (cada uma ~11617 ciclos) ...
TK      EQU 0x4203      ; ... + TK iterações internas (45 ciclos cada)
NTL     EQU 0x4204      ; quantos meios períodos tocar (16 bits)
NTH     EQU 0x4205
RESTF   EQU 0x4206      ; 1 = esta linha da melodia é uma pausa
CM      EQU 0x4207
CI      EQU 0x4208
KEYS    EQU 0x4209
IDC     EQU 0x420A
IDL     EQU 0x420B      ; LED que corre quando nenhuma tecla está apertada
REP     EQU 0x420C

GAP_M   EQU 86          ; silêncio entre as notas
GAP_K   EQU 12
FLASH_M EQU 255         ; tempo em que todos os LEDs ficam acesos
FLASH_REP EQU 5
PK1_M     EQU 8        ; tecla S1: C4
PK1_K     EQU 49
PK2_M     EQU 6        ; tecla S2: E4
PK2_K     EQU 127
PK3_M     EQU 5        ; tecla S3: G4
PK3_K     EQU 116
PK4_M     EQU 4        ; tecla S4: C5
PK4_K     EQU 18
FAIL_M  EQU 16        ; falha: tom grave (C3)
FAIL_K  EQU 109
PI_M    EQU 4           ; espera de cada volta ociosa do piano (~0,9 ms)

        ORG 0x0500
success:                ; o autoteste passou: LEDs todos acesos, música, LEDs todos acesos de novo, piano
        LDI A,0x0F
        STA LEDS
        CALL flash
        LDI A,0
        STA LEDS
        LDI HL,notas
        CALL melodia
        LDI A,0x0F
        STA LEDS
        CALL flash
        JMP piano

; fail_handler: algum teste do autoteste falhou. Os LEDs mostram o número do último teste que PASSOU e o buzzer faz um zumbido grave.
fail_handler:
        LDA GPIO_OUT
        LDI B,0x0F
        AND
        STA LEDS
        LDI A,0
        STA RESTF
        STA BZ
fh_loop:
        LDI A,FAIL_M
        STA TM
        LDI A,FAIL_K
        STA TK
        LDI A,0xFF
        STA NTL
        STA NTH
        CALL tone
        JMP fh_loop

; flash: LEDs = LEDS, buzzer mudo, por FLASH_REP * ~(FLASH_M voltas)
flash:  LDI A,0
        STA BZ
        LDA LEDS
        STA GPIO_OUT
        LDI A,FLASH_REP
        STA REP
fl_1:   LDI A,FLASH_M
        STA TM
        LDI A,0
        STA TK
        CALL atraso
        LDA REP
        LDI B,1
        SUB
        STA REP
        JNZ fl_1
        RET

; atraso: espera TM*(256 iterações) + TK iterações do laço interno. Altera A, B, CM, CI.
atraso: LDA TM
        STA CM
at_m:   LDA CM
        LDI B,0
        CMP
        JZ at_k
        LDI A,0
        STA CI
at_i:   LDA CI
        LDI B,1
        SUB
        STA CI
        JNZ at_i
        LDA CM
        LDI B,1
        SUB
        STA CM
        JMP at_m
at_k:   LDA TK
        LDI B,0
        CMP
        JZ at_fim
        STA CI
at_j:   LDA CI
        LDI B,1
        SUB
        STA CI
        JNZ at_j
at_fim: RET

; tone: NT meios períodos de (TM,TK). A cada um inverte o bit do buzzer (se RESTF = 1, fica mudo). Altera A, B.
tone:   LDA RESTF
        LDI B,0
        CMP
        JNZ t_rest
        LDA BZ
        LDI B,0x80
        XOR
        STA BZ
        JMP t_out
t_rest: LDI A,0
        STA BZ
t_out:  LDA BZ
        LDB LEDS
        OR
        STA GPIO_OUT
        CALL atraso
        LDA NTL
        LDI B,1
        SUB
        STA NTL
        JC t_nb
        LDA NTH
        LDI B,1
        SUB
        STA NTH
t_nb:   LDA NTL
        LDB NTH
        OR
        JNZ tone
        RET

; gap: silêncio curto entre as notas
gap:    LDI A,0
        STA BZ
        LDA LEDS
        STA GPIO_OUT
        LDI A,GAP_M
        STA TM
        LDI A,GAP_K
        STA TK
        CALL atraso
        RET

; melodia: HL aponta para a tabela (5 bytes por linha: flag, M, K, NTL, NTH; flag 0 = nota, 1 = pausa, 2 = fim)
melodia:
m_prox: LDA (HL)
        STA RESTF
        LDI B,2
        CMP
        JZ m_fim
        INC HL
        LDA (HL)
        STA TM
        INC HL
        LDA (HL)
        STA TK
        INC HL
        LDA (HL)
        STA NTL
        INC HL
        LDA (HL)
        STA NTH
        INC HL
        LDA RESTF
        LDI B,0
        CMP
        JNZ m_play
        LDA LEDS                ; os LEDs contam as notas em binário
        LDI B,1
        ADD
        LDI B,0x0F
        AND
        STA LEDS
m_play: CALL tone
        LDA RESTF
        LDI B,0
        CMP
        JNZ m_prox
        CALL gap
        JMP m_prox
m_fim:  RET

; piano: S1..S4 tocam C4, E4, G4, C5 enquanto apertadas; os LEDs espelham as teclas; sem tecla, um LED corre devagar.
; S1 + S4 apertadas juntas executam HLT (para a CPU e acende o LED de HALT do painel).
piano:  LDI A,1
        STA IDL
        LDI A,0
        STA IDC
p_ler:  LDA GPIO_IN
        LDI B,0x0F
        AND
        STA KEYS
        LDI B,9                 ; S1 + S4 juntas: PARA a CPU (acende o LED de HALT do painel); o RESET reinicia
        CMP
        JNZ p_nstop
        LDI A,0
        STA GPIO_OUT
        HLT
p_nstop: LDA KEYS
        LDI B,0
        CMP
        JZ p_idle
        LDA KEYS
        STA LEDS
        LDI B,1
        AND
        JNZ p_k1
        LDA KEYS
        LDI B,2
        AND
        JNZ p_k2
        LDA KEYS
        LDI B,4
        AND
        JNZ p_k3
        LDI A,PK4_M
        STA TM
        LDI A,PK4_K
        STA TK
        JMP p_tom
p_k1:   LDI A,PK1_M
        STA TM
        LDI A,PK1_K
        STA TK
        JMP p_tom
p_k2:   LDI A,PK2_M
        STA TM
        LDI A,PK2_K
        STA TK
        JMP p_tom
p_k3:   LDI A,PK3_M
        STA TM
        LDI A,PK3_K
        STA TK
p_tom:  LDA BZ
        LDI B,0x80
        XOR
        STA BZ
        LDB LEDS
        OR
        STA GPIO_OUT
        CALL atraso
        JMP p_ler
p_idle: LDI A,0
        STA BZ
        LDA IDL
        STA GPIO_OUT
        LDI A,PI_M
        STA TM
        LDI A,0
        STA TK
        CALL atraso
        LDA IDC
        LDI B,1
        ADD
        STA IDC
        JNZ p_ler
        LDA IDL
        SHL
        STA IDL
        LDI B,0x10
        AND
        JZ p_ler
        LDI A,1
        STA IDL
        JMP p_ler

; tabela da melodia
notas:
        DB 0, 6, 128, 185, 0      ; compasso 1: E4 (2 colcheias)
        DB 0, 6, 128, 185, 0      ; compasso 1: E4 (2 colcheias)
        DB 0, 6, 128, 126, 1      ; compasso 1: E4 (4 colcheias)
        DB 0, 6, 128, 185, 0      ; compasso 2: E4 (2 colcheias)
        DB 0, 6, 128, 185, 0      ; compasso 2: E4 (2 colcheias)
        DB 0, 6, 128, 126, 1      ; compasso 2: E4 (4 colcheias)
        DB 0, 6, 128, 185, 0      ; compasso 3: E4 (2 colcheias)
        DB 0, 5, 118, 220, 0      ; compasso 3: G4 (2 colcheias)
        DB 0, 8, 50, 225, 0      ; compasso 3: C4 (3 colcheias)
        DB 0, 7, 77, 76, 0      ; compasso 3: D4 (1 colcheias)
        DB 0, 6, 128, 10, 3      ; compasso 4: E4 (8 colcheias)
        DB 0, 6, 34, 196, 0      ; compasso 5: F4 (2 colcheias)
        DB 0, 6, 34, 196, 0      ; compasso 5: F4 (2 colcheias)
        DB 0, 6, 34, 44, 1      ; compasso 5: F4 (3 colcheias)
        DB 0, 6, 34, 91, 0      ; compasso 5: F4 (1 colcheias)
        DB 0, 6, 34, 196, 0      ; compasso 6: F4 (2 colcheias)
        DB 0, 6, 128, 185, 0      ; compasso 6: E4 (2 colcheias)
        DB 0, 6, 128, 185, 0      ; compasso 6: E4 (2 colcheias)
        DB 0, 6, 128, 86, 0      ; compasso 6: E4 (1 colcheias)
        DB 0, 6, 128, 86, 0      ; compasso 6: E4 (1 colcheias)
        DB 0, 6, 128, 185, 0      ; compasso 7: E4 (2 colcheias)
        DB 0, 7, 77, 164, 0      ; compasso 7: D4 (2 colcheias)
        DB 0, 7, 77, 164, 0      ; compasso 7: D4 (2 colcheias)
        DB 0, 6, 128, 185, 0      ; compasso 7: E4 (2 colcheias)
        DB 0, 7, 77, 85, 1      ; compasso 8: D4 (4 colcheias)
        DB 0, 5, 118, 199, 1      ; compasso 8: G4 (4 colcheias)
        DB 1, 86, 18, 60, 0      ; pausa de 1,2 s antes de recomeçar
        DB 2, 0, 0, 0, 0                    ; fim da melodia
