; =====================================================================================
; After Clock — PRÉVIA do sistema (bootloader + monitor)            [CPU v2, só simulação]
;
; Rodar na simulação:
;   sw/tools/run_asm.sh sw/boot/monitor.asm -i sw/boot/sessao_teste.txt
; Teste automático:
;   sw/boot/test_monitor.sh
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

; ---- Endereços de E/S
UART_DATA  EQU 0xF000
UART_STAT  EQU 0xF001       ; bit0 RX_VALID   bit1 TX_READY
GPIO_OUT   EQU 0xF003
RX_VALID   EQU 0x01
TX_READY   EQU 0x02

; ---- Mapa da RAM (0x4000-0x5FFF)
;      0x4000-0x4FFF  programas do usuário (carregados com L, executados com G)
;      0x5000-0x503F  LINEBUF: a linha digitada
;      0x5040-0x50FF  variáveis e trechos de código do monitor
;      0x5100-0x5FFF  pilha (cresce para baixo a partir de 0x6000)
STACK_TOP  EQU 0x6000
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

SPACE      EQU 0x20
CR         EQU 13
LF         EQU 10

; =====================================================================================
        ORG 0x0000
reset:  JMP start           ; o vetor de reset ocupa só 3 bytes; a tabela de chamadas fica em 0x0010

; ---- Tabela de chamadas do sistema (endereços FIXOS: os programas fazem CALL a eles)
        ORG 0x0010
sys_putc:      JMP putc         ; 0x0010  A = caractere
sys_getc:      JMP getc         ; 0x0013  devolve A = caractere (espera)
sys_puts:      JMP puts         ; 0x0016  HL = texto terminado em 0
sys_print_hex: JMP print_hex    ; 0x0019  A = byte, imprime 2 dígitos hexa
sys_putnl:     JMP putnl        ; 0x001C  CR + LF

; =====================================================================================
        ORG 0x0020
start:  LDI SP,STACK_TOP
        LDI A,1
        STA GPIO_OUT            ; marcador: cheguei ao monitor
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
        LDI HL,banner
        CALL puts
        LDI A,2
        STA GPIO_OUT            ; marcador: banner impresso, monitor pronto

; ---- Laço principal: prompt, lê a linha, executa o comando
main:   LDI HL,prompt
        CALL puts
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
        LDI HL,msg_ruim
        CALL puts
        JMP main

; ---- ?
cmd_help:
        LDI HL,msg_ajuda
        CALL puts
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
        CALL print_hex
        LDA ADR_LO
        CALL print_hex
        LDI A,':'
        CALL putc
        CALL putspace
        CALL set_hl_adr         ; HL = ADR
        LDI A,16
        STA CNT
cd_byte:
        LDA (HL)
        CALL print_hex
        CALL putspace
        INC HL
        LDA CNT
        LDI B,1
        SUB
        STA CNT
        JNZ cd_byte
        CALL putnl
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
        CALL putnl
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
        CALL puts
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
        CALL puts
        LDA SUM
        CALL print_hex
        CALL putnl
        JMP main
cl_ok:  LDI HL,msg_ok
        CALL puts
        JMP main
cl_sem: LDI HL,msg_sem
        CALL puts
        JMP main

erro_arg:
        LDI HL,msg_arg
        CALL puts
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
        CALL puts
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

; ---- Entrada e saída pela UART --------------------------------------------------------
; putc: envia A pela UART, esperando a UART ficar livre.   Altera B.
putc:   PUSH A
putc_espera:
        LDA UART_STAT
        LDI B,TX_READY
        AND
        JZ putc_espera
        POP A
        STA UART_DATA
        RET

; getc: espera chegar um caractere e devolve em A.   Altera B.
getc:   LDA UART_STAT
        LDI B,RX_VALID
        AND
        JZ getc
        LDA UART_DATA
        RET

putnl:  LDI A,CR
        CALL putc
        LDI A,LF
        CALL putc
        RET

putspace:
        LDI A,SPACE
        CALL putc
        RET

; puts: envia o texto apontado por HL (termina em 0).   Altera A, B, HL.
puts:   LDA (HL)
        LDI B,0
        CMP
        JZ puts_fim
        CALL putc
        INC HL
        JMP puts
puts_fim:
        RET

; hexchar: A = valor 0..15  ->  A = caractere '0'..'9','A'..'F'.   Altera B.
hexchar:
        LDI B,10
        CMP
        JC hc_letra             ; A >= 10
        LDI B,'0'
        ADD
        RET
hc_letra:
        LDI B,'A'-10
        ADD
        RET

; print_hex: imprime A como dois dígitos hexadecimais.   Altera A, B.
print_hex:
        PUSH A
        SHR
        SHR
        SHR
        SHR                     ; nibble alto
        CALL hexchar
        CALL putc
        POP A
        LDI B,0x0F
        AND                     ; nibble baixo
        CALL hexchar
        CALL putc
        RET

; read_line: lê uma linha com eco para LINEBUF (termina em 0).  Backspace apaga.
;            Enter = CR.  LF é ignorado (terminais que mandam CR+LF).   Altera A, B, HL.
read_line:
        LDI HL,LINEBUF
        LDI A,0
        STA LEN
rl_loop:
        CALL getc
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
        CALL putc               ; eco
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
        CALL putc
        CALL putspace
        LDI A,8
        CALL putc
        JMP rl_loop
rl_fim: LDI A,0
        STA (HL)                ; terminador
        CALL putnl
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
banner:    DB CR, LF, "After Clock v2 - monitor (previa)", CR, LF, "Digite ? para ajuda.", CR, LF, 0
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
           DB "G end           executa (termina com RET)", CR, LF
           DB "L end           carrega; linhas de bytes, depois .CC", CR, LF
           DB "?               esta ajuda", CR, LF, 0
