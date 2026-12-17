; Par ou impar - versao com numero fixo

SYS_PUTC       EQU 0x0010
SYS_GETC       EQU 0x0013
SYS_PUTS       EQU 0x0016
  
HEXBYTE        EQU 0x4F00      ; guarda o nibble alto durante a leitura

ORG 0X4000

start:
    LDI HL,txt_pede     ; numero de teste (impar)
    CALL SYS_PUTS       ; "Digite dois digitos em hexa: "
    CALL read_byte      ; "le o numero do teclado, armazena em A
    LDI B,0x01      ; mascara do bit 0
    AND             ; A <-A AND 0x01 (sobra 0 ou 1)
                    ; 0x00  se o número era par 
                    ; 0x01  se o número era ímpar
    LDI B,0x00
    CMP             ; compara com 0; liga Z se resultado for 0
    JZ eh_par       ; Z=1 significa bit 0 era 0 -> par

    LDI HL,txt_impar
    CALL SYS_PUTS
    RET

eh_par:
    LDI HL,txt_par
    CALL SYS_PUTS
    RET

  ; read_byte: le dois digitos hexa, ecoa e retorna A = byte
  read_byte:
          CALL SYS_GETC          ; primeiro caractere
          PUSH A
          CALL SYS_PUTC          ; eco
          POP A
          CALL hex_nibble        ; converte '0'..'F' em 0..15
          SHL
          SHL
          SHL
          SHL                    ; move para o nibble alto
          STA HEXBYTE
  
          CALL SYS_GETC          ; segundo caractere
          PUSH A
          CALL SYS_PUTC          ; eco
          POP A
          CALL hex_nibble
          MOV B,A
          LDA HEXBYTE
          OR                     ; junta nibble alto + baixo
          RET

  ; hex_nibble: A = '0'..'9','A'..'F'; retorna A = 0..15
  hex_nibble:
          LDI B,'a'
          CMP
          JC hn_lower            ; se A >= 'a', e minuscula
          JMP hn_cmp
  hn_lower:
          LDI B,0x20
          SUB                    ; minuscula -> maiuscula
  hn_cmp:
          LDI B,'9'+1
          CMP
          JC hn_letra            ; se A >= '9'+1, e letra A..F
          LDI B,'0'
          SUB                    ; digito 0..9
          RET
  hn_letra:
          LDI B,'A'-10
          SUB                    ; letra A..F -> 10..15
          RET


txt_pede:  DB "Digite dois digitos hexa: ", 0
txt_par:    DB " -> PAR", 13, 10, 0
txt_impar:  DB " -> IMPAR", 13, 10, 0