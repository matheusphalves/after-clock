; =====================================================================================
; After Quest — After Clock v2
;
; Exploração em mapa 24x16. W/A/S/D movem, espaço interage, R reinicia e Q retorna ao SO.
; O jogador encontra K, pega a chave com espaço, chega a D e abre a porta com espaço.
; DELAY_UNITS=1 para simulação; na placa, uma cópia com 186 deixa o ritmo jogável.
; =====================================================================================
SYS_PUTC       EQU 0x0010
SYS_GETC       EQU 0x0013
SYS_PUTS       EQU 0x0016
SYS_PUTNL      EQU 0x001C
UART_DATA      EQU 0xF000
UART_STAT      EQU 0xF001
RX_VALID       EQU 0x01
CR             EQU 13
LF             EQU 10
DELAY_UNITS    EQU 1

PX             EQU 0x4F00
PY             EQU 0x4F01
DX             EQU 0x4F02
DY             EQU 0x4F03
NX             EQU 0x4F04
NY             EQU 0x4F05
HASKEY         EQU 0x4F06
ACTION         EQU 0x4F07
QUITF          EQU 0x4F08
RESTARTF       EQU 0x4F09
WINF           EQU 0x4F0A
DIRTY          EQU 0x4F0B
OLDX           EQU 0x4F0C
OLDY           EQU 0x4F0D
OBJX           EQU 0x4F0E
OBJY           EQU 0x4F0F
CELLCH         EQU 0x4F10
COUNT          EQU 0x4F11
COUNT2         EQU 0x4F12
DLY            EQU 0x4F13
DLI            EQU 0x4F14
PHASE          EQU 0x4F15
STAGE          EQU 0x4F16
RND            EQU 0x4F17
COPY_SRC_LO    EQU 0x4F20
COPY_SRC_HI    EQU 0x4F21
COPY_DST_LO    EQU 0x4F22
COPY_DST_HI    EQU 0x4F23
COPY_LEN_LO    EQU 0x4F24
COPY_LEN_HI    EQU 0x4F25
COPY_TMP       EQU 0x4F26
SRC_TRAMP      EQU 0x4F28
DST_TRAMP      EQU 0x4F2C
MAP            EQU 0x4900

        ORG 0x4000

start:  LDI A,0xA5
        STA RND
        LDI A,0
        STA STAGE
        CALL init_game
        CALL render_full
main_loop:
        LDA PX
        STA OLDX
        LDA PY
        STA OLDY
        CALL delay
        LDA QUITF
        LDI B,0
        CMP
        JNZ quit_game
        LDA RESTARTF
        LDI B,0
        CMP
        JNZ restart_game
        CALL handle_action
        LDA WINF
        LDI B,0
        CMP
        JNZ win_game
        LDA DIRTY
        LDI B,0
        CMP
        JZ main_loop
        CALL redraw_player
        LDI A,0
        STA DIRTY
        JMP main_loop

restart_game:
        LDI A,0
        STA STAGE
        CALL init_game
        CALL render_full
        JMP main_loop
quit_game:
        LDI HL,msg_quit
        CALL SYS_PUTS
        RET

init_game:
        CALL select_phase
        CALL copy_level
        LDI A,1
        STA PX
        LDI A,14
        STA PY
        LDI A,0
        STA DX
        STA DY
        STA HASKEY
        STA ACTION
        STA QUITF
        STA RESTARTF
        STA WINF
        STA DIRTY
        RET

; Escolhe 0, 1 ou 2 a partir de um estado pseudoaleatório.
select_phase:
        LDA RND
        LDI B,7
        ADD
        STA RND
        LDI B,3
        AND
        LDI B,3
        CMP
        JNZ sp_store
        LDI A,2
sp_store:
        STA PHASE
        RET

; ---- Entrada ----------------------------------------------------------------------
poll_key:
        LDA UART_STAT
        LDI B,RX_VALID
        AND
        JZ pk_done
        LDA UART_DATA
        LDI B,'q'
        CMP
        JZ pk_quit
        LDI B,'Q'
        CMP
        JZ pk_quit
        LDI B,'r'
        CMP
        JZ pk_restart
        LDI B,'R'
        CMP
        JZ pk_restart
        LDI B,'w'
        CMP
        JZ pk_up
        LDI B,'W'
        CMP
        JZ pk_up
        LDI B,'s'
        CMP
        JZ pk_down
        LDI B,'S'
        CMP
        JZ pk_down
        LDI B,'a'
        CMP
        JZ pk_left
        LDI B,'A'
        CMP
        JZ pk_left
        LDI B,'d'
        CMP
        JZ pk_right
        LDI B,'D'
        CMP
        JZ pk_right
        LDI B,' '
        CMP
        JZ pk_action
        RET
pk_quit:
        LDI A,1
        STA QUITF
        RET
pk_restart:
        LDI A,1
        STA RESTARTF
        RET
pk_up:
        LDI A,0
        STA DX
        LDI A,0xFF
        STA DY
        CALL try_move
        RET
pk_down:
        LDI A,0
        STA DX
        LDI A,1
        STA DY
        CALL try_move
        RET
pk_left:
        LDI A,0xFF
        STA DX
        LDI A,0
        STA DY
        CALL try_move
        RET
pk_right:
        LDI A,1
        STA DX
        LDI A,0
        STA DY
        CALL try_move
        RET
pk_action:
        LDI A,1
        STA ACTION
pk_done:
        RET

try_move:
        LDA PX
        LDB DX
        ADD
        STA NX
        LDA PY
        LDB DY
        ADD
        STA NY
        LDA NX
        STA OBJX
        LDA NY
        STA OBJY
        CALL get_cell
        LDI B,'#'
        CMP
        JZ tm_blocked
        LDA NX
        STA PX
        LDA NY
        STA PY
        LDI A,1
        STA DIRTY
tm_blocked:
        RET

handle_action:
        LDA ACTION
        LDI B,0
        CMP
        JZ ha_done
        LDI A,0
        STA ACTION
        LDA PX
        STA OBJX
        LDA PY
        STA OBJY
        CALL get_cell
        LDI B,'K'
        CMP
        JZ take_key
        LDI B,'D'
        CMP
        JZ try_door
        RET
take_key:
        LDI A,1
        STA HASKEY
        LDI A,' '
        CALL put_cell
        LDI A,1
        STA DIRTY
        RET
try_door:
        LDA HASKEY
        LDI B,0
        CMP
        JZ ha_done
        LDA STAGE
        LDI B,1
        ADD
        STA STAGE
        LDI B,3
        CMP
        JZ final_win
        CALL init_game
        CALL render_full
        RET
final_win:
        LDI A,1
        STA WINF
ha_done:
        RET

; ---- Atraso -----------------------------------------------------------------------
delay:
        LDI A,DELAY_UNITS
        STA DLY
d_ext:
        LDI A,0
        STA DLI
d_int:
        CALL poll_key
        LDA DLI
        LDI B,1
        SUB
        STA DLI
        JNZ d_int
        LDA DLY
        LDI B,1
        SUB
        STA DLY
        JNZ d_ext
        RET

; ---- Cópia da fase da ROM para a RAM ---------------------------------------------
copy_level:
        LDI A,0x83
        STA SRC_TRAMP
        STA DST_TRAMP
        LDI A,0x09
        STA SRC_TRAMP+3
        STA DST_TRAMP+3
        LDA PHASE
        LDI B,0
        CMP
        JZ cl_src0
        LDI B,1
        CMP
        JZ cl_src1
        LDI A,<level2
        STA COPY_SRC_LO
        LDI A,>level2
        STA COPY_SRC_HI
        JMP cl_src_done
cl_src0:
        LDI A,<level0
        STA COPY_SRC_LO
        LDI A,>level0
        STA COPY_SRC_HI
        JMP cl_src_done
cl_src1:
        LDI A,<level1
        STA COPY_SRC_LO
        LDI A,>level1
        STA COPY_SRC_HI
cl_src_done:
        LDI A,<MAP
        STA COPY_DST_LO
        LDI A,>MAP
        STA COPY_DST_HI
        LDI A,0x80
        STA COPY_LEN_LO
        LDI A,1
        STA COPY_LEN_HI
cl_loop:
        LDA COPY_SRC_LO
        STA SRC_TRAMP+1
        LDA COPY_SRC_HI
        STA SRC_TRAMP+2
        CALL SRC_TRAMP
        LDA (HL)
        STA COPY_TMP
        LDA COPY_DST_LO
        STA DST_TRAMP+1
        LDA COPY_DST_HI
        STA DST_TRAMP+2
        CALL DST_TRAMP
        LDA COPY_TMP
        STA (HL)
        CALL inc_copy_src
        CALL inc_copy_dst
        CALL dec_copy_len
        JNZ cl_loop
        RET
inc_copy_src:
        LDA COPY_SRC_LO
        LDI B,1
        ADD
        STA COPY_SRC_LO
        JC ics_hi
        RET
ics_hi: LDA COPY_SRC_HI
        LDI B,1
        ADD
        STA COPY_SRC_HI
        RET
inc_copy_dst:
        LDA COPY_DST_LO
        LDI B,1
        ADD
        STA COPY_DST_LO
        JC icd_hi
        RET
icd_hi: LDA COPY_DST_HI
        LDI B,1
        ADD
        STA COPY_DST_HI
        RET
dec_copy_len:
        LDA COPY_LEN_LO
        LDI B,1
        SUB
        STA COPY_LEN_LO
        JC dcl_no_borrow
        LDA COPY_LEN_HI
        LDI B,1
        SUB
        STA COPY_LEN_HI
dcl_no_borrow:
        LDA COPY_LEN_LO
        LDB COPY_LEN_HI
        OR
        RET

; ---- Mapa, renderização e atualização incremental --------------------------------
render_full:
        LDI HL,txt_clear
        CALL SYS_PUTS
        LDI HL,MAP
        LDI A,16
        STA COUNT
rf_row:
        LDI A,24
        STA COUNT2
rf_col:
        LDA (HL)
        CALL SYS_PUTC
        INC HL
        LDA COUNT2
        LDI B,1
        SUB
        STA COUNT2
        JNZ rf_col
        CALL SYS_PUTNL
        LDA COUNT
        LDI B,1
        SUB
        STA COUNT
        JNZ rf_row
        LDA PX
        STA OBJX
        LDA PY
        STA OBJY
        LDI A,'@'
        CALL draw_at
        CALL draw_hud
        RET

redraw_player:
        LDA OLDX
        STA OBJX
        LDA OLDY
        STA OBJY
        CALL get_cell
        CALL draw_at
        LDA PX
        STA OBJX
        LDA PY
        STA OBJY
        LDI A,'@'
        CALL draw_at
        CALL draw_hud
        RET

get_cell:
        CALL set_hl_cell
        LDA (HL)
        RET
put_cell:
        STA CELLCH
        CALL set_hl_cell
        LDA CELLCH
        STA (HL)
        RET
set_hl_cell:
        LDI HL,MAP
        LDA OBJY
        STA COUNT
sh_row:
        LDA COUNT
        LDI B,0
        CMP
        JZ sh_col
        LDI A,24
        STA COUNT2
sh_24:
        INC HL
        LDA COUNT2
        LDI B,1
        SUB
        STA COUNT2
        JNZ sh_24
        LDA COUNT
        LDI B,1
        SUB
        STA COUNT
        JMP sh_row
sh_col:
        LDA OBJX
        STA COUNT
sh_x:
        LDA COUNT
        LDI B,0
        CMP
        JZ sh_done
        INC HL
        LDA COUNT
        LDI B,1
        SUB
        STA COUNT
        JMP sh_x
sh_done:
        RET

draw_at:
        STA CELLCH
        LDI A,27
        CALL SYS_PUTC
        LDI A,'['
        CALL SYS_PUTC
        LDA OBJY
        LDI B,1
        ADD
        CALL print_2dec
        LDI A,';'
        CALL SYS_PUTC
        LDA OBJX
        LDI B,1
        ADD
        CALL print_2dec
        LDI A,'H'
        CALL SYS_PUTC
        LDA CELLCH
        CALL SYS_PUTC
        RET

draw_hud:
        LDI A,27
        CALL SYS_PUTC
        LDI A,'['
        CALL SYS_PUTC
        LDI A,18
        CALL print_2dec
        LDI A,';'
        CALL SYS_PUTC
        LDI A,1
        CALL print_2dec
        LDI A,'H'
        CALL SYS_PUTC
        LDI HL,msg_phase
        CALL SYS_PUTS
        LDA STAGE
        LDI B,1
        ADD
        CALL print_2dec
        LDI A,' '
        CALL SYS_PUTC
        LDI HL,msg_status
        CALL SYS_PUTS
        LDA HASKEY
        LDI B,0
        CMP
        JZ no_key_text
        LDI HL,msg_key
        CALL SYS_PUTS
        RET
no_key_text:
        LDI HL,msg_nokey
        CALL SYS_PUTS
        RET

print_2dec:
        STA COUNT2
        LDI A,0
        STA COUNT
p2_loop:
        LDA COUNT2
        LDI B,10
        CMP
        JC p2_subtract
        JMP p2_out
p2_subtract:
        LDI B,10
        SUB
        STA COUNT2
        LDA COUNT
        LDI B,1
        ADD
        STA COUNT
        JMP p2_loop
p2_out:
        LDA COUNT
        LDI B,'0'
        ADD
        CALL SYS_PUTC
        LDA COUNT2
        LDI B,'0'
        ADD
        CALL SYS_PUTC
        RET

; ---- Vitória ----------------------------------------------------------------------
win_game:
        LDI HL,msg_win
        CALL SYS_PUTS
win_wait:
        CALL SYS_GETC
        LDI B,'r'
        CMP
        JZ restart_game
        LDI B,'R'
        CMP
        JZ restart_game
        LDI B,'q'
        CMP
        JZ quit_game
        LDI B,'Q'
        CMP
        JZ quit_game
        JMP win_wait

; ---- Textos e fase -----------------------------------------------------------------
txt_clear: DB 27, "[2J", 27, "[H", 0
msg_phase:  DB "Fase: ", 0
msg_status: DB "Chave: ", 0
msg_key:    DB "SIM   R=reiniciar Q=SO", 0
msg_nokey:  DB "NAO   R=reiniciar Q=SO", 0
msg_win:    DB CR, LF, "VOCE ABRIU A PORTA! R=reiniciar Q=SO", CR, LF, 0
msg_quit:   DB CR, LF, "After Quest encerrado.", CR, LF, 0

; Cada linha tem exatamente 24 caracteres; cada fase ocupa 384 bytes.
level0:
        DB "########################"
        DB "#                      #"
        DB "#   #######           K#"
        DB "#                      #"
        DB "#     #######          #"
        DB "#                      #"
        DB "#          #######     #"
        DB "#                      #"
        DB "#   ###########        #"
        DB "#                      #"
        DB "#              ####    #"
        DB "#                      #"
        DB "#         #######      #"
        DB "#                 D    #"
        DB "#                      #"
        DB "########################"

level1:
        DB "########################"
        DB "#  K                   #"
        DB "#     #######          #"
        DB "#                      #"
        DB "#          #######     #"
        DB "#                      #"
        DB "#   #######            #"
        DB "#                      #"
        DB "#              ####### #"
        DB "#                      #"
        DB "#      #######         #"
        DB "#                      #"
        DB "#                 D    #"
        DB "#                      #"
        DB "#                      #"
        DB "########################"

level2:
        DB "########################"
        DB "#                  K   #"
        DB "#          #######     #"
        DB "#                      #"
        DB "#   #######            #"
        DB "#                      #"
        DB "#              ####    #"
        DB "#                      #"
        DB "#     ###########      #"
        DB "#                      #"
        DB "#          #######     #"
        DB "#                      #"
        DB "#   #######            #"
        DB "#   D                  #"
        DB "#                      #"
        DB "########################"
