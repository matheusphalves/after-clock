# Programas e exemplos

## Exemplos montáveis

| Arquivo | Uso |
|---|---|
| `sw/examples/hello.asm` | saída simples pela UART e parada em `HLT` |
| `sw/examples/ola_so.asm` | chama a BIOS e demonstra execução a partir da RAM |
| `sw/examples/snake.asm` | jogo para a interface de texto; pode ser carregado com `L` |
| `sw/apps/calculadora.asm` | aplicativo residente `CALC` |
| `sw/selftest/selftest_v2.asm` | autoteste abrangente da CPU v2 |
| `sw/licoes/l1_ldi.asm` a `l8_mapa.asm` | exercícios graduais da arquitetura |

## Montar um exemplo

```bash
python3 sw/tools/asm.py sw/examples/hello.asm \
  --hex /tmp/hello.hex --lst /tmp/hello.lst
```

Para gerar uma ROM completa com `OLA_SO` e `CALC`:

```bash
python3 sw/tools/build_sistema.py --saida /tmp/after-clock-build
```

A listagem do sistema fica em `/tmp/after-clock-build/sistema.lst`.

## Snake e vídeo

A CPU escreve códigos de caracteres na VRAM em `0x8000–0x84AF`. O vídeo oferece ASCII e glifos próprios para elementos do jogo. A sincronização pode usar o bit `VBLANK` de `VIDEO_CTRL`, lido por polling.

A implementação atual deve ser validada pelos testbenches VHDL em `hw/v2/` e pelos scripts do sistema em `sw/sistema/`.
