; =====================================================================================
; After Clock — BOOTLOADER (na ROM, no vetor de reset)
;
; Ao ligar (ou apertar RESET) a CPU zera o PC e executa a instrução em 0x0000, que é  JMP boot  (ver bios.asm).
; O bootloader tem uma missão: deixar a máquina pronta e CARREGAR O SISTEMA OPERACIONAL.
;
;   1. prepara a pilha e avisa que acordou (LEDs: marcador 1; banner pela serial);
;   2. TESTA a RAM onde o SO vai morar (se falhar, para e mostra o erro);
;   3. COPIA a imagem do SO que está guardada na ROM (OS_IMG) para a RAM (OS_RAM), somando os bytes;
;   4. CONFERE a soma de verificação com a que o montador calculou (se não bater, para: imagem corrompida);
;   5. transfere o controle ao SO (JMP OS_RAM).
;
; Marcadores nos LEDs da placa (GPIO_OUT[3:0]):  1 = acordou   2 = RAM ok   3 = SO carregado   4 = SO rodando
; Erros (a CPU para em HLT):                    E = RAM com defeito       C = soma do SO não confere
;
; Por que existe "teste de RAM" e "soma": um bootloader de verdade não confia no que vai executar. Um bit errado
; na RAM ou na ROM faria o SO se comportar de forma imprevisível; é melhor parar e dizer o motivo.
;
; Como a CPU não lê o HL, os ponteiros da cópia ficam em variáveis na RAM (área de trabalho BOOT_WORK) e o HL é
; apontado, a cada byte, por um trecho de código "LDI HL,nnnn ; RET" montado na RAM e reescrito (auto-modificável).
; =====================================================================================

; ---- Área de trabalho do bootloader (RAM 0x5A00-0x5BFF: fora do SO e fora da pilha)
B_SUM      EQU 0x5A00       ; soma (8 bits) dos bytes copiados
B_CNTLO    EQU 0x5A01       ; quantos bytes faltam (16 bits)
B_CNTHI    EQU 0x5A02
B_SRCLO    EQU 0x5A03       ; ponteiro de origem na ROM (16 bits)
B_SRCHI    EQU 0x5A04
B_DSTLO    EQU 0x5A05       ; ponteiro de destino na RAM (16 bits)
B_DSTHI    EQU 0x5A06
B_TMP      EQU 0x5A07       ; guarda o byte lido enquanto o HL muda de lugar
B_TRAMP    EQU 0x5A10       ; 83 lo hi 09 = "LDI HL,nnnn ; RET"

        ORG BOOT_CODE

boot:   LDI SP,STACK_TOP        ; a pilha vive no topo da RAM; sem ela CALL e RET não funcionam
        LDI A,1
        STA GPIO_OUT            ; marcador 1: o bootloader acordou
        LDI HL,msg_boot
        CALL SYS_PUTS

        ; ---- 2. teste da RAM onde o SO vai ficar
        LDI HL,msg_ram
        CALL SYS_PUTS
        CALL teste_ram          ; só retorna se a RAM estiver boa
        LDI HL,msg_ok
        CALL SYS_PUTS
        LDI A,2
        STA GPIO_OUT            ; marcador 2: RAM ok

        ; ---- 3. copia o SO da ROM para a RAM
        LDI HL,msg_load
        CALL SYS_PUTS
        CALL copia_so

        ; ---- 4. confere a soma de verificação
        LDA B_SUM
        LDI B,OS_SUM            ; soma que o montador calculou para a imagem
        CMP
        JNZ falha_soma
        LDI HL,msg_ok
        CALL SYS_PUTS
        LDI A,3
        STA GPIO_OUT            ; marcador 3: SO carregado e conferido

        ; ---- 5. entrega o controle ao SO
        LDI HL,msg_go
        CALL SYS_PUTS
        JMP OS_RAM              ; o SO está na RAM: a partir daqui ele manda

; ---- teste_ram: grava 0x55 e 0xAA em cada byte da região do SO e lê de volta. Altera A, B, HL.
teste_ram:
        LDI HL,OS_RAM
        LDI A,<OS_LEN
        STA B_CNTLO
        LDI A,>OS_LEN
        STA B_CNTHI
tr_loop:
        LDI A,0x55              ; padrão 01010101
        STA (HL)
        LDA (HL)
        LDI B,0x55
        CMP
        JNZ falha_ram
        LDI A,0xAA              ; padrão 10101010 (os bits invertidos)
        STA (HL)
        LDA (HL)
        LDI B,0xAA
        CMP
        JNZ falha_ram
        INC HL
        CALL dec_cnt
        JNZ tr_loop             ; Z = 1 quando o contador chegou a zero
        RET

; ---- copia_so: copia OS_LEN bytes de OS_IMG (ROM) para OS_RAM (RAM) e deixa a soma em B_SUM. Altera A, B, HL.
copia_so:
        LDI A,0x83              ; monta o trecho  LDI HL,nnnn ; RET  na RAM
        STA B_TRAMP
        LDI A,0x09
        STA B_TRAMP+3
        LDI A,<OS_IMG
        STA B_SRCLO
        LDI A,>OS_IMG
        STA B_SRCHI
        LDI A,<OS_RAM
        STA B_DSTLO
        LDI A,>OS_RAM
        STA B_DSTHI
        LDI A,<OS_LEN
        STA B_CNTLO
        LDI A,>OS_LEN
        STA B_CNTHI
        LDI A,0
        STA B_SUM
cp_loop:
        LDA B_SRCLO             ; HL = origem
        STA B_TRAMP+1
        LDA B_SRCHI
        STA B_TRAMP+2
        CALL B_TRAMP
        LDA (HL)                ; A = byte da ROM
        STA B_TMP
        LDB B_SUM
        ADD                     ; A = byte + soma
        STA B_SUM
        LDA B_DSTLO             ; HL = destino
        STA B_TRAMP+1
        LDA B_DSTHI
        STA B_TRAMP+2
        CALL B_TRAMP
        LDA B_TMP
        STA (HL)                ; grava o byte na RAM
        CALL inc_src
        CALL inc_dst
        CALL dec_cnt
        JNZ cp_loop
        RET

; ---- contadores e ponteiros de 16 bits em variáveis (a CPU só soma 8 bits por vez)
dec_cnt:                        ; contador--, devolve Z = 1 se chegou a zero
        LDA B_CNTLO
        LDI B,1
        SUB
        STA B_CNTLO
        JC dc_nb                ; C = 1: não houve empréstimo, o byte alto não muda
        LDA B_CNTHI
        LDI B,1
        SUB
        STA B_CNTHI
dc_nb:  LDA B_CNTLO
        LDB B_CNTHI
        OR                      ; Z = 1 se os dois bytes são zero
        RET

inc_src:
        LDA B_SRCLO
        LDI B,1
        ADD
        STA B_SRCLO
        JC is_c                 ; vai-um: sobe para o byte alto
        RET
is_c:   LDA B_SRCHI
        LDI B,1
        ADD
        STA B_SRCHI
        RET

inc_dst:
        LDA B_DSTLO
        LDI B,1
        ADD
        STA B_DSTLO
        JC id_c
        RET
id_c:   LDA B_DSTHI
        LDI B,1
        ADD
        STA B_DSTHI
        RET

; ---- falhas: mostra o motivo e para a CPU (o RESET tenta de novo)
falha_ram:
        LDI HL,msg_eram
        CALL SYS_PUTS
        LDI A,0x0E
        STA GPIO_OUT            ; LEDs = 1110
        HLT

falha_soma:
        LDI HL,msg_esoma
        CALL SYS_PUTS
        LDA B_SUM
        CALL SYS_PRINT_HEX      ; mostra a soma calculada
        CALL SYS_PUTNL
        LDI A,0x0C
        STA GPIO_OUT            ; LEDs = 1100
        HLT

; ---- textos
msg_boot:  DB CR, LF, "After Clock v2 - bootloader", CR, LF, 0
msg_ram:   DB "Testando a RAM... ", 0
msg_load:  DB "Carregando o SO (ROM -> RAM)... ", 0
msg_ok:    DB "ok", CR, LF, 0
msg_go:    DB "Iniciando o SO.", CR, LF, 0
msg_eram:  DB "ERRO: RAM com defeito.", CR, LF, 0
msg_esoma: DB "ERRO: a soma do SO nao confere: ", 0
boot_fim:
