# Contador de programa (PC)

O `PC` é um registrador de 16 bits implementado em `hw/v2/cpu/program_counter16.vhd`. Ele aponta para o próximo byte a ser buscado.

## Operações

- incremento de um byte durante `S_RD`;
- carga de um endereço de 16 bits para saltos, chamadas e retornos;
- carga separada dos bytes baixo e alto durante `RET`;
- reset síncrono para `0x0000`.

O incremento ocorre junto com o pedido de leitura. Por isso, depois de buscar um opcode ou operando, o PC já aponta para o próximo byte. Em `CALL`, esse valor é o endereço de retorno que vai para a pilha.

O PC também pode fornecer o byte baixo ou alto ao barramento. A unidade de controle usa essa fonte ao montar os bytes do endereço de retorno.
