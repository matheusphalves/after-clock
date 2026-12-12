# Sistema operacional

O sistema operacional é um monitor em assembly que roda na RAM. O código-fonte está em `sw/sistema/os.asm`; `bios.asm` fornece as rotinas fixas de E/S.

## Inicialização

O bootloader copia o monitor de `0x0700–0x0E08` na ROM para `0x5100` na RAM e transfere o controle. O monitor então mostra o prompt pela UART.

## Comandos

| Comando | Função |
|---|---|
| `?` | mostra ajuda |
| `D [fim]` | despeja bytes da RAM |
| `M endereço byte...` | modifica memória |
| `G endereço` | executa programa na RAM |
| `L endereço` | carrega bytes pela UART; `.CC` encerra com checksum |
| `P` | lista aplicativos residentes |
| `R índice` | copia e executa aplicativo da ROM |

Os aplicativos executam em `0x4000` e retornam com `RET`. O diretório residente usa registros de 12 bytes: oito bytes de nome, dois de origem na ROM e dois de tamanho.

## Chamadas da BIOS

| Endereço | Nome | Entrada |
|---:|---|---|
| `0x0010` | `SYS_PUTC` | `A` = caractere |
| `0x0013` | `SYS_GETC` | devolve caractere em `A` |
| `0x0016` | `SYS_PUTS` | `HL` = texto terminado em zero |
| `0x0019` | `SYS_PRINT_HEX` | `A` = byte |
| `0x001C` | `SYS_PUTNL` | CR/LF |
| `0x001F` | `SYS_PUTSPACE` | espaço |

A tabela e as constantes estão em `sw/sistema/defs.inc`. O sistema usa polling da UART e não possui interrupções.

## Teste

```bash
sw/sistema/testar.sh
sw/sistema/testar_apps.sh
```

Esses scripts montam uma ROM temporária e exercitam boot, prompt, carga, memória, execução, checksum, diretório e calculadora.
