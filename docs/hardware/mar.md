# Registrador de endereço de memória (MAR)

O `MAR` é um registrador de 16 bits em `hw/v2/cpu/memory_address_register16.vhd`. Ele separa o endereço calculado pelo datapath do endereço efetivamente apresentado ao decodificador.

O multiplexador `addr_mux` pode escolher:

- `PC`, durante a busca;
- `HL`, para `LDA (HL)`, `STA (HL)` e `LDB (HL)`;
- `SP`, durante pilha e chamadas;
- `imm16`, para acessos diretos e saltos.

A FSM carrega o MAR em `S_MAR` ou em estados de preparação. Em seguida, `S_RD` gera a leitura e o alvo responde no ciclo seguinte. O valor exposto no painel frontal é `panel_addr = MAR`.
