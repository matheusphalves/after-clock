# Componentes de hardware do computador FPGA

Este documento descreve os blocos necessários para o protótipo mínimo: uma CPU própria inspirada no SAP-1, boot a partir de ROM, execução de um programa na RAM e interação por terminal serial. A descrição é independente do fabricante do kit. Pinos, tensões, frequência de clock, periféricos já disponíveis e ferramenta HDL devem ser preenchidos após escolher a placa.

## Visão geral

O hardware será descrito em HDL (Verilog ou VHDL) e sintetizado para a FPGA. A CPU e seus periféricos internos usam lógica síncrona: registradores mudam de estado em uma borda do clock, enquanto a lógica combinacional calcula valores entre bordas.

```mermaid
flowchart LR
    CLK[Clock da placa] --> TOP
    RESET[Reset físico] --> TOP
    subgraph TOP[Top-level do computador]
        CPU[CPU de 8 bits]
        ROM[ROM de boot]
        RAM[RAM de dados/programa]
        DEC[Decodificador de endereços]
        UART[UART]
        GPIO[GPIO: LEDs e botões]
        CPU <-->|endereço, dados, controle| DEC
        DEC <--> ROM
        DEC <--> RAM
        DEC <--> UART
        DEC <--> GPIO
    end
    UART <-->|RX / TX| USB[Adaptador USB-UART e terminal]
    GPIO <-->|pinos| BOARD[LEDs / botões do kit ou expansão]
```

## Convenções de interface

- `clk`: clock de referência fornecido pelo kit FPGA.
- `reset`: reset lógico sincronizado para a CPU; a entrada física pode ser ativa em nível alto ou baixo, conforme a placa.
- Barramento de dados: 8 bits (`data[7:0]`).
- Endereço: 8 bits (`addr[7:0]`), permitindo 256 endereços na arquitetura lógica.
- Controle de memória: `valid`, `write_enable`, `ready` e/ou sinais equivalentes, conforme o protocolo escolhido.
- Em HDL sintetizável, usar multiplexadores e sinais de habilitação para compartilhar barramentos internos; não depender de saídas tri-state internas da FPGA.
- Para entradas assíncronas externas, sincronizar com `clk`. Botões também precisam de debounce.

## Blocos da CPU

### 1. CPU top-level

**Função:** integra o datapath e a unidade de controle e apresenta a interface da CPU para memória e E/S.

**Características propostas:** dados e endereços de 8 bits; operação síncrona; uma instrução por vez; acesso à memória por sinais explícitos. O formato da instrução, a latência de memória e o conjunto de instruções ainda precisam ser especificados.

| Entradas | O que fazem |
|---|---|
| `clk` | Avança o estado sequencial da CPU na borda ativa. |
| `reset` | Inicializa PC, estado de controle e registradores definidos pela arquitetura. |
| `mem_ready` | Informa que a memória/periférico concluiu o acesso solicitado, se o protocolo usar espera. |
| `mem_rdata[7:0]` | Dado retornado pela ROM, RAM ou registrador de E/S selecionado. |

| Saídas | O que fazem |
|---|---|
| `mem_addr[7:0]` | Endereço da leitura/escrita atual. |
| `mem_wdata[7:0]` | Dado que será escrito. |
| `mem_read` | Solicita uma leitura. |
| `mem_write` | Solicita uma escrita. |
| `halted` (opcional) | Indica execução da instrução de parada; útil para depuração. |

### 2. Contador de programa (PC)

**Função:** guarda o endereço da próxima instrução. No reset, recebe o endereço do vetor de boot.

**Características:** 8 bits; suporta incremento, carregamento de endereço em desvios e carregamento do vetor de reset. O endereço exato do vetor depende do mapa escolhido.

| Entradas | O que fazem |
|---|---|
| `clk`, `reset` | Sincronizam e inicializam o contador. |
| `enable` | Permite atualizar o PC. |
| `load` e `load_value[7:0]` | Carregam endereço de desvio ou vetor. |
| `increment` | Avança para o próximo byte de instrução/dado conforme a ISA. |

| Saídas | O que fazem |
|---|---|
| `pc_value[7:0]` | Endereço atual da sequência de instruções. |

### 3. Registrador de instrução (IR) e decodificador

**Função:** retém a instrução buscada e separa opcode e operandos para a unidade de controle.

**Características:** largura a definir pela ISA. Uma instrução pode ocupar um ou mais bytes; não fixar o formato SAP-1 de 4 bits de opcode + 4 bits de endereço sem verificar se suporta as instruções necessárias.

| Entradas | O que fazem |
|---|---|
| `clk`, `reset` | Sincronizam/limpam o registrador quando apropriado. |
| `load_ir` | Habilita a captura da instrução. |
| `instruction_data` | Byte ou palavra lida da memória. |

| Saídas | O que fazem |
|---|---|
| `opcode` | Operação a executar. |
| `operand` / `immediate` | Registrador, endereço ou valor imediato, conforme codificação. |
| `illegal_instruction` (opcional) | Sinaliza opcode não implementado. |

### 4. Registradores A e B

**Função:** mantêm operandos da ULA; A também pode ser o acumulador principal.

**Características:** 8 bits cada. O conjunto mínimo pode começar com A e B; outros registradores só devem ser acrescentados se a ISA exigir.

| Entradas | O que fazem |
|---|---|
| `clk`, `reset` | Sincronizam e inicializam os registradores. |
| `load_a`, `load_b` | Habilitam a captura de um valor. |
| `write_data[7:0]` | Valor vindo da memória, imediato ou resultado da ULA. |

| Saídas | O que fazem |
|---|---|
| `a_value[7:0]`, `b_value[7:0]` | Alimentam a ULA e, conforme a ISA, o caminho de escrita. |

### 5. Unidade lógica e aritmética (ULA) e flags

**Função:** calcula operações aritméticas/lógicas e atualiza condições usadas por desvios.

**Características mínimas sugeridas:** soma, subtração e comparação por flags. Z (zero) e C (carry/borrow, com convenção documentada) bastam para um primeiro programa; N e V podem ser adicionadas se forem usadas pela ISA. Definir se flags mudam em todas as operações ou apenas nas instruções indicadas.

| Entradas | O que fazem |
|---|---|
| `a_value[7:0]`, `b_value[7:0]` | Operandos. |
| `alu_op` | Seleciona soma, subtração ou outra operação implementada. |
| `clk` (se flags registradas) | Registra o resultado/flags na borda ativa. |
| `flags_write` | Habilita atualização das flags. |

| Saídas | O que fazem |
|---|---|
| `result[7:0]` | Resultado da operação. |
| `zero`, `carry`, `negative`, `overflow` | Condições de estado; implementar apenas as flags definidas pela ISA. |

### 6. Stack pointer (SP)

**Função:** aponta para a pilha usada em chamadas e retornos, caso `CALL`/`RET` façam parte da ISA.

**Características:** 8 bits para endereçamento; a pilha fica em uma região reservada da RAM. Definir direção de crescimento, momento de incremento/decremento e política de overflow/underflow.

| Entradas | O que fazem |
|---|---|
| `clk`, `reset` | Sincronizam e inicializam o ponteiro. |
| `load`, `load_value[7:0]` | Carregam valor inicial ou valor restaurado. |
| `increment`, `decrement` | Avançam/recuam conforme a convenção escolhida. |

| Saídas | O que fazem |
|---|---|
| `sp_value[7:0]` | Endereço atual da pilha para acesso à RAM. |

**Redução de escopo:** se o primeiro programa não usar sub-rotinas, pode-se adiar `CALL`/`RET` e o SP. Porém, o retorno da aplicação ao monitor ainda precisa de uma estratégia definida, como um endereço de retorno fixo ou instrução de encerramento tratada pelo kernel.

### 7. Unidade de controle / sequenciador

**Função:** implementa busca, decodificação e execução, emitindo habilitações e operações para os demais blocos.

**Características:** FSM síncrona de estados nomeados ou microsequenciador; uma FSM pequena é a opção mais direta para esta CPU. O controlador precisa respeitar a latência real da memória da FPGA.

| Entradas | O que fazem |
|---|---|
| `clk`, `reset` | Avançam/reiniciam a FSM. |
| `opcode`, `operand` | Identificam a operação e seus argumentos. |
| `flags` | Permitem decidir desvios condicionais. |
| `mem_ready`, `halted` (se usados) | Esperam conclusão de memória ou parada. |

| Saídas | O que fazem |
|---|---|
| `pc_load`, `pc_increment` | Controlam avanço e desvios do PC. |
| `ir_load` | Captura instrução. |
| `reg_load`, `alu_op`, `flags_write` | Controlam datapath e ULA. |
| `mem_read`, `mem_write`, `mem_addr`, `mem_wdata` | Fazem acessos a memória/E/S. |
| `state_debug` (opcional) | Expõe o estado para LEDs ou simulação. |

## Memória e interconexão

### 8. ROM de boot

**Função:** fornece a primeira instrução após reset e contém o bootloader. Em FPGA, pode ser uma Block RAM inicializada com um arquivo de imagem durante síntese/configuração.

| Entradas | O que fazem |
|---|---|
| `clk` (se ROM síncrona) | Sincroniza a leitura. |
| `addr[7:0]` ou endereço local | Seleciona byte da ROM. |
| `enable` | Habilita a leitura. |

| Saídas | O que fazem |
|---|---|
| `data[7:0]` | Byte do bootloader ou da imagem de programa. |
| `valid` (opcional) | Indica que a leitura terminou. |

**Decisão necessária:** definir base, tamanho, formato de inicialização e como o bootloader distingue seu código da imagem da aplicação. A imagem serial não é necessária para o piso; o bootloader pode copiar uma aplicação fixa da ROM para RAM.

### 9. RAM

**Função:** guarda o monitor/kernel, a aplicação carregada e os dados temporários.

**Características:** meta arquitetural de 256 × 8. A FPGA pode implementar isso em Block RAM ou LUT RAM; a quantidade física disponível depende do kit. Com endereço de 8 bits, o espaço total endereçável é 256 bytes antes de reservar endereços para ROM e E/S.

| Entradas | O que fazem |
|---|---|
| `clk` | Sincroniza escrita e, conforme o bloco FPGA, leitura. |
| `addr[7:0]` | Seleciona posição. |
| `write_data[7:0]` | Byte a armazenar. |
| `write_enable` | Habilita escrita. |
| `chip_enable` | Seleciona a RAM para acesso. |

| Saídas | O que fazem |
|---|---|
| `read_data[7:0]` | Byte lido. |
| `ready` (opcional) | Sinaliza dado válido se a leitura tiver latência explícita. |

### 10. Decodificador de endereços / controlador de barramento

**Função:** direciona cada transação para ROM, RAM ou registradores de E/S; evita respostas conflitantes.

| Entradas | O que fazem |
|---|---|
| `addr`, `read`, `write`, `wdata` | Descrevem o acesso solicitado pela CPU. |
| `rom_data`, `ram_data`, `io_data` | Dados retornados pelos destinos. |
| `rom_ready`, `ram_ready`, `io_ready` (se houver) | Estado de conclusão de cada destino. |

| Saídas | O que fazem |
|---|---|
| `rom_select`, `ram_select`, `io_select` | Selecionam no máximo um alvo por acesso. |
| `target_read`, `target_write`, `target_addr`, `target_wdata` | Encaminham controle, endereço e dados. |
| `cpu_rdata`, `cpu_ready` | Retornam dado e conclusão à CPU. |

## Entrada e saída serial

### 11. UART

**Função:** converte bytes paralelos internos em bits seriais TX e recebe bits seriais RX. Permite digitar comandos em um terminal no computador conectado por USB-UART.

**Características a definir:** baud rate (por exemplo, 9600 ou 115200 bit/s), número de bits de dados, paridade e stop bits. O formato comum é 8-N-1. A UART deve usar clock enable/contadores derivados do clock principal, não um clock arbitrário novo. A escolha do baud rate depende da frequência do kit e da precisão de divisão possível.

| Entradas | O que fazem |
|---|---|
| `clk`, `reset` | Sincronizam/reiniciam os transmissores e receptores. |
| `rx` | Pino serial de recepção; entrada assíncrona, deve passar por sincronizador. |
| `tx_data[7:0]` | Byte que a CPU/periférico deseja transmitir. |
| `tx_valid` | Solicita transmissão do byte. |
| `rx_ready` | Indica que o software/periférico pode aceitar o próximo byte. |

| Saídas | O que fazem |
|---|---|
| `tx` | Pino serial de transmissão ao adaptador USB-UART. |
| `rx_data[7:0]` | Byte recebido e decodificado. |
| `rx_valid` | Indica que `rx_data` contém um byte novo. |
| `tx_ready` | Indica que a UART pode aceitar um byte para transmissão. |
| `framing_error` (opcional) | Sinaliza quadro serial inválido. |

**Conexão externa:** cruzar TX da FPGA com RX do adaptador e RX da FPGA com TX do adaptador; compartilhar GND. Conferir a tensão lógica do kit e do adaptador. Pinos UART TTL/CMOS não são RS-232 e não devem ser ligados diretamente a uma porta RS-232. Muitos kits oferecem USB-UART integrado, caso em que não é necessária placa de expansão para a serial.

### 12. Registradores de E/S e monitor

**Função do hardware:** expor os bytes UART como registradores acessíveis pelo barramento da CPU. A lógica de monitor/console é software executado pela CPU; não é um bloco de hardware separado.

Uma interface mapeada em memória pode ter:

| Registrador | Acesso | Comportamento |
|---|---|---|
| `UART_DATA` | leitura/escrita | Leitura obtém byte recebido; escrita transmite byte. Definir comportamento se não houver byte ou transmissor livre. |
| `UART_STATUS` | leitura | Bits indicam `rx_valid`, `tx_ready` e erros. |
| `GPIO_IN` (opcional) | leitura | Amostra botões/chaves sincronizados. |
| `GPIO_OUT` (opcional) | escrita | Atualiza LEDs ou display simples. |

O mapa de endereços deve reservar posições para esses registradores. Evitar que uma leitura de UART bloqueie indefinidamente a CPU: o software pode consultar `UART_STATUS` em polling no projeto mínimo.

### 13. GPIO, botões e LEDs (opcional, recomendado para depuração)

**Função:** oferece uma entrada/saída física simples e indicadores durante boot e execução.

| Entradas | O que fazem |
|---|---|
| `clk`, `reset` | Sincronizam/resetam a interface. |
| `buttons`, `switches` | Pinos externos, após sincronização e debounce. |
| `gpio_write`, `gpio_wdata` | Atualizam saídas por escrita da CPU. |

| Saídas | O que fazem |
|---|---|
| `gpio_rdata` | Valor de botões/chaves lido pela CPU. |
| `leds` | Exibe valor, status de boot ou estado de depuração. |
| `display_segments` (opcional) | Controla display de sete segmentos, se disponível. |

## Clock e reset

### 14. Clock e habilitação lenta

**Função:** o oscilador da placa fornece o clock de referência. Um clock enable lento permite que a CPU avance em passos visíveis para demonstração e depuração.

| Entradas | O que fazem |
|---|---|
| `clk_in` | Clock do oscilador do kit; frequência depende do modelo. |
| `reset` | Inicializa o divisor/gerador de enable. |
| `enable_rate` (opcional) | Seleciona passo único ou velocidade de execução. |

| Saídas | O que fazem |
|---|---|
| `cpu_ce` | Pulso de habilitação síncrono para avançar a CPU; não é um clock derivado. |
| `heartbeat` (opcional) | Pisca LED para indicar vida do sistema. |

Para o primeiro protótipo, manter toda lógica no clock principal e usar `cpu_ce` como enable dos registradores da CPU. Se o kit tiver botões, não usá-los diretamente como clock.

### 15. Reset e sincronização de entradas

**Função:** transformar reset físico e entradas assíncronas em sinais seguros para lógica síncrona.

| Entradas | O que fazem |
|---|---|
| `reset_pin` | Reset físico, polaridade definida pela placa. |
| `clk` | Clock para sincronização/liberação controlada. |
| `uart_rx`, botões/chaves | Sinais externos assíncronos que precisam de sincronizadores; botões exigem debounce. |

| Saídas | O que fazem |
|---|---|
| `reset_sync` | Reset com polaridade/temporização apropriada aos módulos. |
| sinais sincronizados | Cópias estáveis de entradas externas para o domínio de clock da CPU. |

## Top-level e placa de expansão

### 16. Módulo top-level FPGA

**Função:** conecta os módulos RTL e associa sinais lógicos aos pinos físicos definidos no arquivo de restrições da ferramenta FPGA.

**Entradas físicas típicas:** clock, reset, UART RX, botões e chaves. **Saídas físicas típicas:** UART TX, LEDs e segmentos do display. A lista concreta depende do kit.

O arquivo de pinos/restrições deve declarar pinos e padrões elétricos compatíveis com o kit. Não escolher pinos nem tensão por suposição: consultar o manual e o esquema da placa.

### 17. Placa de expansão (somente se o kit não tiver os recursos necessários)

Para manter o prazo de dois meses, a expansão deve ser simples e passiva sempre que possível:

- conector compatível com o cabeçalho do kit;
- conector UART ou USB-UART, se o kit não trouxer USB-UART;
- LEDs com resistores limitadores e botões com pull-up/pull-down, se não houver GPIO conveniente;
- conectores identificados para GND, alimentação e sinais;
- conversão de nível apenas quando exigida pelas tensões documentadas da FPGA e do periférico.

Evitar colocar reguladores, memória externa, teclado matricial ou circuito de vídeo na primeira revisão, a menos que sejam indispensáveis e já estejam planejados. Confirmar se a PCB é exigida para expansão mesmo quando o kit já contém os periféricos; o enunciado pede que usuários de FPGA projetem expansão com o que o kit não traz.

## Divisão entre hardware e software

| Item | Implementação |
|---|---|
| PC, IR, registradores, ULA, flags, SP e unidade de controle | Hardware HDL na FPGA. |
| ROM, RAM, decodificação e registradores de periféricos | Hardware HDL/recursos de memória da FPGA. |
| UART transmissor/receptor | Hardware HDL; pode ser IP de biblioteca se entendido e citado. |
| Bootloader | Software próprio da CPU, armazenado na ROM inicializada. |
| Kernel/monitor serial | Software próprio executado pela CPU. |
| Programa-vitrine | Aplicação escrita para a ISA definida. |
| Assembler/imagem de memória | Ferramenta no computador de desenvolvimento. |
| Terminal serial | Aplicação no computador, usada como console durante a demonstração. |

## Ordem de implementação recomendada

1. Identificar kit, ferramenta HDL, frequência de clock, pinos e níveis elétricos.
2. Implementar CPU mínima e memória; definir ISA e testar reset, busca, salto, leitura/escrita, ALU e parada em simulação.
3. Inicializar ROM com bootloader curto; copiar aplicação para RAM e executar.
4. Implementar UART e testar eco serial antes de ligar a UART à CPU.
5. Mapear UART em endereços de E/S; fazer o monitor imprimir prompt e ler comandos simples.
6. Executar a aplicação interativa e demonstrar a volta ao monitor.
7. Projetar a expansão mínima necessária, validar restrições/pinos e documentar a reprodução.

## Informações a preencher ao escolher o kit

- Fabricante e modelo exatos da placa FPGA.
- Linguagem e versão da ferramenta de síntese/programação.
- Frequência do clock e tensão lógica dos pinos.
- Memória interna disponível e configuração de inicialização de ROM/Block RAM.
- Existência de USB-UART integrado; pinos RX/TX e baud rate suportado.
- LEDs, displays, botões, chaves e conectores já disponíveis.
- Conector de expansão, pinout e capacidade de corrente.
- Componentes que a placa de expansão ainda precisará.
