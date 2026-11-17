# Sistema do After Clock: BIOS, bootloader, SO e biblioteca de aplicativos

Código em `sw/sistema/`. Montagem: `python3 sw/tools/build_sistema.py`. Teste da biblioteca: `sw/sistema/testar_apps.sh`. Teste regressivo: `sw/sistema/testar.sh`.

## Do reset ao prompt

```text
RESET  ->  PC = 0x0000  ->  JMP boot                     (BIOS, bios.asm)
           boot (ROM 0x0200):
             1. SP = 0x6000, LEDs = 1, banner pela serial
             2. testa a RAM do SO (grava 0x55 e 0xAA em cada byte e lê de volta)      LEDs = 2
             3. copia a imagem do SO da ROM (0x0700) para a RAM (0x5100), somando bytes
             4. compara a soma com a calculada pelo montador                           LEDs = 3
             5. JMP 0x5100
           SO (RAM 0x5100): inicializa e imprime o prompt                         LEDs = 4, depois 5
```

Se a RAM falhar, o bootloader escreve `ERRO: RAM com defeito.` e para (`HLT`, LEDs = 1110). Se a soma não
conferir, escreve `ERRO: a soma do SO nao confere: XX` e para (LEDs = 1100).

## Biblioteca de aplicativos

A ROM guarda os bytes dos aplicativos, montados para `ORG 0x4000`. O SO mantém um diretório com registros de
12 bytes:

```text
8 bytes de nome + 2 bytes de origem na ROM + 2 bytes de tamanho
```

O aplicativo não executa diretamente da ROM. O comando `R` copia seus bytes para `0x4000` e salta para lá.
Assim, programas que usam dados ou código auto-modificável, como o Snake, continuam funcionando. O aplicativo
termina com `RET` e devolve o controle ao monitor.

Comandos:

```text
P       lista os aplicativos residentes
R 0     copia e executa OLA_SO
R 1     copia e executa CALC
```

A primeira biblioteca contém:

| Índice | Nome | Tamanho | Função |
|---:|---|---:|---|
| 0 | `OLA_SO` | 58 bytes | testa chamadas da BIOS e retorna ao SO |
| 1 | `CALC` | 243 bytes | calcula expressões hexadecimais como `0A+03` e `0A-03` |

A calculadora lê cinco caracteres, sem Enter. Exemplo:

```text
> R 1
Calculadora hexadecimal
Expr (HH+HH): 0A+03 = 0D
>
```

O comando `L` continua disponível para carregar programas vindos do notebook, incluindo o Snake.

## Mapa de memória

| Região | Endereços | Conteúdo |
|---|---|---|
| ROM | 0x0000 | vetor de reset (`JMP boot`) |
| ROM | 0x0010-0x0021 | tabela de chamadas da BIOS (endereços fixos) |
| ROM | 0x0100-0x015F | rotinas da BIOS (96 bytes) |
| ROM | 0x0200-0x03E8 | bootloader (489 bytes) |
| ROM | 0x0500-0x062C | aplicativos residentes: `OLA_SO` e `CALC` |
| ROM | 0x0700-0x0E08 | imagem do SO (1801 bytes) |
| RAM | 0x4000-0x4FFF | aplicativo em execução, carregado com `L` ou `R` |
| RAM | 0x5000-0x50FF | dados do SO, diretório e código auto-modificável |
| RAM | 0x5100-0x59FF | SO, copiado da ROM |
| RAM | 0x5A00-0x5BFF | área de trabalho do bootloader |
| RAM | 0x5C00-0x5FFF | pilha |

A ROM continua tendo 4 KB. O `build_sistema.py` verifica que BIOS, bootloader, aplicativos e SO não se sobrepõem
e cabem no espaço disponível.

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
| `sw/sistema/defs.inc` | constantes e mapa de memória compartilhados |
| `sw/sistema/bios.asm` | vetor de reset, tabela de chamadas e rotinas de E/S |
| `sw/sistema/boot.asm` | bootloader |
| `sw/sistema/os.asm` | SO, diretório, comandos `P` e `R`, cópia de aplicativos |
| `sw/apps/calculadora.asm` | aplicativo residente de calculadora |
| `sw/tools/build_sistema.py` | monta aplicativos, empacota a ROM e gera `rom_sistema_pkg.vhd` |
| `sw/sistema/testar_apps.sh` | teste da biblioteca, calculadora e comando `R` |
| `sw/sistema/testar.sh` | regressão do monitor e carregamento pela UART simulada |

O montador não tem `include` nem ligador. O `build_sistema.py` monta cada aplicativo separadamente, calcula seu
tamanho, atribui uma origem na ROM, gera as constantes do diretório e monta o SO com essa informação.

## Verificado em simulação

Com Questa, CPU v2 completa e UART de simulação:

- `sw/sistema/testar_apps.sh`: OK. Lista `OLA_SO` e `CALC`, executa `R 1`, calcula `0A+03 = 0D`, executa `R 0`
  e rejeita índice inválido.
- `sw/sistema/testar.sh`: OK. Boot completo, `L`, `D`, `G`, checksum errado, hexadecimal inválido e `G` sem endereço.
- A ROM gerada usa 2708 posições preenchidas de 4096 e a imagem do SO tem 1801 bytes.

## Ainda não verificado na FPGA

- A nova ROM com `P`, `R` e `CALC` ainda não foi gravada na placa.
- A revisão `after_clock_sistema` precisa ser recompilada no Quartus com a nova `rom_sistema_pkg.vhd`.
- Depois da compilação, o `.sof` será testado via JTAG. A flash não será gravada.
