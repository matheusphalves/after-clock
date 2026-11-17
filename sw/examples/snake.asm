; =====================================================================================
; SNAKE para o After Clock — carregado pelo monitor (L) e executado com G
;
;   Campo de 16 x 16 células, desenhado no terminal com sequências ANSI. Teclas: W A S D, Q sai.
;   A cobra anda sozinha; a cada "tick" lê a última tecla, move a cabeça, apaga a cauda
;   (ou cresce, se comeu) e espera. Termina ao bater na parede, em si mesma ou ao fazer 25 pontos.
;
;   Montar e jogar na simulação:   sw/boot/jogar_snake.sh
;
; Memória (RAM de usuário 0x4000-0x4FFF):
;   0x4000...   este programa (código, textos e o trecho auto-modificável "tramp")
;   0x4800      variáveis
;   0x4900      MAP: 256 bytes, um por célula (índice = y*16 + x): 0 vazia, 1 cobra, 2 comida
;   0x4A00      SX: coluna de cada segmento no anel de 32 posições;   0x4A20  SY: linha
; =====================================================================================

; ---- Tabela de chamadas do sistema (monitor)
SYS_PUTC   EQU 0x0010
SYS_PUTS   EQU 0x0016

; ---- E/S
UART_DATA  EQU 0xF000
UART_STAT  EQU 0xF001
RX_VALID   EQU 0x01

; ---- Ajustes do jogo
DELAY_UNITS EQU 1           ; atraso de cada passo, em unidades de ~27 mil ciclos (1 = simulação).
                            ; Na placa, 100 ms = 5 milhões de ciclos = cerca de 186 unidades.
WIN_SCORE   EQU 25

; ---- Variáveis
DIRX       EQU 0x4800       ; direção atual: 0x01 (+1), 0xFF (-1) ou 0x00
DIRY       EQU 0x4801
PENDX      EQU 0x4802       ; direção pedida pela última tecla
PENDY      EQU 0x4803
HX         EQU 0x4804       ; posição da cabeça
HY         EQU 0x4805
NX         EQU 0x4806       ; posição da nova cabeça
NY         EQU 0x4807
HEADI      EQU 0x4808       ; índice da cabeça no anel
TAILI      EQU 0x4809       ; índice da cauda no anel
SCORE      EQU 0x480A
RND        EQU 0x480B       ; estado do gerador pseudoaleatório
FX         EQU 0x480C       ; comida
FY         EQU 0x480D
CX         EQU 0x480E       ; célula a desenhar / consultar
CY         EQU 0x480F
ROWV       EQU 0x4810       ; posição do cursor na tela
COLV       EQU 0x4811
TMP1       EQU 0x4812
TMP2       EQU 0x4813
DLY        EQU 0x4814       ; contador externo do atraso
DLI        EQU 0x4815       ; contador interno do atraso
QUITF      EQU 0x4816       ; 1 = o jogador apertou Q
GROWF      EQU 0x4817       ; 1 = este passo comeu a comida
CELLCH     EQU 0x4818
CELLV      EQU 0x4819
CNT2       EQU 0x481A
BROW       EQU 0x481B

MAP        EQU 0x4900
SX         EQU 0x4A00
SY         EQU 0x4A20

; =====================================================================================
        ORG 0x4000

start:  LDI A,0
        STA QUITF
        STA SCORE
        STA TAILI
        STA DIRY
        STA PENDY
        LDI A,1
        STA DIRX
        STA PENDX               ; começa indo para a direita
        LDI A,0xFF
        STA HEADI               ; o primeiro push_head vai para o índice 0
        LDI A,0xA5
        STA RND                 ; semente fixa: o jogo é reproduzível
        ; limpa o mapa (256 bytes)
        LDI HL,MAP
        LDI A,0
        STA CNT2
clr:    LDI A,0
        STA (HL)
        INC HL
        LDA CNT2
        LDI B,1
        SUB
        STA CNT2
        JNZ clr                 ; começa em 0: dá 256 voltas
        ; tela
        LDI HL,txt_clear
        CALL SYS_PUTS
        CALL draw_border
        ; corpo inicial: (6,8) (7,8) (8,8), cabeça em (8,8)
        LDI A,8
        STA CY
        LDI A,6
        STA CX
        CALL push_head
        LDI A,'o'
        CALL draw_cell
        LDI A,7
        STA CX
        CALL push_head
        LDI A,'o'
        CALL draw_cell
        LDI A,8
        STA CX
        STA HX
        STA HY
        CALL push_head
        LDI A,'@'
        CALL draw_cell
        CALL new_food
        CALL draw_score

; ---- Um passo do jogo
loop:   CALL delay              ; espera (e lê as teclas)
        LDA QUITF
        LDI B,0
        CMP
        JNZ sair
        CALL apply_dir
        ; nova cabeça = cabeça + direção
        LDA HX
        LDB DIRX
        ADD
        STA NX
        LDA HY
        LDB DIRY
        ADD
        STA NY
        ; parede? (x ou y >= 16; -1 vira 255)
        LDA NX
        LDI B,16
        CMP
        JC fim_jogo
        LDA NY
        LDI B,16
        CMP
        JC fim_jogo
        ; o que há na célula de destino?
        LDA NY
        SHL
        SHL
        SHL
        SHL
        LDB NX
        ADD
        CALL hl_map
        LDA (HL)
        STA CELLV
        LDI B,2
        CMP
        JZ comeu
        LDI B,0
        CMP
        JNZ fim_jogo            ; é o corpo
        CALL remove_tail
        LDI A,0
        STA GROWF
        JMP mover
comeu:  LDI A,1
        STA GROWF
mover:  LDA HX                  ; a cabeça antiga vira corpo
        STA CX
        LDA HY
        STA CY
        LDI A,'o'
        CALL draw_cell
        LDA NX                  ; nova cabeça
        STA HX
        STA CX
        LDA NY
        STA HY
        STA CY
        CALL push_head
        LDI A,'@'
        CALL draw_cell
        LDA GROWF
        LDI B,0
        CMP
        JZ loop                 ; não comeu: próximo passo
        LDA SCORE
        LDI B,1
        ADD
        STA SCORE
        CALL draw_score
        LDA SCORE
        LDI B,WIN_SCORE
        CMP
        JZ venceu
        CALL new_food
        JMP loop

fim_jogo:
        LDI A,21
        STA ROWV
        LDI A,1
        STA COLV
        CALL goto
        LDI HL,txt_fim
        CALL SYS_PUTS
        LDA SCORE
        CALL put_dec
        JMP sair
venceu: LDI A,21
        STA ROWV
        LDI A,1
        STA COLV
        CALL goto
        LDI HL,txt_win
        CALL SYS_PUTS
sair:   LDI HL,txt_sair
        CALL SYS_PUTS
        RET                     ; volta ao monitor

; =====================================================================================
; Lógica do jogo
; =====================================================================================

; apply_dir: adota a direção pedida, exceto se for o sentido contrário ao atual.
apply_dir:
        LDA DIRX
        LDB PENDX
        ADD
        JNZ ad_ok               ; x não se anula: não é reversa
        LDA DIRY
        LDB PENDY
        ADD
        JZ ad_fim               ; x e y se anulam: reversa, ignora
ad_ok:  LDA PENDX
        STA DIRX
        LDA PENDY
        STA DIRY
ad_fim: RET

; cell_index: A = CY*16 + CX
cell_index:
        LDA CY
        SHL
        SHL
        SHL
        SHL
        LDB CX
        ADD
        RET

; remove_tail: apaga a cauda (tela, mapa) e avança TAILI.
remove_tail:
        LDA TAILI
        CALL hl_sx
        LDA (HL)
        STA CX
        LDA TAILI
        CALL hl_sy
        LDA (HL)
        STA CY
        CALL cell_index
        CALL hl_map
        LDI A,0
        STA (HL)
        LDI A,' '
        CALL draw_cell
        LDA TAILI
        LDI B,1
        ADD
        LDI B,0x1F
        AND
        STA TAILI
        RET

; push_head: grava (CX,CY) como nova cabeça no anel e marca o mapa.
push_head:
        LDA HEADI
        LDI B,1
        ADD
        LDI B,0x1F
        AND
        STA HEADI
        CALL hl_sx
        LDA CX
        STA (HL)
        LDA HEADI
        CALL hl_sy
        LDA CY
        STA (HL)
        CALL cell_index
        CALL hl_map
        LDI A,1
        STA (HL)
        RET

; new_food: sorteia uma célula livre, marca 2 no mapa e desenha '*'.
new_food:
nf_tenta:
        CALL rand_step
        LDA RND
        LDI B,0x0F
        AND
        STA FX
        LDA RND
        SHR
        SHR
        SHR
        SHR
        STA FY
        SHL
        SHL
        SHL
        SHL
        LDB FX
        ADD
        CALL hl_map
        LDA (HL)
        LDI B,0
        CMP
        JNZ nf_tenta            ; ocupada: sorteia de novo
        LDI A,2
        STA (HL)
        LDA FX
        STA CX
        LDA FY
        STA CY
        LDI A,'*'
        CALL draw_cell
        RET

; rand_step: um passo de um LFSR de 8 bits (polinômio 0xB8).
rand_step:
        LDA RND
        SHR
        JC rs_x
        STA RND
        RET
rs_x:   LDI B,0xB8
        XOR
        STA RND
        RET

; poll_key: se chegou uma tecla, lê e converte em direção pedida (PENDX/PENDY) ou QUITF.
poll_key:
        LDA UART_STAT
        LDI B,RX_VALID
        AND
        JZ pk_fim
        LDA UART_DATA           ; consome o byte
        LDI B,'a'
        CMP
        JC pk_up
        JMP pk_cmp
pk_up:  LDI B,0x20
        SUB                     ; minúscula -> maiúscula
pk_cmp: LDI B,'W'
        CMP
        JZ pk_w
        LDI B,'S'
        CMP
        JZ pk_s
        LDI B,'A'
        CMP
        JZ pk_a
        LDI B,'D'
        CMP
        JZ pk_d
        LDI B,'Q'
        CMP
        JZ pk_q
        RET
pk_w:   LDI A,0
        STA PENDX
        LDI A,0xFF
        STA PENDY
        RET
pk_s:   LDI A,0
        STA PENDX
        LDI A,1
        STA PENDY
        RET
pk_a:   LDI A,0xFF
        STA PENDX
        LDI A,0
        STA PENDY
        RET
pk_d:   LDI A,1
        STA PENDX
        LDI A,0
        STA PENDY
        RET
pk_q:   LDI A,1
        STA QUITF
pk_fim: RET

; delay: espera DELAY_UNITS * 256 voltas, consultando o teclado a cada volta.
delay:  LDI A,DELAY_UNITS
        STA DLY
dl_ext: LDI A,0
        STA DLI
dl_int: CALL poll_key
        LDA DLI
        LDI B,1
        SUB
        STA DLI
        JNZ dl_int
        LDA DLY
        LDI B,1
        SUB
        STA DLY
        JNZ dl_ext
        RET

; =====================================================================================
; Acesso a posições calculadas. A CPU não lê o HL: cada rotina escreve os operandos de
; "LDI HL,nnnn" no trecho "tramp" (que está na RAM, junto com o programa) e o executa.
; =====================================================================================
hl_map: STA tramp+1             ; A = índice (0..255)  ->  HL = MAP + A
        LDI A,>MAP
        STA tramp+2
        CALL tramp
        RET
hl_sx:  STA tramp+1             ; A = i (0..31)  ->  HL = SX + i
        LDI A,>SX
        STA tramp+2
        CALL tramp
        RET
hl_sy:  LDI B,0x20              ; A = i (0..31)  ->  HL = SY + i   (SY = SX + 0x20)
        ADD
        STA tramp+1
        LDI A,>SX
        STA tramp+2
        CALL tramp
        RET

; =====================================================================================
; Desenho (ANSI)
; =====================================================================================
; put_dec: imprime A (0..99) em decimal, sem zero à esquerda.
put_dec:
        STA TMP1
        LDI A,0
        STA TMP2                ; dezenas
pd_loop:
        LDA TMP1
        LDI B,10
        CMP
        JC pd_sub               ; TMP1 >= 10
        JMP pd_fim
pd_sub: SUB
        STA TMP1
        LDA TMP2
        LDI B,1
        ADD
        STA TMP2
        JMP pd_loop
pd_fim: LDA TMP2
        LDI B,0
        CMP
        JZ pd_uni
        LDI B,'0'
        ADD
        CALL SYS_PUTC
pd_uni: LDA TMP1
        LDI B,'0'
        ADD
        CALL SYS_PUTC
        RET

; goto: move o cursor para (ROWV, COLV):  ESC [ linha ; coluna H
goto:   LDI A,27
        CALL SYS_PUTC
        LDI A,'['
        CALL SYS_PUTC
        LDA ROWV
        CALL put_dec
        LDI A,';'
        CALL SYS_PUTC
        LDA COLV
        CALL put_dec
        LDI A,'H'
        CALL SYS_PUTC
        RET

; draw_cell: A = caractere; desenha duas vezes na célula (CX,CY) (cada célula tem 2 colunas).
draw_cell:
        STA CELLCH
        LDA CY
        LDI B,2
        ADD
        STA ROWV                ; linha da tela = y + 2
        LDA CX
        SHL
        LDI B,2
        ADD
        STA COLV                ; coluna da tela = 2*x + 2
        CALL goto
        LDA CELLCH
        CALL SYS_PUTC
        LDA CELLCH
        CALL SYS_PUTC
        RET

; draw_border: moldura de '#' (34 colunas x 18 linhas) em volta do campo.
draw_border:
        LDI A,1
        STA ROWV
        STA COLV
        CALL goto
        CALL hline
        LDI A,2
        STA BROW
db_lado:
        LDA BROW
        STA ROWV
        LDI A,1
        STA COLV
        CALL goto
        LDI A,'#'
        CALL SYS_PUTC
        LDI A,34
        STA COLV
        CALL goto
        LDI A,'#'
        CALL SYS_PUTC
        LDA BROW
        LDI B,1
        ADD
        STA BROW
        LDI B,18
        CMP
        JNZ db_lado
        LDI A,18
        STA ROWV
        LDI A,1
        STA COLV
        CALL goto
        CALL hline
        RET

hline:  LDI A,34
        STA CNT2
hl_l:   LDI A,'#'
        CALL SYS_PUTC
        LDA CNT2
        LDI B,1
        SUB
        STA CNT2
        JNZ hl_l
        RET

draw_score:
        LDI A,20
        STA ROWV
        LDI A,1
        STA COLV
        CALL goto
        LDI HL,txt_score
        CALL SYS_PUTS
        LDA SCORE
        CALL put_dec
        RET

; =====================================================================================
; Dados (ficam na RAM junto com o programa, por isso "tramp" pode ser modificado)
tramp:     DB 0x83, 0x00, 0x00, 0x09        ; LDI HL,nnnn ; RET
txt_clear: DB 27, "[2J", 27, "[?25l", 0     ; limpa a tela e esconde o cursor
txt_score: DB "Pontos: ", 0
txt_fim:   DB "FIM DE JOGO! pontos: ", 0
txt_win:   DB "VOCE VENCEU!", 0
txt_sair:  DB 27, "[?25h", 27, "[23;1H", 0  ; mostra o cursor e vai para baixo da tela
