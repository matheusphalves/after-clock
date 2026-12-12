# Clock

O projeto usa um único domínio de clock de 50 MHz. Cada ciclo dura 20 ns. A restrição de tempo está em `hw/after_clock_hw_top.sdc`.

## Reset

O reset interno da CPU é síncrono e ativo em `1`. No topo da placa:

- `reset_n` é a tecla externa ativa em `0`;
- a entrada é sincronizada em dois estágios;
- um reset de energização mantém a CPU parada por 16 ciclos;
- qualquer reset leva a FSM para `S_MAR`, o PC para `0x0000` e as flags para zero.

## Parâmetros

O topo passa estes genéricos ao sistema:

| Parâmetro | Padrão | Função |
|---|---:|---|
| `CLKS_PER_BIT` | 5208 | UART de 50 MHz a aproximadamente 9600 baud |
| `PS2_TIMEOUT` | 100000 | limite de espera do receptor PS/2 opcional |
| `DEBOUNCE_CYCLES` | 500000 | 10 ms para o botão STEP |

O clock não é interrompido no modo passo a passo. Apenas as transições da unidade de controle são habilitadas ou congeladas.
