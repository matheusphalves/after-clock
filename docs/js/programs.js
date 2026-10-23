/* Programas de exemplo para o simulador (assembly da ISA do After Clock). */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.AfterClockPrograms = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  const selftest = `; Autoteste gravado na ROM real (hw/memory/rom_128x8.vhd).
; Cada etapa que passa grava um marcador em GPIO_OUT (0xE3).
; Espera GPIO_IN = 0x25 (ajuste as chaves para 00100101).

; --- T1: LDI, ADD, STA, LDA, CMP; JZ tomado, JN nao tomado
        LDI A,0x05
        LDI B,0x03
        ADD
        STA 0xC0
        LDI A,0x00
        LDA 0xC0
        LDI B,0x08
        CMP
        JZ t1a
        JMP fail
t1a:    JN fail
        LDI A,0x01
        STA 0xE3
; --- T2: SUB com borrow e negativo; JC nao tomado; JNZ/JN tomados
        LDI A,0x03
        LDI B,0x05
        SUB
        JC fail
        JNZ t2a
        JMP fail
t2a:    JN t2b
        JMP fail
t2b:    LDI B,0xFE
        CMP
        JNZ fail
        LDI A,0x02
        STA 0xE3
; --- T3: ADD com carry e resultado nao zero (C=1, Z=0)
        LDI A,0xFF
        LDI B,0x02
        ADD
        JC t3a
        JMP fail
t3a:    JZ fail
        LDI A,0x03
        STA 0xE3
; --- T4: AND, OR, XOR, NOTA encadeados
        LDI A,0xF0
        LDI B,0x3C
        AND
        OR
        XOR
        NOTA
        LDI B,0xFF
        CMP
        JNZ fail
        LDI A,0x04
        STA 0xE3
; --- T5: STA e LDB
        LDI A,0x77
        STA 0xC3
        LDI A,0x00
        LDB 0xC3
        LDI A,0x77
        CMP
        JNZ fail
; --- T6: leitura de E/S (GPIO_IN) e CMP preserva A
        LDA 0xE2
        LDI B,0x25
        CMP
        JNZ fail
; --- T7: UART envia A+B = 0x4A ('J') e JMP tomado
        ADD
        STA 0xE0
        JMP pass
fail:   HLT
pass:   LDI A,0xA5
        STA 0xE3
        HLT
`;

  // Atraso curto (~3,6 mil ciclos): A começa em 0, então SUB 1 repete 256 vezes.
  // Na placa de 50 MHz isso dura só ~70 microssegundos; para um atraso visível a olho nu
  // é preciso encaixar mais laços (veja a aba Hardware). No simulador, aumente a velocidade.

  const list = [
    // ------------------------------------------------------------ básicos
    {
      id: 'soma', group: 'Básicos', title: 'Soma simples',
      desc: 'Soma 5 + 3 e guarda o resultado na RAM (0xC0). Bom para ver o ciclo busca-decodifica-executa.',
      gpioIn: 0x00,
      code: `; A = 5, B = 3, A = A + B, guarda em RAM[0xC0]
        LDI A,5
        LDI B,3
        ADD
        STA 0xC0
        HLT
`
    },
    {
      id: 'contagem', group: 'Básicos', title: 'Contagem regressiva nos LEDs',
      desc: 'Mostra 5, 4, 3, 2, 1, 0 nos LEDs. Usa SUB e um laço com JNZ.',
      gpioIn: 0x00,
      code: `; LEDs mostram A; SUB tira 1 de A; repete enquanto A != 0
        LDI A,5
        LDI B,1
loop:   STA 0xE3        ; LEDs = A
        SUB             ; A = A - B (atualiza Z)
        JNZ loop        ; continua se A != 0
        STA 0xE3        ; mostra 0
        HLT
`
    },

    // ------------------------------------------------------------ LEDs e chaves
    {
      id: 'eco-chave', group: 'LEDs e chaves', title: 'Chaves → LEDs',
      desc: 'Copia continuamente GPIO_IN (chaves) para GPIO_OUT (LEDs). Mexa nas chaves enquanto roda.',
      gpioIn: 0x00,
      code: `; laço infinito: LEDs = chaves
loop:   LDA 0xE2        ; A = chaves
        STA 0xE3        ; LEDs = A
        JMP loop
`
    },
    {
      id: 'pisca', group: 'LEDs e chaves', title: 'Pisca-pisca',
      desc: 'Inverte todos os LEDs a cada intervalo, usando XOR com 0xFF. Aumente a velocidade para ver piscar.',
      gpioIn: 0x00,
      code: `; o estado atual dos LEDs fica na RAM[0xC0]
        LDI A,0
        STA 0xC0
loop:   LDA 0xC0
        LDI B,0xFF
        XOR             ; inverte os 8 bits
        STA 0xC0        ; guarda
        STA 0xE3        ; mostra nos LEDs
        LDI A,0         ; atraso: A=0 => 256 voltas
        LDI B,1
d:      SUB
        JNZ d
        JMP loop
`
    },
    {
      id: 'corredor', group: 'LEDs e chaves', title: 'Corredor de LED',
      desc: 'Um LED "corre" do bit 0 ao bit 7 e recomeça. O deslocamento é feito somando o valor a ele mesmo (A + A).',
      gpioIn: 0x00,
      code: `; não existe instrução de deslocar, mas A + A desloca um bit para a esquerda
        LDI A,1
        STA 0xC0        ; padrão atual
loop:   LDA 0xC0
        STA 0xE3        ; mostra
        LDI A,0
        LDI B,1
d:      SUB             ; atraso
        JNZ d
        LDA 0xC0
        STA 0xC1
        LDB 0xC1        ; B = A (copia via RAM)
        ADD             ; A = A + A
        JNZ keep        ; se ainda não zerou, segue
        LDI A,1         ; passou do bit 7: recomeça
keep:   STA 0xC0
        JMP loop
`
    },
    {
      id: 'binario', group: 'LEDs e chaves', title: 'Contador binário',
      desc: 'Conta 0, 1, 2, 3… e mostra o número em binário nos LEDs. Quando passa de 255 volta a 0.',
      gpioIn: 0x00,
      code: `; contador de 8 bits na RAM[0xC0]
loop:   LDA 0xC0
        STA 0xE3        ; mostra
        LDI B,1
        ADD             ; +1 (255 + 1 volta a 0)
        STA 0xC0
        LDI A,0         ; atraso
        LDI B,1
d:      SUB
        JNZ d
        JMP loop
`
    },
    {
      id: 'apertos', group: 'LEDs e chaves', title: 'Contador de apertos',
      desc: 'Conta quantas vezes a chave 0 é LIGADA (detecção de borda de subida). Ligue e desligue a chave 0 várias vezes.',
      gpioIn: 0x00,
      code: `; compara o estado atual da chave 0 com o anterior
        LDI A,0
        STA 0xC0        ; contagem
        STA 0xC1        ; estado anterior
loop:   LDA 0xE2
        LDI B,1
        AND             ; isola a chave 0
        STA 0xC2        ; atual
        LDB 0xC1        ; B = anterior
        CMP             ; atual - anterior
        JZ same         ; igual: nada mudou
        JC up           ; atual > anterior: foi LIGADA
        JMP save        ; foi desligada: não conta
up:     LDA 0xC0
        LDI B,1
        ADD
        STA 0xC0
        STA 0xE3        ; mostra a contagem
save:   LDA 0xC2
        STA 0xC1
same:   JMP loop
`
    },
    {
      id: 'roleta', group: 'LEDs e chaves', title: 'Roleta de LEDs (aleatório)',
      desc: 'Gerador pseudoaleatório (x ← 5x + 1). Com a chave 0 LIGADA a roleta gira; ao desligar, para num valor.',
      gpioIn: 0x01,
      code: `; congruencial linear: x' = 5x + 1 (mod 256), período 256
        LDI A,7
        STA 0xC0        ; semente
loop:   LDA 0xE2
        LDI B,1
        AND             ; chave 0
        JZ loop         ; desligada: congela
        LDA 0xC0        ; x
        STA 0xC1
        LDB 0xC1
        ADD             ; 2x
        STA 0xC1
        LDB 0xC1
        ADD             ; 4x
        LDB 0xC0
        ADD             ; 5x
        LDI B,1
        ADD             ; 5x + 1
        STA 0xC0
        STA 0xE3        ; mostra nos LEDs
        JMP loop
`
    },

    // ------------------------------------------------------------ matemática
    {
      id: 'multiplica', group: 'Matemática', title: 'Multiplicação por somas',
      desc: 'Calcula 7 × 6 somando 6 sete vezes (não existe instrução de multiplicar). Resultado: 42 = 0x2A nos LEDs.',
      gpioIn: 0x00,
      code: `; multiplicar é somar repetidamente
        LDI A,0
        STA 0xC0        ; acumulador
        LDI A,7
        STA 0xC1        ; 7 repetições
loop:   LDA 0xC0
        LDI B,6
        ADD             ; acumulador += 6
        STA 0xC0
        LDA 0xC1
        LDI B,1
        SUB
        STA 0xC1        ; repetições -= 1
        JNZ loop        ; flags do SUB: continua se != 0
        LDA 0xC0
        STA 0xE3        ; 42
        HLT
`
    },
    {
      id: 'fibonacci', group: 'Matemática', title: 'Sequência de Fibonacci',
      desc: 'Mostra 1, 1, 2, 3, 5, 8, 13… nos LEDs até estourar 8 bits (233 é o último). Aí acende todos os LEDs.',
      gpioIn: 0x00,
      code: `; RAM[0xC0] = anterior, RAM[0xC1] = atual, RAM[0xC2] = temporário
        LDI A,1
        STA 0xC0
        STA 0xC1
loop:   LDA 0xC1
        STA 0xE3        ; mostra o atual
        LDI A,0         ; atraso
        LDI B,1
d:      SUB
        JNZ d
        LDA 0xC1
        STA 0xC2        ; guarda o atual
        LDB 0xC0        ; B = anterior
        ADD             ; A = atual + anterior
        JC fim          ; carry: passou de 255
        STA 0xC1        ; novo atual
        LDA 0xC2
        STA 0xC0        ; novo anterior = atual antigo
        JMP loop
fim:    LDI A,0xFF
        STA 0xE3        ; tudo aceso = fim
        HLT
`
    },
    {
      id: 'quadrados', group: 'Matemática', title: 'Quadrados perfeitos',
      desc: 'Mostra 1, 4, 9, 16, 25… 225 usando a soma dos números ímpares (1+3+5+…). Para quando estoura 8 bits.',
      gpioIn: 0x00,
      code: `; n² = soma dos n primeiros ímpares: 1, 1+3, 1+3+5, ...
        LDI A,0
        STA 0xC0        ; quadrado
        LDI A,1
        STA 0xC1        ; próximo ímpar
loop:   LDA 0xC0
        LDB 0xC1
        ADD             ; quadrado += ímpar
        JC fim          ; passou de 255
        STA 0xC0
        STA 0xE3        ; mostra
        LDA 0xC1
        LDI B,2
        ADD
        STA 0xC1        ; ímpar += 2
        LDI A,0         ; atraso
        LDI B,1
d:      SUB
        JNZ d
        JMP loop
fim:    HLT
`
    },

    // ------------------------------------------------------------ UART
    {
      id: 'ola', group: 'UART (serial)', title: 'Escrever "OLA"',
      desc: 'Espera a UART ficar livre (TX_READY) antes de cada caractere: técnica de polling.',
      gpioIn: 0x00,
      code: `; envia 'O', 'L', 'A' pela UART
w1:     LDA 0xE1        ; status
        LDI B,0x02      ; máscara TX_READY (bit 1)
        AND             ; A = status AND 2
        JZ w1           ; se 0, a UART está ocupada: espera
        LDI A,'O'
        STA 0xE0
w2:     LDA 0xE1
        LDI B,0x02
        AND
        JZ w2
        LDI A,'L'
        STA 0xE0
w3:     LDA 0xE1
        LDI B,0x02
        AND
        JZ w3
        LDI A,'A'
        STA 0xE0
        HLT
`
    },
    {
      id: 'alfabeto', group: 'UART (serial)', title: 'Alfabeto A–Z',
      desc: 'Imprime ABCDEFGHIJKLMNOPQRSTUVWXYZ usando o fato de que letras são números consecutivos (código ASCII).',
      gpioIn: 0x00,
      code: `; 'A' = 0x41, 'B' = 0x42, ... 'Z' = 0x5A; depois do Z vem '[' = 0x5B
        LDI A,'A'
        STA 0xC0        ; letra atual
loop:   LDA 0xE1
        LDI B,0x02
        AND
        JZ loop         ; espera TX_READY
        LDA 0xC0
        STA 0xE0        ; envia a letra
        LDI B,1
        ADD             ; próxima letra
        STA 0xC0
        LDI B,0x5B      ; passou do Z?
        CMP
        JNZ loop
w:      LDA 0xE1        ; envia uma quebra de linha no fim
        LDI B,0x02
        AND
        JZ w
        LDI A,10
        STA 0xE0
        HLT
`
    },
    {
      id: 'eco-uart', group: 'UART (serial)', title: 'Eco da UART (RX → TX)',
      desc: 'Espera chegar um caractere e o devolve. Digite no campo "Enviar para a UART" do simulador.',
      gpioIn: 0x00,
      code: `; eco: devolve cada caractere recebido
loop:   LDA 0xE1        ; status
        LDI B,0x01      ; máscara RX_VALID (bit 0)
        AND
        JZ loop         ; nada chegou ainda
        LDA 0xE0        ; lê o caractere (isso limpa RX_VALID)
        STA 0xC0        ; guarda na RAM
w:      LDA 0xE1
        LDI B,0x02      ; máscara TX_READY
        AND
        JZ w            ; espera a UART livre
        LDA 0xC0
        STA 0xE0        ; devolve o caractere
        JMP loop
`
    },
    {
      id: 'maiusculas', group: 'UART (serial)', title: 'Eco em MAIÚSCULAS',
      desc: 'Devolve o que você digitar, convertendo a-z em A-Z (subtrai 0x20). Digite "ola, mundo!".',
      gpioIn: 0x00,
      code: `; minúscula = 0x61..0x7A; maiúscula = minúscula - 0x20
loop:   LDA 0xE1
        LDI B,0x01
        AND
        JZ loop         ; espera RX_VALID
        LDA 0xE0        ; A = caractere
        LDI B,0x61      ; 'a'
        CMP
        JC maybe        ; C=1: caractere >= 'a'
        JMP send        ; menor que 'a': não mexe
maybe:  LDI B,0x7B      ; '{' (logo depois do 'z')
        CMP
        JC send         ; >= '{': também não é minúscula
        LDI B,0x20
        SUB             ; converte
send:   STA 0xC0
w:      LDA 0xE1
        LDI B,0x02
        AND
        JZ w            ; espera TX_READY
        LDA 0xC0
        STA 0xE0
        JMP loop
`
    },
    {
      id: 'teclas', group: 'UART (serial)', title: 'Contador de teclas',
      desc: 'Cada caractere recebido pela UART soma 1 nos LEDs. Digite algo e veja o contador subir.',
      gpioIn: 0x00,
      code: `; conta os caracteres que chegam
        LDI A,0
        STA 0xC0
loop:   LDA 0xE1
        LDI B,0x01
        AND
        JZ loop         ; espera RX_VALID
        LDA 0xE0        ; lê (consome) o caractere
        LDA 0xC0
        LDI B,1
        ADD
        STA 0xC0
        STA 0xE3        ; mostra a contagem
        JMP loop
`
    },
    {
      id: 'soma-digitos', group: 'UART (serial)', title: 'Somador de dígitos',
      desc: 'Digite dois dígitos (ex.: 3 e 4) e o computador responde a soma (7). Dígitos ASCII valem 0x30 + valor.',
      gpioIn: 0x00,
      code: `; '0'..'9' = 0x30..0x39; soma = c1 + c2 - 0x30
r1:     LDA 0xE1
        LDI B,0x01
        AND
        JZ r1           ; espera o 1º dígito
        LDA 0xE0
        STA 0xC0
r2:     LDA 0xE1
        LDI B,0x01
        AND
        JZ r2           ; espera o 2º dígito
        LDA 0xE0
        LDB 0xC0
        ADD             ; c1 + c2
        LDI B,0x30
        SUB             ; tira um 0x30 sobrando
        STA 0xC1
w:      LDA 0xE1
        LDI B,0x02
        AND
        JZ w            ; espera TX_READY
        LDA 0xC1
        STA 0xE0        ; responde (funciona para somas até 9)
        HLT
`
    },
    {
      id: 'foguete', group: 'UART (serial)', title: 'Foguete: 5…1 e "GO"',
      desc: 'Contagem regressiva nos LEDs; na ignição acende todos os LEDs e escreve GO pela UART.',
      gpioIn: 0x00,
      code: `        LDI A,5
        STA 0xC0
cnt:    LDA 0xC0
        STA 0xE3        ; mostra a contagem
        LDI A,0         ; atraso
        LDI B,1
d:      SUB
        JNZ d
        LDA 0xC0
        SUB             ; B ainda vale 1
        STA 0xC0
        JNZ cnt
        LDI A,0xFF
        STA 0xE3        ; ignição!
w1:     LDA 0xE1
        LDI B,0x02
        AND
        JZ w1
        LDI A,'G'
        STA 0xE0
w2:     LDA 0xE1
        LDI B,0x02
        AND
        JZ w2
        LDI A,'O'
        STA 0xE0
        HLT
`
    },

    // ------------------------------------------------------------ sistema
    {
      id: 'autoteste', group: 'Sistema', title: 'Autoteste da ROM (o programa real)',
      desc: 'É exatamente o programa que está hoje na ROM do VHDL. Termina com 0xA5 nos LEDs e "J" na UART.',
      gpioIn: 0x25,
      code: selftest
    }
  ];

  return { list, selftest };
});
