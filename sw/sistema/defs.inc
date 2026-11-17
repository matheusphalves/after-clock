; =====================================================================================
; After Clock — definições COMPARTILHADAS pela BIOS, pelo bootloader e pelo SO.
; O montador não tem "include": sw/tools/build_sistema.py cola este arquivo no início de cada parte.
; =====================================================================================

; ---- Registradores de E/S (ver notes/isa-v2.md)
UART_DATA  EQU 0xF000       ; escrever envia um byte; ler recebe um byte
UART_STAT  EQU 0xF001       ; bit0 RX_VALID (chegou byte)   bit1 TX_READY (pode enviar)
GPIO_IN    EQU 0xF002       ; teclas
GPIO_OUT   EQU 0xF003       ; LEDs e buzzer
RX_VALID   EQU 0x01
TX_READY   EQU 0x02

; ---- Caracteres
SPACE      EQU 0x20
CR         EQU 13
LF         EQU 10

; ---- Mapa de memória do sistema (ver notes/sistema-operacional.md)
;   ROM  0x0000-0x0FFF
;        0x0000  vetor de reset (JMP boot)
;        0x0010  tabela de chamadas da BIOS: endereços FIXOS que os programas chamam
;        0x0100  rotinas da BIOS
;        0x0200  bootloader
;        0x0400  reservado para a organização da biblioteca
;        0x0500-0x06FF  bytes dos aplicativos residentes (gerados pelo build_sistema.py)
;        0x0A00  imagem do SO (copiada para a RAM pelo bootloader)
;   RAM  0x4000-0x5FFF
;        0x4000-0x4FFF  programa em execução (enviado com L ou copiado da ROM)
;        0x5000-0x50FF  dados do SO (linha digitada, variáveis, trechos auto-modificáveis)
;        0x5100-0x59FF  o SO (monitor), copiado da ROM
;        0x5A00-0x5BFF  área de trabalho do bootloader
;        0x5C00-0x5FFF  pilha (cresce para baixo a partir de 0x6000)
BIOS_TAB   EQU 0x0010
BIOS_CODE  EQU 0x0100
BOOT_CODE  EQU 0x0200
APP_DIR_ROM EQU 0x0400       ; reserva/documentação: a tabela executável fica na imagem do SO
APP_DATA   EQU 0x0500       ; início dos bytes dos aplicativos na ROM
OS_IMG     EQU 0x0700       ; imagem do SO na ROM
OS_RAM     EQU 0x5100       ; endereço onde o SO roda (RAM)
USER_BASE  EQU 0x4000       ; destino dos aplicativos
STACK_TOP  EQU 0x6000
APP_REC_SIZE EQU 12          ; nome de 8 bytes + origem ROM de 2 + tamanho de 2

; ---- Chamadas de sistema da BIOS (endereços fixos na ROM). Um programa faz  CALL SYS_xxx
SYS_PUTC       EQU 0x0010   ; A = caractere
SYS_GETC       EQU 0x0013   ; devolve A = caractere (espera chegar)
SYS_PUTS       EQU 0x0016   ; HL = texto terminado em 0
SYS_PRINT_HEX  EQU 0x0019   ; A = byte, imprime 2 dígitos hexa
SYS_PUTNL      EQU 0x001C   ; CR + LF
SYS_PUTSPACE   EQU 0x001F   ; imprime um espaço
