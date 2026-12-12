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

## Snake e o perfil opcional de vídeo

O arquivo `sw/examples/snake.asm` depende da VRAM e do gerador de vídeo implementados no HDL. Ele permanece no repositório como exemplo de uma variante opcional, mas não faz parte da demonstração física planejada, que usa UART, GPIO e painel frontal.

A implementação atual deve ser validada pelos testbenches VHDL em `hw/v2/` e pelos scripts do sistema em `sw/sistema/`.
