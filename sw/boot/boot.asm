; =====================================================================================
; Bootloader do After Clock — LIÇÃO 1: o menor bootloader (banner pela serial)
;
; Rodar na simulação:   sw/tools/run_asm.sh sw/boot/boot.asm -l /tmp/boot.lst
; =====================================================================================

; ---- Endereços de E/S (ver notes/isa-v2.md). Um EQU só dá um NOME a um número.
UART_DATA  EQU 0xF000       ; escrever aqui envia um byte; ler recebe um byte
UART_STAT  EQU 0xF001       ; bit0 = RX_VALID (chegou byte)   bit1 = TX_READY (pode enviar)
GPIO_OUT   EQU 0xF003       ; os LEDs

STACK_TOP  EQU 0x6000       ; a pilha cresce para baixo a partir daqui (RAM: 0x4000-0x5FFF)
TX_READY   EQU 0x02         ; máscara do bit 1 de UART_STAT

        ORG 0x0000          ; o PC começa em 0x0000 depois do reset: a primeira instrução fica aqui

; ---- Ponto de entrada (vetor de reset)
reset:  LDI SP,STACK_TOP    ; 1) pilha: sem ela CALL/PUSH não têm onde guardar o endereço de volta
        LDI A,1
        STA GPIO_OUT        ; 2) marcador nos LEDs: "cheguei ao bootloader"
        LDI HL,banner       ; 3) HL aponta para o primeiro caractere do texto
        CALL puts           ; 4) imprime o texto
        LDI A,2
        STA GPIO_OUT        ; 5) marcador: "terminei o banner"
        HLT                 ; (nas próximas lições, aqui entrará o monitor)

; ---- puts: envia pela UART a string apontada por HL, terminada em 0.
;      Entrada: HL = endereço da string.   Altera: A, B, HL.
puts:   LDA (HL)            ; A = caractere atual
        LDI B,0
        CMP                 ; compara A com 0 (só muda as flags; A fica igual)
        JZ puts_fim         ; se era o 0 final, acabou
        CALL putc           ; senão envia o caractere
        INC HL              ; avança para o próximo
        JMP puts
puts_fim:
        RET

; ---- putc: envia o byte que está em A pela UART, esperando a UART ficar livre.
;      Entrada: A = caractere.   Altera: B.   (A é preservado pela pilha durante a espera)
putc:   PUSH A              ; guarda o caractere: a espera abaixo vai usar A para ler o status
putc_espera:
        LDA UART_STAT       ; A = registrador de status
        LDI B,TX_READY
        AND                 ; A = A and B -> só sobra o bit TX_READY
        JZ putc_espera      ; zero = UART ocupada: tenta de novo (isso se chama "polling")
        POP A               ; recupera o caractere
        STA UART_DATA       ; escrever aqui dispara o envio
        RET

; ---- Dados (ficam na ROM, depois do código)
banner: DB 13, 10, "After Clock v2 - bootloader", 13, 10, "Pronto.", 13, 10, 0
