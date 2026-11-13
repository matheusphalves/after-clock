# Sistema do After Clock: BIOS, bootloader e SO

Código em `sw/sistema/`. Montagem: `python3 sw/tools/build_sistema.py`. Teste: `sw/sistema/testar.sh`.

## Do reset ao prompt

```text
RESET  ->  PC = 0x0000  ->  JMP boot                     (BIOS, bios.asm)
           boot (ROM 0x0500):
             1. SP = 0x6000, LEDs = 1, banner pela serial
             2. testa a RAM do SO (grava 0x55 e 0xAA em cada byte e lê de volta)      LEDs = 2
             3. copia a imagem do SO da ROM (0x0800) para a RAM (0x5100), somando os bytes
             4. compara a soma com a que o montador calculou                           LEDs = 3
             5. JMP 0x5100
           SO (RAM 0x5100): zera variáveis, imprime o banner, prompt ">"              LEDs = 4, depois 5
```

Se a RAM falhar o bootloader escreve "ERRO: RAM com defeito." e para (HLT, LEDs = 1110). Se a soma não
conferir escreve "ERRO: a soma do SO nao confere: XX" e para (LEDs = 1100).

## Mapa de memória

| Região | Endereços | Conteúdo |
|---|---|---|
| ROM | 0x0000 | vetor de reset (`JMP boot`) |
| ROM | 0x0010-0x0021 | tabela de chamadas da BIOS (endereços fixos) |
| ROM | 0x0100-0x015F | rotinas da BIOS (96 bytes) |
| ROM | 0x0500-0x06E8 | bootloader (489 bytes) |
| ROM | 0x0800-0x0CBC | imagem do SO (1213 bytes) |
| RAM | 0x4000-0x4FFF | programas do usuário (comando `L`) |
| RAM | 0x5000-0x50FF | dados do SO: linha digitada, variáveis, trechos auto-modificáveis |
| RAM | 0x5100-0x59FF | o SO, copiado da ROM |
| RAM | 0x5A00-0x5BFF | área de trabalho do bootloader |
| RAM | 0x5C00-0x5FFF | pilha |

## Chamadas da BIOS

Um programa faz `CALL` ao endereço. Os nomes (`SYS_PUTC` etc.) estão em `sw/sistema/defs.inc`.

| Endereço | Nome | Entrada | Efeito |
|---|---|---|---|
| 0x0010 | SYS_PUTC | A = caractere | envia pela UART |
| 0x0013 | SYS_GETC | | espera um caractere e o devolve em A |
| 0x0016 | SYS_PUTS | HL = texto terminado em 0 | envia o texto |
| 0x0019 | SYS_PRINT_HEX | A = byte | imprime 2 dígitos hexa |
| 0x001C | SYS_PUTNL | | CR + LF |
| 0x001F | SYS_PUTSPACE | | imprime um espaço |

## Arquivos

| Arquivo | Papel |
|---|---|
| `defs.inc` | constantes e mapa de memória, coladas no início de cada parte pelo `build_sistema.py` |
| `bios.asm` | vetor de reset, tabela de chamadas e rotinas de E/S |
| `boot.asm` | bootloader |
| `os.asm` | SO (monitor), montado para rodar em 0x5100 |
| `build_sistema.py` | monta o SO, mede tamanho e soma, monta a ROM com a imagem embutida, confere regiões |

O montador não tem `include` nem ligador, por isso o `build_sistema.py` faz os dois papéis. O SO é montado
primeiro (para a RAM), e seus bytes entram na ROM como dados em `0x0800`.

## Verificado

Em simulação (Questa, CPU v2 completa, UART com 16 clocks por bit):

- `sw/sistema/testar.sh`: 12 conferências OK (boot completo, `L`, `D`, `G` com programa que chama a BIOS, soma
  errada recusada, hexa inválido, `G` sem endereço).
- Boot com um bit trocado na imagem do SO na ROM: o bootloader para com "a soma do SO nao confere: AA", LEDs = 1100.
- Boot com RAM que "não guarda" 0x55 (teste alterado): para com "RAM com defeito", LEDs = 1110.
- Snake carregado por `L` e jogado até `Q`, ligando do zero (`sw/boot/jogar_snake.sh`).
- Quartus: revisão `after_clock_sistema` (hw/kit) compila: 724 LEs, 41% da memória, folga de tempo +5,0 ns.

## Não verificado

- Nada disto foi gravado na placa ainda.
- A simulação usa 16 clocks por bit na UART. A UART a 9600 baud real (5208 clocks por bit) não foi exercitada
  em hardware.
- A revisão `after_clock_sistema` não foi simulada com o topo do kit (painel, STEP). A CPU e a ROM foram.
- O teste de RAM cobre só a região do SO (0x5100-0x55BC), não a RAM inteira.
