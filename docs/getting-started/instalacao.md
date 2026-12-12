# Instalação e requisitos

## Ferramentas

- Python 3 para o montador e os testes do software.
- Quartus Prime Lite 25.1 para síntese e programação da Cyclone IV.
- Questa fornecido com o Quartus para os testbenches VHDL.
- KiCad, se você for abrir ou alterar o painel frontal em `hw/pcb/after_clock_panel`.

O script `hw/run_tests.sh` procura o Questa em `~/altera_lite/25.1std/questa_fse/bin`. Para outra instalação, defina `QUESTA_BIN`.

## Obter e entrar no projeto

```bash
git clone <URL-do-repositório>
cd after-clock
```

O repositório não fixa dependências Python em um arquivo de pacote. Os scripts de software usam a biblioteca padrão do Python.

## Testes

```bash
# Montador
python3 -m unittest sw/tools/test_asm.py

# Regressão VHDL: v1, v2 ou tudo
hw/run_tests.sh v2
hw/run_tests.sh v1
hw/run_tests.sh

# Sistema completo e aplicativos, ambos usam Questa
sw/sistema/testar.sh
sw/sistema/testar_apps.sh
```

Se o Questa não estiver no caminho padrão:

```bash
QUESTA_BIN=/caminho/para/questa/bin hw/run_tests.sh v2
```

## Servir a documentação

Instale o tema Material em um ambiente virtual e rode:

```bash
python3 -m venv .venv
. .venv/bin/activate
python3 -m pip install mkdocs-material
mkdocs serve
```

Abra o endereço mostrado pelo MkDocs. A fonte está em `docs/` e o diretório `site/` é gerado; não edite os arquivos gerados.
