# Logisim Evolution

Não há um arquivo `.circ` de Logisim Evolution no estado atual do repositório. A implementação executável e verificável é o VHDL, com testbenches no Questa.

Os diagramas de arquitetura estão em:

- `notes/C1AOP - Desenho arquitetural - revisado.drawio`;
- `sw/tools/gen_drawio_v2.py`, que gera material da v2.

## Como usar esta referência

Use o Logisim como ferramenta complementar para reproduzir blocos didáticos, sem tratá-lo como fonte de verdade. Os sinais que precisam ser preservados na reprodução são:

- barramento de dados de 8 bits;
- endereços de 16 bits;
- latência de um ciclo para memória;
- FSM com busca em `S_MAR`, `S_RD`, `S_LD`, `S_DEC` e execução;
- flags `Z,C,N,V` registradas;
- pilha descendente iniciando em `0x6000`.

Uma futura migração para Logisim deve incluir um testbench equivalente ao de `hw/v2` e declarar claramente se simula a v1 ou a v2.
