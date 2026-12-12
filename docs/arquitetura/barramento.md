# Barramento do sistema

A CPU v2 possui um barramento de dados interno de 8 bits. `bus_mux_v2.vhd` escolhe uma fonte por ciclo, enquanto sinais de carga determinam qual registrador captura o valor na borda do clock.

## Fontes do barramento

- byte baixo ou alto do `PC`;
- acumulador `A`;
- resultado da ULA;
- byte retornado pela ROM, RAM ou VRAM;
- dado retornado pela E/S;
- byte imediato armazenado no `IR`.

O endereço que chega ao `MAR` pode vir do `PC`, de `HL`, de `SP` ou do imediato de 16 bits. O `MAR` fica visível no painel frontal como barramento de endereços.

## Regras de uso

A unidade de controle garante que somente uma fonte seja selecionada. Cargas como `LDI A,n`, acessos à memória e gravações em E/S usam o mesmo barramento, mas em estados diferentes da FSM.

A memória não é combinacional. Um pedido em `S_RD` é respondido no estado `S_LD`. Essa regra também vale para a E/S e é importante para leituras com efeito colateral, como `UART_DATA` e `PS2_DATA`, que consomem o byte lido.

## Painel

O topo expõe:

| Sinal | Conteúdo |
|---|---|
| `panel_addr` | `MAR[15:0]` |
| `panel_data` | `DBUS[7:0]` |
| `panel_state` | estado codificado da FSM |
| `panel_halt` | indicação de `HLT` |

Em execução livre os LEDs mudam na frequência do clock. O modo passo a passo é o modo adequado para observar o barramento.
