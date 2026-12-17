; =====================================================================================
; SNAKE para o After Clock — carregado pelo monitor (L) e executado com G
;
;   Campo de 16 x 16 células, desenhado no terminal com sequências ANSI.
;   Tela de atração: a cobra anda sozinha em direção aleatória (vira ao bater na parede)
;   e mostra "APERTE SPACE". SPACE inicia o jogo. Durante o jogo: W A S D movem,
;   R reinicia a partida a qualquer momento, Q volta ao SO. Na tela final, R reinicia e Q sai.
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
; GPIO_IN (0xF002): botões do painel. Bits [3:0] = teclas físicas (W,A,S,D).
; Bits [5:4] ficam reservados para R e Q quando houver pinos (ver Opção 2).
GPIO_IN    EQU 0xF002
BTN_W      EQU 0x01        ; GPIO_IN[0] -> cima
BTN_A      EQU 0x02        ; GPIO_IN[1] -> esquerda
BTN_S      EQU 0x04        ; GPIO_IN[2] -> baixo
BTN_D      EQU 0x08        ; GPIO_IN[3] -> direita
; BTN_R    EQU 0x10        ; GPIO_IN[4] -> reinicia (sem pino na placa atual)
; BTN_Q    EQU 0x20        ; GPIO_IN[5] -> sai     (sem pino na placa atual)

; ---- Teclas (ASCII)
KEY_SPACE  EQU 0x20        ; inicia o jogo a partir da tela de atração
KEY_R      EQU 'R'         ; reinicia uma nova partida (tratada em poll_key)

; ---- Ajustes do jogo
; DELAY_UNITS controla o tempo de cada passo. Cada unidade ~= 27 mil ciclos de clock.
; Na placa (50 MHz): 186 ~= 100 ms/passo (ritmo classico e jogavel de Snake).
; Limite: 1..255 (o contador e carregado com LDI A, imediato de 8 bits).
; Ao simular no Questa, baixe para 1 (senao cada passo leva segundos de relogio real).
DELAY_UNITS EQU 150
WIN_SCORE   EQU 30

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
STARTF     EQU 0x481C       ; 1 = apertou SPACE na atração (começa o jogo)
RSTF       EQU 0x481D       ; 1 = apertou R (reinicia a partida)
SPSAV_LO   EQU 0x481E       ; SP do monitor salvo na entrada (para Q/RET)
SPSAV_HI   EQU 0x481F
GPREV      EQU 0x4820       ; estado anterior dos botões (detecção de borda p/ R e Q)

MAP        EQU 0x4900
SX         EQU 0x4A00
SY         EQU 0x4A20

; =====================================================================================
        ORG 0x4000

; =====================================================================================
; Ponto de entrada. O monitor chega aqui via "CALL GOTRAMP" (um JMP), então a pilha
; tem só o endereço de retorno para o monitor em 0x5FFE/0x5FFF, com SP = 0x5FFE.
; Fixamos SP nesse valor em cada (re)início para que R possa saltar para "start" de
; qualquer profundidade de sub-rotina sem vazar a pilha, e o RET final (Q) volte certo.
; =====================================================================================
boot:   LDI SP,0x5FFE           ; posição da pilha logo após o CALL do monitor
        JMP attract

; =====================================================================================
; Tela de atração: uma cobra anda sozinha em direção pseudoaleatória, virando ao bater
; na parede. Mostra "APERTE SPACE". SPACE inicia o jogo; Q volta ao SO.
; Reusa o anel de segmentos (SX/SY), o mapa e as rotinas de desenho do jogo.
; =====================================================================================
attract:
        LDI A,0
        STA TAILI
        STA STARTF
        STA QUITF
        STA DIRY
        LDI A,1
        STA DIRX                ; começa indo para a direita
        LDI A,0xFF
        STA HEADI               ; o primeiro push_head vai para o índice 0
        LDI A,0x3C
        STA RND                 ; semente da demo (diferente da semente do jogo)
        ; limpa o mapa (256 bytes)
        LDI HL,MAP
        LDI A,0
        STA CNT2
at_clr: LDI A,0
        STA (HL)
        INC HL
        LDA CNT2
        LDI B,1
        SUB
        STA CNT2
        JNZ at_clr
        ; tela
        LDI HL,txt_clear
        CALL SYS_PUTS
        CALL draw_border
        ; cobra inicial de 3 segmentos: (6,8) (7,8) cabeça (8,8)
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
        ; mensagem "APERTE SPACE"
        LDI A,20
        STA ROWV
        LDI A,1
        STA COLV
        CALL goto
        LDI HL,txt_press
        CALL SYS_PUTS
        LDI HL,txt_commands
        CALL SYS_PUTS

; ---- laço da atração: um passo "demo" por tick
at_loop:
        CALL delay              ; espera e lê o teclado (seta STARTF/QUITF/RSTF)
        LDA QUITF
        LDI B,0
        CMP
        JNZ at_sair             ; Q: volta ao SO
        LDA STARTF
        LDI B,0
        CMP
        JNZ start               ; SPACE: começa o jogo de verdade
        ; nova cabeça = cabeça + direção atual
        LDA HX
        LDB DIRX
        ADD
        STA NX
        LDA HY
        LDB DIRY
        ADD
        STA NY
        ; bateu na parede? (coordenada >= 16; o -1 vira 255, também >= 16)
        LDA NX
        LDI B,16
        CMP
        JC at_vira              ; NX >= 16: fora
        LDA NY
        LDI B,16
        CMP
        JC at_vira              ; NY >= 16: fora
        JMP at_anda
at_vira:
        CALL at_new_dir         ; escolhe uma direção aleatória válida
        JMP at_loop             ; recalcula no próximo tick, sem desenhar fora
at_anda:
        ; move o corpo pelo anel: apaga a cauda e empilha a nova cabeça
        CALL remove_tail
        LDA HX                  ; a cabeça antiga vira corpo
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
        JMP at_loop
at_sair:
        LDI HL,txt_sair
        CALL SYS_PUTS
        RET                     ; volta ao monitor

; at_new_dir: sorteia uma direção (cima/baixo/esq/dir) que não leve de imediato para
; fora da arena a partir da cabeça atual (HX,HY). Tenta até achar uma válida.
at_new_dir:
        CALL rand_step
        LDA RND
        LDI B,0x03
        AND                     ; 0..3 -> uma das quatro direções
        STA TMP1
        LDI B,0
        CMP
        JZ and_up
        LDA TMP1
        LDI B,1
        CMP
        JZ and_down
        LDA TMP1
        LDI B,2
        CMP
        JZ and_left
        ; 3 -> direita
and_right:
        LDA HX
        LDI B,15
        CMP
        JZ at_new_dir           ; já na borda direita: tenta de novo
        LDI A,1
        STA DIRX
        LDI A,0
        STA DIRY
        RET
and_left:
        LDA HX
        LDI B,0
        CMP
        JZ at_new_dir           ; já na borda esquerda
        LDI A,0xFF
        STA DIRX
        LDI A,0
        STA DIRY
        RET
and_up:
        LDA HY
        LDI B,0
        CMP
        JZ at_new_dir           ; já no topo
        LDI A,0
        STA DIRX
        LDI A,0xFF
        STA DIRY
        RET
and_down:
        LDA HY
        LDI B,15
        CMP
        JZ at_new_dir           ; já embaixo
        LDI A,0
        STA DIRX
        LDI A,1
        STA DIRY
        RET

; =====================================================================================
start:  LDI SP,0x5FFE           ; pilha limpa a cada partida (permite R de qualquer lugar)
        LDI A,0
        STA QUITF
        STA RSTF
        STA STARTF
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
        LDA RSTF
        LDI B,0
        CMP
        JNZ start               ; R: reinicia a partida imediatamente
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
        JMP end_wait
venceu: LDI A,21
        STA ROWV
        LDI A,1
        STA COLV
        CALL goto
        LDI HL,txt_win
        CALL SYS_PUTS

; end_wait: tela final. Mostra a dica e espera R (nova partida) ou Q (volta ao SO).
end_wait:
        LDI A,0
        STA RSTF
        STA QUITF
        LDI A,22
        STA ROWV
        LDI A,1
        STA COLV
        CALL goto
        LDI HL,txt_again
        CALL SYS_PUTS
ew_loop:
        CALL poll_key
        CALL poll_gpio
        LDA RSTF
        LDI B,0
        CMP
        JNZ start               ; R: nova partida
        LDA QUITF
        LDI B,0
        CMP
        JZ ew_loop              ; nada ainda: continua esperando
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
        LDI B,KEY_R
        CMP
        JZ pk_r
        LDI B,KEY_SPACE
        CMP
        JZ pk_space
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
        RET
pk_r:   LDI A,1                 ; R: pede reinício de partida
        STA RSTF
        RET
pk_space:
        LDI A,1                 ; SPACE: pede início (só a atração observa STARTF)
        STA STARTF
pk_fim: RET

; poll_gpio: lê os botões físicos em GPIO_IN (0xF002) e pede direção.
; Os 4 botões de direção são lidos por NÍVEL: enquanto pressionados, reafirmam a
; direção (mesmo efeito de manter uma tecla). Reusa os handlers pk_w/pk_a/pk_s/pk_d.
; R e Q ficam para a Opção 2 (precisam de pino); a lógica de borda já está pronta abaixo.
poll_gpio:
        LDA GPIO_IN
        STA TMP1                ; guarda a leitura dos botões
        LDI B,BTN_W
        AND
        JZ pg_a
        CALL pk_w
pg_a:   LDA TMP1
        LDI B,BTN_A
        AND
        JZ pg_s
        CALL pk_a
pg_s:   LDA TMP1
        LDI B,BTN_S
        AND
        JZ pg_d
        CALL pk_s
pg_d:   LDA TMP1
        LDI B,BTN_D
        AND
        JZ pg_rq
        CALL pk_d
pg_rq:
        ; ---- Opção 2 (R e Q por borda): descomente quando BTN_R/BTN_Q tiverem pino.
        ; Borda = bit está 1 agora e estava 0 antes. novo = atual AND (NOT anterior).
        ;   LDA TMP1
        ;   STA TMP2            ; TMP2 = leitura atual
        ;   LDA GPREV
        ;   NOT                 ; A = NOT anterior
        ;   LDI B,0             ; (B não usado aqui; mantém padrão)
        ;   STA GPREV           ; cuidado: reescrever GPREV só no fim (ver abaixo)
        ; Implementação correta da borda:
        ;   LDA GPREV
        ;   NOT                 ; ~anterior
        ;   MOV B,A             ; B = ~anterior
        ;   LDA TMP1            ; A = atual
        ;   AND                 ; A = atual & ~anterior = bordas de subida
        ;   STA TMP2            ; TMP2 = bordas novas
        ;   LDI B,BTN_R
        ;   AND
        ;   JZ pg_q
        ;   CALL pk_r
        ; pg_q:
        ;   LDA TMP2
        ;   LDI B,BTN_Q
        ;   AND
        ;   JZ pg_save
        ;   CALL pk_q
        ; pg_save:
        ;   LDA TMP1
        ;   STA GPREV           ; memoriza o estado para a próxima borda
        RET

; delay: espera DELAY_UNITS * 256 voltas, consultando o teclado a cada volta.
delay:  LDI A,DELAY_UNITS
        STA DLY
dl_ext: LDI A,0
        STA DLI
dl_int: CALL poll_key
        CALL poll_gpio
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
txt_score: DB "Pontos calculados: ", 0
txt_fim:   DB "FIM DE JOGO! pontos: ", 0
txt_win:   DB "VOCE VENCEU!", 0
txt_press: DB "APERTE SPACE PARA INICIAR   (Q sai)", 0     ; tela de atração
txt_commands: DB " AWSD/d-pad na placa para movimentar", 0 
txt_again: DB "R reinicia   Q volta ao sistema", 0
txt_sair:  DB 27, "[?25h", 27, "[23;1H", 0  ; mostra o cursor e vai para baixo da tela
