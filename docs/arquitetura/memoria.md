# Organização da memória

A CPU endereça 64 KiB, mas somente algumas janelas têm hardware. O decodificador em `hw/v2/memory/address_decoder_v2.vhd` ativa no máximo um alvo por acesso.

| Faixa | Tamanho | Alvo | Regra |
|---|---:|---|---|
| `0x0000–0x0FFF` | 4 KiB | ROM | leitura; escrita ignorada |
| `0x4000–0x5FFF` | 8 KiB | RAM | leitura e escrita |
| `0x8000–0x87FF` | 2 KiB | VRAM | leitura e escrita |
| `0xF000–0xF007` | 8 bytes | E/S | registradores mapeados em memória |
| demais | — | não mapeado | leitura `0x00`, escrita ignorada |

A ROM e a RAM têm leitura registrada com latência de um ciclo. A RAM não é inicializada pelo reset da CPU. O `SP` começa em `0x6000`; portanto, a primeira operação de pilha usa o último byte da RAM, `0x5FFF`.

## E/S

A tabela inclui os registros dos blocos opcionais para manter a especificação do HDL completa. Na montagem física serão usados UART, GPIO e painel frontal; `PS2_*`, `AUDIO` e `VIDEO_CTRL` não terão conectores ou componentes externos.

| Endereço | Registro | Uso |
|---|---|---|
| `0xF000` | `UART_DATA` | lê byte recebido ou envia byte quando escrita |
| `0xF001` | `UART_STATUS` | `RX_VALID`, `TX_READY`, erro de enquadramento |
| `0xF002` | `GPIO_IN` | entradas sincronizadas |
| `0xF003` | `GPIO_OUT` | LEDs, cabeçalho e saídas |
| `0xF004` | `PS2_DATA` | último scancode recebido |
| `0xF005` | `PS2_STATUS` | validade e erro do PS/2 |
| `0xF006` | `AUDIO` | valor de 8 bits do DAC |
| `0xF007` | `VIDEO_CTRL` | `VBLANK`, cor do texto e cor do fundo |

A leitura de `UART_DATA` limpa `RX_VALID` e o erro de enquadramento. A leitura de `PS2_DATA` limpa `PS2_VALID` e o erro do receptor. Cada acesso deve durar um ciclo.

## VRAM e vídeo opcionais

A VRAM e o gerador de vídeo existem no HDL para simulação e futuras variantes, mas não fazem parte da montagem física planejada. Quando o perfil de vídeo é habilitado, o vídeo usa `0x8000` como início da tela. O caractere na coluna `c` e linha `l` está em `0x8000 + l × 40 + c`. A tela tem 40×30 caracteres em VGA 640×480, com cada célula ampliando uma fonte 8×8 para 16×16 pixels.
