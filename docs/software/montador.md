# Montador

<div class="grid cards" markdown>

-   :material-chip: __Bootloader__

    ---

    O que roda ao ligar e como o SO é carregado.

    [:octicons-arrow-right-24: Bootloader](bootloader.md)

-   :material-console: __Sistema operacional__

    ---

    O monitor, seus comandos e a conexão serial.

    [:octicons-arrow-right-24: Sistema operacional](sistema-operacional.md)

-   :material-gamepad-variant: __Programas e exemplos__

    ---

    Enviar `.asm` pela UART e rodar Snake e After Quest.

    [:octicons-arrow-right-24: Programas e exemplos](programas.md)

</div>

O montador está em `sw/tools/asm.py`. Ele implementa a ISA v2 sem dependências externas e pode gerar Intel HEX, listagem e um pacote VHDL para a ROM.

## Sintaxe suportada

- `ORG`, `DB`, `DW`, `DS`;
- rótulos e `EQU`;
- números decimal, hexadecimal (`0x` ou `$`) e binário (`0b`);
- literais de caractere e strings;
- expressões com `+` e `-`;
- prefixos `<` e `>` para byte baixo e alto;
- mnemônicos da [ISA v2](../isa/opcodes.md).

O montador não possui `include` nem ligador. O `build_sistema.py` concatena as definições necessárias antes de montar BIOS, bootloader e sistema operacional.

## Exemplo

```bash
python3 sw/tools/asm.py sw/examples/hello.asm \
  --hex build/hello.hex \
  --lst build/hello.lst \
  --rom-pkg hw/v2/memory/rom_image_pkg.vhd
```

Para não sobrescrever a ROM usada pelo projeto, prefira um arquivo temporário durante os testes. O arquivo `rom_image_pkg.vhd` é a fonte incluída na síntese principal.

## Testes

```bash
python3 -m unittest sw/tools/test_asm.py
```

Os testes cobrem parsing, expressões, bytes de operandos, rótulos e rejeição de programas inválidos.
