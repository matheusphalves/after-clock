; =====================================================================================
; After Clock — SISTEMA OPERACIONAL (monitor)                      [CPU v2]
;
; Este código roda na RAM, a partir de OS_RAM (0x5100). Ele é GUARDADO na ROM como uma imagem e o BOOTLOADER o
; copia para a RAM e salta para cá (ver boot.asm). A E/S passa sempre pela BIOS (CALL SYS_xxx, em defs.inc).
;
; Montar tudo:   python3 sw/tools/build_sistema.py
; Simular:       sw/sistema/testar.sh
;
; Comandos (números sempre em hexadecimal):
;   ?                  ajuda
;   D [end]            despeja 16 bytes (sem "end", continua de onde parou)
;   M end b1 b2 ...    grava bytes a partir de "end"
;   G end              executa o programa em "end" (o programa termina com RET)
;   L end              carrega: linhas de bytes em hexa; a linha ".CC" encerra (CC = soma opcional)
;
; Como o monitor fala com o hardware:
;   * a CPU não tem instrução para LER o HL e o HL só é carregado com um valor imediato.
;     Por isso todos os ponteiros ficam na RAM (ADR_*, IDX) e, para apontar o HL para um
;     endereço que só se conhece em tempo de execução, o monitor reescreve os operandos de
;     uma instrução "LDI HL,nnnn / RET" guardada na RAM (TRAMP) e a executa. É código
;     auto-modificável: possível porque a RAM também é executável.
;   * "G" usa o mesmo truque com um "JMP nnnn" (GOTRAMP), porque não existe JMP (HL).
; =====================================================================================

; ---- Mapa da RAM usado pelo SO (o mapa completo está em defs.inc e em notes/sistema-operacional.md)
;      0x4000-0x4FFF  programas do usuário (carregados com L, executados com G)
;      0x5000-0x503F  LINEBUF: a linha digitada
;      0x5040-0x50FF  variáveis e trechos de código do SO
;      0x5100-0x59FF  o próprio SO (este código, copiado da ROM pelo bootloader)
LINEBUF    EQU 0x5000
LINEMAX    EQU 63           ; máximo de caracteres por linha
LEN        EQU 0x5040       ; quantos caracteres há na linha
IDX        EQU 0x5041       ; posição de leitura (análise) na linha
VAL_LO     EQU 0x5042       ; último número lido (16 bits)
VAL_HI     EQU 0x5043
NDIG       EQU 0x5044       ; quantos dígitos hexa o último número tinha (0 = não havia número)
ADR_LO     EQU 0x5045       ; endereço corrente de D / M / L (16 bits)
ADR_HI     EQU 0x5046
CNT        EQU 0x5047       ; contador de bytes
SUM        EQU 0x5048       ; soma dos bytes gravados (checksum)
TMP        EQU 0x5049
PTRAMP     EQU 0x5050       ; 83 lo hi 09 = "LDI HL,nnnn ; RET"  (aponta o HL para a linha)
TRAMP      EQU 0x5054       ; 83 lo hi 09 = "LDI HL,nnnn ; RET"  (aponta o HL para ADR)
GOTRAMP    EQU 0x5058       ; 90 lo hi    = "JMP nnnn"
; Diretório e cópia dos aplicativos residentes.
APP_PTR_LO EQU 0x505B       ; ponteiro corrente na tabela app_dir (16 bits)
APP_PTR_HI EQU 0x505C
APP_INDEX  EQU 0x505D       ; índice selecionado/listado
APP_SRC_LO EQU 0x505E       ; origem corrente na ROM (16 bits)
APP_SRC_HI EQU 0x505F
APP_LEN_LO EQU 0x5060       ; bytes restantes da cópia (16 bits)
APP_LEN_HI EQU 0x5061
APP_TMP    EQU 0x5062       ; byte transportado da ROM para a RAM
APP_DST_LO EQU 0x5063       ; destino corrente na RAM (16 bits)
APP_DST_HI EQU 0x5064
APP_SRC_TRAMP EQU 0x5068     ; 83 lo hi 09 = LDI HL,origem ; RET
APP_DST_TRAMP EQU 0x506C    ; 83 lo hi 09 = LDI HL,destino ; RET
APP_DIR_TRAMP EQU 0x5070    ; 83 lo hi 09 = LDI HL,ponteiro da tabela ; RET


; =====================================================================================
        ORG OS_RAM           ; o SO roda na RAM: o bootloader o copia da ROM para cá e salta para este endereço
start:  LDI SP,STACK_TOP
        LDI A,4
        STA GPIO_OUT            ; marcador 4: o SO assumiu o controle (o bootloader escreveu 1, 2 e 3)
        ; zera as variáveis que o monitor lê antes de escrever
        LDI A,0
        STA LEN
        STA IDX
        STA ADR_LO
        STA ADR_HI
        STA SUM
        ; monta os trechos de código auto-modificável na RAM
        LDI A,0x83              ; opcode de LDI HL,nnnn
        STA PTRAMP
        STA TRAMP
        LDI A,0x09              ; opcode de RET
        STA PTRAMP+3
        STA TRAMP+3
        LDI A,>LINEBUF          ; PTRAMP aponta sempre para a página da linha
        STA PTRAMP+2
        LDI A,0x90              ; opcode de JMP nnnn
        STA GOTRAMP
        LDI A,0x83              ; tramps do diretório e da cópia
        STA APP_SRC_TRAMP
        STA APP_DST_TRAMP
        STA APP_DIR_TRAMP
        LDI A,0x09
        STA APP_SRC_TRAMP+3
        STA APP_DST_TRAMP+3
        STA APP_DIR_TRAMP+3
        LDI HL,banner
        CALL SYS_PUTS
        LDI A,5
        STA GPIO_OUT            ; marcador 5: banner impresso, o SO está pronto

; ---- Laço principal: prompt, lê a linha, executa o comando
main:   LDI HL,prompt
        CALL SYS_PUTS
        CALL read_line
        LDI A,0
        STA IDX
        CALL skip_sp
        CALL peek               ; A = primeiro caractere
        LDI B,0
        CMP
        JZ main                 ; linha vazia
        CALL toupper
        LDI B,'?'
        CMP
        JZ cmd_help
        LDI B,'D'
        CMP
        JZ cmd_dump
        LDI B,'M'
        CMP
        JZ cmd_mod
        LDI B,'G'
        CMP
        JZ cmd_go
        LDI B,'L'
        CMP
        JZ cmd_load
        LDI B,'P'
        CMP
        JZ cmd_apps
        LDI B,'R'
        CMP
        JZ cmd_run_app
        LDI HL,msg_ruim
        CALL SYS_PUTS
        JMP main

; ---- ?
cmd_help:
        LDI HL,msg_ajuda
        CALL SYS_PUTS
        JMP main

; ---- D [end]
cmd_dump:
        CALL advance            ; pula a letra do comando
        CALL parse_num
        LDA NDIG
        LDI B,0
        CMP
        JZ cd_linha             ; sem argumento: continua do último endereço
        LDA VAL_LO
        STA ADR_LO
        LDA VAL_HI
        STA ADR_HI
cd_linha:
        LDA ADR_HI
        CALL SYS_PRINT_HEX
        LDA ADR_LO
        CALL SYS_PRINT_HEX
        LDI A,':'
        CALL SYS_PUTC
        CALL SYS_PUTSPACE
        CALL set_hl_adr         ; HL = ADR
        LDI A,16
        STA CNT
cd_byte:
        LDA (HL)
        CALL SYS_PRINT_HEX
        CALL SYS_PUTSPACE
        INC HL
        LDA CNT
        LDI B,1
        SUB
        STA CNT
        JNZ cd_byte
        CALL SYS_PUTNL
        LDI A,16
        CALL adr_add            ; ADR += 16
        JMP main

; ---- M end b1 b2 ...
cmd_mod:
        CALL advance
        CALL parse_num
        LDA NDIG
        LDI B,0
        CMP
        JZ erro_arg
        LDA VAL_LO
        STA ADR_LO
        LDA VAL_HI
        STA ADR_HI
        CALL store_bytes
        JMP main

; ---- G end
cmd_go: CALL advance
        CALL parse_num
        LDA NDIG
        LDI B,0
        CMP
        JZ erro_arg
        LDA VAL_LO
        STA GOTRAMP+1
        LDA VAL_HI
        STA GOTRAMP+2
        CALL GOTRAMP            ; salta para o programa; o RET dele volta para cá
        CALL SYS_PUTNL
        JMP main

; ---- L end   (depois, linhas de bytes; ".CC" termina)
cmd_load:
        CALL advance
        CALL parse_num
        LDA NDIG
        LDI B,0
        CMP
        JZ erro_arg
        LDA VAL_LO
        STA ADR_LO
        LDA VAL_HI
        STA ADR_HI
        LDI A,0
        STA SUM
cl_linha:
        LDI HL,msg_load
        CALL SYS_PUTS
        CALL read_line
        LDI A,0
        STA IDX
        CALL skip_sp
        CALL peek
        LDI B,'.'
        CMP
        JZ cl_fim
        CALL store_bytes
        JMP cl_linha
cl_fim: CALL advance            ; pula o '.'
        CALL parse_num          ; soma esperada (opcional)
        LDA NDIG
        LDI B,0
        CMP
        JZ cl_sem
        LDA SUM
        MOV B,A
        LDA VAL_LO
        CMP                     ; esperada - calculada
        JZ cl_ok
        LDI HL,msg_soma
        CALL SYS_PUTS
        LDA SUM
        CALL SYS_PRINT_HEX
        CALL SYS_PUTNL
        JMP main
cl_ok:  LDI HL,msg_ok
        CALL SYS_PUTS
        JMP main
cl_sem: LDI HL,msg_sem
        CALL SYS_PUTS
        JMP main

; ---- P: lista os aplicativos residentes
cmd_apps:
        LDI A,0
        STA APP_INDEX
        LDI A,<app_dir
        STA APP_PTR_LO
        LDI A,>app_dir
        STA APP_PTR_HI
        LDI HL,msg_apps
        CALL SYS_PUTS
ca_loop:
        LDA APP_INDEX
        CALL SYS_PRINT_HEX
        LDI A,':'
        CALL SYS_PUTC
        CALL SYS_PUTSPACE
        CALL set_hl_app_ptr
        CALL SYS_PUTS
        CALL SYS_PUTNL
        LDI A,APP_REC_SIZE
        CALL app_ptr_add
        LDA APP_INDEX
        LDI B,1
        ADD
        STA APP_INDEX
        LDI B,APP_COUNT
        CMP
        JNZ ca_loop
        JMP main

; ---- R índice: copia o aplicativo da ROM para 0x4000 e o executa
cmd_run_app:
        CALL advance
        CALL parse_num
        LDA NDIG
        LDI B,0
        CMP
        JZ erro_app
        LDA VAL_HI
        LDI B,0
        CMP
        JNZ erro_app
        LDA VAL_LO
        LDI B,APP_COUNT
        CMP
        JC erro_app              ; índice >= quantidade: C=1
        STA APP_INDEX
        LDI A,<app_dir
        STA APP_PTR_LO
        LDI A,>app_dir
        STA APP_PTR_HI
ra_find:
        LDA APP_INDEX
        LDI B,0
        CMP
        JZ ra_selected
        LDI A,APP_REC_SIZE
        CALL app_ptr_add
        LDA APP_INDEX
        LDI B,1
        SUB
        STA APP_INDEX
        JMP ra_find
ra_selected:
        CALL set_hl_app_ptr
        ; cada registro tem 8 bytes de nome, depois origem e tamanho
        INC HL
        INC HL
        INC HL
        INC HL
        INC HL
        INC HL
        INC HL
        INC HL
        LDA (HL)
        STA APP_SRC_LO
        INC HL
        LDA (HL)
        STA APP_SRC_HI
        INC HL
        LDA (HL)
        STA APP_LEN_LO
        INC HL
        LDA (HL)
        STA APP_LEN_HI
        CALL copy_app
        LDI A,<USER_BASE
        STA GOTRAMP+1
        LDI A,>USER_BASE
        STA GOTRAMP+2
        CALL GOTRAMP
        CALL SYS_PUTNL
        JMP main

erro_app:
        LDI HL,msg_app
        CALL SYS_PUTS
        JMP main

; ---- set_hl_app_ptr: HL = ponteiro da tabela app_dir. Altera A, HL.
set_hl_app_ptr:
        LDA APP_PTR_LO
        STA APP_DIR_TRAMP+1
        LDA APP_PTR_HI
        STA APP_DIR_TRAMP+2
        CALL APP_DIR_TRAMP
        RET

; ---- app_ptr_add: APP_PTR += A. Altera A, B.
app_ptr_add:
        MOV B,A
        LDA APP_PTR_LO
        ADD
        STA APP_PTR_LO
        JC apa_c
        RET
apa_c:  LDA APP_PTR_HI
        LDI B,1
        ADD
        STA APP_PTR_HI
        RET

; ---- copy_app: copia APP_LEN bytes da ROM APP_SRC para RAM USER_BASE.
copy_app:
        LDI A,0x83
        STA APP_SRC_TRAMP
        STA APP_DST_TRAMP
        LDI A,0x09
        STA APP_SRC_TRAMP+3
        STA APP_DST_TRAMP+3
        LDI A,<USER_BASE
        STA APP_DST_LO
        LDI A,>USER_BASE
        STA APP_DST_HI
ca_copy_loop:
        LDA APP_SRC_LO
        STA APP_SRC_TRAMP+1
        LDA APP_SRC_HI
        STA APP_SRC_TRAMP+2
        CALL APP_SRC_TRAMP
        LDA (HL)
        STA APP_TMP
        LDA APP_DST_LO
        STA APP_DST_TRAMP+1
        LDA APP_DST_HI
        STA APP_DST_TRAMP+2
        CALL APP_DST_TRAMP
        LDA APP_TMP
        STA (HL)
        CALL app_inc_src
        CALL app_inc_dst
        CALL app_dec_len
        JNZ ca_copy_loop
        RET

app_inc_src:
        LDA APP_SRC_LO
        LDI B,1
        ADD
        STA APP_SRC_LO
        JC ais_c
        RET
ais_c:  LDA APP_SRC_HI
        LDI B,1
        ADD
        STA APP_SRC_HI
        RET

app_inc_dst:
        LDA APP_DST_LO
        LDI B,1
        ADD
        STA APP_DST_LO
        JC aid_c
        RET
aid_c:  LDA APP_DST_HI
        LDI B,1
        ADD
        STA APP_DST_HI
        RET

app_dec_len:
        LDA APP_LEN_LO
        LDI B,1
        SUB
        STA APP_LEN_LO
        JC adl_no_borrow
        LDA APP_LEN_HI
        LDI B,1
        SUB
        STA APP_LEN_HI
adl_no_borrow:
        LDA APP_LEN_LO
        LDB APP_LEN_HI
        OR
        RET

; ---- Erro de argumento dos comandos antigos
erro_arg:
        LDI HL,msg_arg
        CALL SYS_PUTS
        JMP main

; =====================================================================================
; store_bytes: lê números hexa do resto da linha e grava cada um (byte baixo) em ADR,
;              avançando ADR e somando em SUM.  Se sobrar algo que não é número, avisa.
store_bytes:
sb_loop:
        CALL parse_num
        LDA NDIG
        LDI B,0
        CMP
        JZ sb_fim
        CALL set_hl_adr         ; HL = ADR
        LDA VAL_LO
        STA (HL)
        MOV B,A
        LDA SUM
        ADD
        STA SUM                 ; SUM += byte
        LDI A,1
        CALL adr_add            ; ADR += 1
        JMP sb_loop
sb_fim: CALL peek
        LDI B,0
        CMP
        JZ sb_ok
        LDI HL,msg_hex
        CALL SYS_PUTS
sb_ok:  RET

; =====================================================================================
; Rotinas de apoio
; =====================================================================================

; set_hl_adr: HL = ADR (via trecho auto-modificável na RAM).   Altera A, HL.
set_hl_adr:
        LDA ADR_LO
        STA TRAMP+1
        LDA ADR_HI
        STA TRAMP+2
        CALL TRAMP              ; executa "LDI HL,nnnn ; RET" já com os valores novos
        RET

; adr_add: ADR += A (soma de 8 bits com vai-um para o byte alto).   Altera A, B.
adr_add:
        MOV B,A
        LDA ADR_LO
        ADD
        STA ADR_LO
        JC aa_c                 ; STA não altera as flags: o vai-um do ADD continua valendo
        RET
aa_c:   LDA ADR_HI
        LDI B,1
        ADD
        STA ADR_HI
        RET

; read_line: lê uma linha com eco para LINEBUF (termina em 0).  Backspace apaga.
;            Enter = CR.  LF é ignorado (terminais que mandam CR+LF).   Altera A, B, HL.
read_line:
        LDI HL,LINEBUF
        LDI A,0
        STA LEN
rl_loop:
        CALL SYS_GETC
        LDI B,CR
        CMP
        JZ rl_fim
        LDI B,LF
        CMP
        JZ rl_loop              ; ignora LF
        LDI B,8
        CMP
        JZ rl_apaga
        LDI B,0x7F
        CMP
        JZ rl_apaga
        PUSH A                  ; guarda o caractere
        LDA LEN
        LDI B,LINEMAX
        CMP                     ; LEN - 63
        JC rl_cheio             ; LEN >= 63: linha cheia, descarta
        POP A
        STA (HL)
        INC HL
        CALL SYS_PUTC               ; eco
        LDA LEN
        LDI B,1
        ADD
        STA LEN
        JMP rl_loop
rl_cheio:
        POP A
        JMP rl_loop
rl_apaga:
        LDA LEN
        LDI B,0
        CMP
        JZ rl_loop              ; nada a apagar
        LDI B,1
        SUB
        STA LEN
        DEC HL
        LDI A,8                 ; recua o cursor, apaga com espaço e recua de novo
        CALL SYS_PUTC
        CALL SYS_PUTSPACE
        LDI A,8
        CALL SYS_PUTC
        JMP rl_loop
rl_fim: LDI A,0
        STA (HL)                ; terminador
        CALL SYS_PUTNL
        RET

; ---- Análise da linha -----------------------------------------------------------------
; peek: A = LINEBUF[IDX] (não avança).   Altera A, B, HL.
peek:   LDA IDX
        STA PTRAMP+1
        CALL PTRAMP             ; HL = LINEBUF + IDX
        LDA (HL)
        RET

advance:
        LDA IDX
        LDI B,1
        ADD
        STA IDX
        RET

skip_sp:
        CALL peek
        LDI B,SPACE
        CMP
        JNZ ss_fim
        CALL advance
        JMP skip_sp
ss_fim: RET

; toupper: minúscula -> maiúscula (só mexe em A >= 'a').
toupper:
        LDI B,'a'
        CMP
        JC tu_min
        RET
tu_min: LDI B,0x20
        SUB
        RET

; hexval: A = caractere -> A = valor 0..15, ou 0xFF se não for dígito hexadecimal.  Altera B.
hexval: LDI B,'a'
        CMP
        JC hv_min
        JMP hv_cont
hv_min: LDI B,0x20
        SUB                     ; minúscula -> maiúscula
hv_cont:
        LDI B,'0'
        CMP
        JC hv_ge0               ; c >= '0'
        JMP hv_ruim
hv_ge0: LDI B,'9'+1
        CMP
        JC hv_letra             ; c > '9'
        LDI B,'0'
        SUB
        RET                     ; '0'..'9'
hv_letra:
        LDI B,'A'
        CMP
        JC hv_geA               ; c >= 'A'
        JMP hv_ruim
hv_geA: LDI B,'F'+1
        CMP
        JC hv_ruim              ; c > 'F'
        LDI B,'A'-10
        SUB
        RET
hv_ruim:
        LDI A,0xFF
        RET

; shl4: VAL <<= 4 (16 bits).   Altera A, B, TMP.
shl4:   LDI A,4
        STA TMP
s4_loop:
        LDA VAL_LO
        SHL
        STA VAL_LO              ; o vai-um do SHL (bit 7 que saiu) fica na flag C
        JC s4_c
        LDA VAL_HI
        SHL
        STA VAL_HI
        JMP s4_next
s4_c:   LDA VAL_HI
        SHL
        LDI B,1
        OR                      ; entra o bit que saiu do byte baixo
        STA VAL_HI
s4_next:
        LDA TMP
        LDI B,1
        SUB
        STA TMP
        JNZ s4_loop
        RET

; parse_num: lê um número hexadecimal a partir de IDX (pulando espaços) para VAL.
;            NDIG = quantos dígitos havia (0 = não havia número).   Altera A, B, HL.
parse_num:
        LDI A,0
        STA VAL_LO
        STA VAL_HI
        STA NDIG
        CALL skip_sp
pn_loop:
        CALL peek
        CALL hexval
        LDI B,0xFF
        CMP
        JZ pn_fim
        PUSH A                  ; guarda o dígito
        CALL shl4
        POP A
        MOV B,A
        LDA VAL_LO
        OR
        STA VAL_LO
        LDA NDIG
        LDI B,1
        ADD
        STA NDIG
        CALL advance
        JMP pn_loop
pn_fim: RET

; =====================================================================================
; Textos (somente ASCII: servem em qualquer terminal)
banner:    DB CR, LF, "After Clock v2 - SO (monitor)", CR, LF, "Digite ? para ajuda.", CR, LF, 0
prompt:    DB "> ", 0
msg_load:  DB ": ", 0
msg_ok:    DB "OK", CR, LF, 0
msg_sem:   DB "OK (sem soma)", CR, LF, 0
msg_soma:  DB "ERRO: soma calculada = ", 0
msg_ruim:  DB "Comando desconhecido. ? para ajuda.", CR, LF, 0
msg_arg:   DB "Falta o endereco.", CR, LF, 0
msg_hex:   DB "Valor hexadecimal invalido.", CR, LF, 0
msg_ajuda: DB "D [end]          despeja 16 bytes", CR, LF
           DB "M end b1 b2 ..  grava bytes", CR, LF
           DB "G end           executa programa na RAM", CR, LF
           DB "L end           carrega pela serial; depois .CC", CR, LF
           DB "P               lista os aplicativos da ROM", CR, LF
           DB "R indice        copia e executa um aplicativo", CR, LF
           DB "?               esta ajuda", CR, LF, 0
msg_apps:  DB "Aplicativos na ROM:", CR, LF, 0
msg_app:   DB "Indice de aplicativo invalido.", CR, LF, 0

; Diretório residente no SO. Os bytes dos programas ficam na ROM em APP0_SRC/APP1_SRC;
; este diretório é copiado junto com o SO para a RAM e contém nome, origem e tamanho.
app_dir:
           DB "OLA_SO", 0, 0
           DW APP0_SRC, APP0_LEN
           DB "CALC", 0, 0, 0, 0
           DW APP1_SRC, APP1_LEN

os_fim:
