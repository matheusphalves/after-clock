# Contribuição

## Antes de alterar

1. Identifique se a mudança é para a v2 oficial ou para a v1 mantida como plano B.
2. Consulte o RTL antes de atualizar tabelas: `isa_v2_pkg.vhd`, `address_decoder_v2.vhd` e `io_peripherals_v2.vhd` são as referências.
3. Evite editar diretamente arquivos gerados, como `rom_sistema_pkg.vhd`; altere as fontes e rode o gerador.

## Verificação mínima

```bash
python3 -m unittest sw/tools/test_asm.py
hw/run_tests.sh v2
sw/sistema/testar.sh
sw/sistema/testar_apps.sh
mkdocs build --strict
```

Se uma ferramenta não estiver disponível, registre isso na descrição da mudança. Para alterações em hardware, inclua ou atualize um testbench. Para alterações na ISA, atualize o pacote VHDL, o montador, os programas afetados e esta documentação.

## Documentação

As páginas ficam em `docs/` e entram no `nav` de `mkdocs.yml`. O diretório `site/` é gerado e não deve receber alterações manuais.

Prefira nomes de arquivos sem acentos, tabelas curtas e exemplos que possam ser copiados. Registre o estado físico com precisão: “sintetizado”, “simulado” e “testado na placa” são evidências diferentes.
