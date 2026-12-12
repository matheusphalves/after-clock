# Unidade de controle

`hw/v2/cpu/control_unit_v2.vhd` implementa uma FSM de Moore. As saídas são sinais de habilitação para o datapath, a memória e a E/S.

## Estados

| Estado | Ação principal |
|---|---|
| `S_MAR` | `MAR ← PC` ou prepara um endereço |
| `S_RD` | pede leitura e incrementa `PC` |
| `S_LD` | captura opcode ou byte de operando no `IR` |
| `S_DEC` | decide se há mais bytes e antecipa o próximo endereço |
| `S_EXEC` | executa instruções simples ou inicia operação longa |
| `S_X1…S_X6` | completam memória, pilha, `CALL` e `RET` |
| `S_HALT` | mantém a CPU parada até o reset |

Como os alvos de memória respondem um ciclo depois, a FSM registra em `mem_src` se a resposta veio da ROM, RAM, VRAM ou E/S. Endereços não mapeados retornam zero.

## Passo a passo

`step_control.vhd` produz `ce`. Com `run_sw=1`, `ce` permanece ativo. Com `run_sw=0`, um botão libera um ciclo; no modo de instrução libera ciclos até a próxima fronteira. O botão é sincronizado e passa por debounce de 10 ms no valor padrão de 50 MHz.
