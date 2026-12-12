# RAM

A RAM da v2 é `ram_8kx8.vhd`: 8192 posições de 8 bits, mapeadas em `0x4000–0x5FFF`. A seleção usa os bits de endereço `15 downto 13`.

## Temporização

A leitura é registrada e responde um ciclo depois do pedido, como a ROM e a E/S. A escrita ocorre quando `ram_ce` e `mem_write` estão ativos. O conteúdo não é limpo pelo reset da CPU.

## Uso pelo software

O sistema operacional usa a RAM assim:

| Faixa | Uso |
|---|---|
| `0x4000–0x4FFF` | programa carregado ou aplicativo residente em execução |
| `0x5000–0x50FF` | dados, diretório e trechos auto-modificáveis do monitor |
| `0x5100–0x59FF` | monitor copiado da ROM |
| `0x5A00–0x5BFF` | área de trabalho do bootloader |
| `0x5C00–0x5FFF` | pilha |

O bootloader grava padrões `0x55` e `0xAA` e lê de volta cada byte para testar a RAM antes de copiar o sistema operacional.
