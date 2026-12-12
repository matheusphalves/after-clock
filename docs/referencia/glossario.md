# Glossário

| Termo | Significado |
|---|---|
| **ALU / ULA** | Unidade lógico-aritmética que calcula operações sobre `A` e `B`. |
| **AS** | Active Serial, modo de configuração da FPGA por flash. |
| **DBUS** | Barramento interno de dados de 8 bits. |
| **E/S** | Entrada e saída; no projeto, periféricos mapeados em `0xF000`. |
| **FSM** | Máquina de estados finitos que implementa a unidade de controle. |
| **GPIO** | Entradas e saídas gerais expostas por `GPIO_IN` e `GPIO_OUT`. |
| **HL** | Registrador de 16 bits usado como ponteiro indireto. |
| **ISA** | Arquitetura do conjunto de instruções. |
| **little-endian** | Convenção que armazena primeiro o byte menos significativo. |
| **MAR** | Registrador de endereço de memória. |
| **opcode** | Código de operação no primeiro byte de uma instrução. |
| **PC** | Contador de programa. |
| **polling** | Leitura repetida de um status para esperar um periférico. |
| **PS/2** | Interface do teclado; o receptor entrega scancodes brutos. |
| **ROM** | Memória somente leitura usada para o programa inicial. |
| **SP** | Ponteiro de pilha. |
| **UART** | Interface serial assíncrona usada pelo terminal. |
| **VGA** | Saída de vídeo opcional no HDL; o bloco gera texto 640×480. |
| **VRAM** | RAM de vídeo opcional em `0x8000–0x87FF`. |
