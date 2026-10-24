# Componentes de hardware do computador FPGA

Este documento descreve os blocos necessários para o protótipo mínimo: uma CPU própria inspirada no SAP-1, boot a partir de ROM, execução de um programa na RAM e interação por terminal serial. A descrição é independente do fabricante do kit. Pinos, tensões, frequência de clock, periféricos já disponíveis e ferramenta HDL devem ser preenchidos após escolher a placa.

## Estado da implementação

Todos os blocos abaixo já existem em VHDL, com testbench. A v1 (8 bits) é o plano B; a v2 (16 bits) é a
arquitetura adotada (ver [`isa-v2.md`](isa-v2.md)). Rodar tudo: `hw/run_tests.sh`.

| Bloco (seção) | v1 (`hw/cpu`, `hw/memory`, `hw/io`) | v2 (`hw/v2`) | Situação |
|---|---|---|---|
| 1. CPU top-level | `cpu_system.vhd` | `cpu_system_v2.vhd` | pronto |
| MAR | `memory_address_register.vhd` | `cpu/memory_address_register16.vhd` | pronto |
| 2. PC | `program_counter.vhd` | `cpu/program_counter16.vhd` | pronto |
| 3. IR | `instruction_register.vhd` | `cpu/instruction_register3.vhd` | pronto |
| 4. Registradores A e B | `register_a.vhd`, `register_b.vhd` | os mesmos | pronto |
| 5. ULA e flags | `alu.vhd` | `cpu/alu_v2.vhd` (+ SHL, SHR) | pronto |
| 6. SP | — | `cpu/stack_pointer.vhd` | pronto (v2) |
| (novo) HL, mux de endereço | — | `cpu/register_hl.vhd`, `cpu/addr_mux.vhd` | pronto (v2) |
| 7. Unidade de controle | `control_unit.vhd` (+ `isa_pkg.vhd`) | `cpu/control_unit_v2.vhd` (+ `isa_v2_pkg.vhd`) | pronto |
| BUS_MUX | `bus_mux.vhd` (+ `bus_sel_pkg.vhd`) | `cpu/bus_mux_v2.vhd` (+ `bus_sel_v2_pkg.vhd`) | pronto |
| 8. ROM de boot | `rom_128x8.vhd` | `memory/rom_4kx8.vhd` (imagem em `rom_image_pkg.vhd`, gerada pelo montador) | pronto; conteúdo = autoteste |
| 9. RAM | `ram_256x8.vhd` | `memory/ram_8kx8.vhd` | pronto |
| (novo) RAM de vídeo | — | `memory/vram_2kx8.vhd` (dupla porta) | pronto (v2) |
| 10. Decodificador | `address_decoder.vhd` | `memory/address_decoder_v2.vhd` | pronto |
| 11. UART | `uart_tx.vhd`, `uart_rx.vhd` | os mesmos | pronto |
| 12–13. Registradores de E/S e GPIO | `io_peripherals.vhd` | `io/io_peripherals_v2.vhd` (+ PS/2, áudio, vídeo) | pronto |
| (novo) Teclado PS/2 | — | `io/ps2_rx.vhd` | pronto (v2) |
| (novo) Vídeo VGA de texto | — | `video/video_text.vhd`, `video/font_rom_8x8.vhd` | pronto (v2) |
| 14. Clock e habilitação | — | `cpu/step_control.vhd` (passo a passo por *clock-enable*) | pronto (v2) |
| 15. Reset e sincronização | — | `after_clock_hw_top.vhd` (reset de energização + sincronizador) | pronto |
| 16. Top-level FPGA | — | `after_clock_hw_top.vhd`, `.qsf`, `.sdc` | pronto, **faltam os pinos** |
| 17. Placa de expansão | — | — | **a fazer** (painel frontal e áudio) |

Bootloader, monitor e programa-vitrine são **software** e ainda não foram escritos; hoje a ROM guarda um autoteste
(`sw/selftest/selftest_v2.asm`). O montador está em `sw/tools/asm.py`.

### Componentes acrescentados na v2

- **Gerador de vídeo de texto** (`video_text`): 640×480 a 60 Hz, 40×30 caracteres de 16×16 pixels (fonte 8×8
  ampliada), clock de pixel de 25 MHz gerado por *clock-enable* (um único domínio de clock). Lê a porta B da VRAM
  e a fonte `font_rom_8x8`. Saídas: `hsync`, `vsync`, `rgb[2:0]` e `vblank`.
- **Receptor PS/2** (`ps2_rx`): sincroniza e filtra o clock do teclado, amostra na borda de descida, confere start,
  paridade ímpar e stop, e descarta quadros parciais por *timeout*. Entrega o scancode bruto.
- **Painel frontal** (`step_control`): chave RUN, modo por ciclo ou por instrução, botão com debounce. Congela a CPU
  pela entrada `ce` da unidade de controle, sem gatear o clock. Os LEDs mostram MAR (16 bits), DBUS (8 bits), estado da
  FSM e HALT.
- **Áudio**: registrador `AUDIO` de 8 bits ligado aos pinos `audio[7:0]`, para um DAC R-2R na placa de expansão.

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
- Endereço: 8 bits na v1 (`addr[7:0]`, 256 endereços) e **16 bits na v2** (`addr[15:0]`, 64 KB).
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
| `mar_in[7:0]` | Endereço selecionado pelo datapath para carregar o MAR, vindo de PC, operando/endereço efetivo, SP ou outra fonte definida. |
| `mar_load` | Habilita a captura de `mar_in` pelo MAR. |

| Saídas | O que fazem |
|---|---|
| `mem_addr[7:0]` | Endereço registrado no MAR e apresentado ao decodificador durante a leitura/escrita atual. |
| `mem_wdata[7:0]` | Dado que será escrito. |
| `mem_read` | Solicita uma leitura. |
| `mem_write` | Solicita uma escrita. |
| `halted` (opcional) | Indica execução da instrução de parada; útil para depuração. |

### Registrador de endereço de memória (MAR)

**Função:** guarda o endereço de uma operação de memória ou E/S e o mantém estável enquanto ela é executada. O MAR separa a seleção do endereço do ciclo de leitura/escrita.

**Características:** 8 bits, carregamento síncrono. A saída `mar_addr[7:0]` conecta-se diretamente à entrada `addr[7:0]` da RAM. O mesmo endereço pode ser observado pelo decodificador para selecionar ROM, RAM ou E/S; o decodificador controla os enables, mas não fica no caminho entre MAR e entrada de endereço da RAM. PC, operando da instrução, SP ou outro endereço efetivo podem ser fontes de `mar_in`; a unidade de controle seleciona uma delas e ativa `mar_load`. O MAR não decide qual fonte escolher nem decodifica o endereço.

| Entradas | O que fazem |
|---|---|
| `clk` | Sincroniza a captura do endereço. |
| `reset` / `clear` | Limpa o MAR para o valor definido no reset (proposta: `0x00`); o primeiro acesso válido ocorre após carregar um endereço. |
| `mar_load` | Quando ativo, captura `mar_in[7:0]` na borda ativa do clock. |
| `mar_in[7:0]` | Endereço selecionado pelo mux de endereços, vindo de PC, operando/endereço efetivo, SP ou outra fonte prevista na ISA. |

| Saídas | O que fazem |
|---|---|
| `mar_addr[7:0]` | Endereço mantido estável; conecta-se diretamente a `RAM.addr[7:0]` e também pode ser ramificado para as entradas de endereço do decodificador. |

**Sequência típica:** o controlador seleciona a fonte do endereço e ativa `mar_load`; no ciclo seguinte o MAR mantém o endereço, que chega diretamente a `RAM.addr[7:0]`. O decodificador usa uma ramificação desse endereço para habilitar o dispositivo correto. Para leitura síncrona, a RAM amostra o endereço na borda e o dado é consumido no ciclo seguinte (ou quando `ready` indicar conclusão). Para escrita, o endereço permanece no MAR enquanto os sinais de escrita e o dado são apresentados à RAM.

### 2. Contador de programa (PC)

**Função:** guarda o endereço da próxima instrução. No reset, recebe o endereço do vetor de boot.

**Características:** 8 bits; suporta incremento e carregamento de endereço para desvios, chamadas/retornos (se implementados) e inicialização. O PC não precisa avaliar por conta própria se um desvio condicional deve ocorrer: a unidade de controle examina o opcode e as flags e só solicita a carga quando a condição é verdadeira. O endereço exato do vetor depende do mapa escolhido.

| Entradas | O que fazem |
|---|---|
| `clk`, `reset` | Sincronizam e inicializam o contador. |
| `enable` | Permite atualizar o PC. |
| `pc_load` | Seleciona a carga de `load_value`; ativado pela unidade de controle para vetor de reset, desvio tomado, chamada ou retorno. |
| `load_value[7:0]` | Endereço de destino do desvio/chamada/retorno. No reset, o PC recebe o vetor de reset definido pela arquitetura. |
| `increment` | Avança para o próximo byte de instrução/dado conforme a ISA quando não há carga de destino. |

| Saídas | O que fazem |
|---|---|
| `pc_value[7:0]` | Endereço atual da sequência de instruções. |

**Decisão de controle:** se `pc_load` e `increment` forem solicitados no mesmo ciclo, `pc_load` deve ter prioridade. A unidade de controle gera `pc_load` apenas quando o desvio condicional é tomado; se a condição for falsa, o PC incrementa normalmente. A implementação também pode codificar essas escolhas em um único seletor, por exemplo `pc_next = target` ou `pc_next = pc + instruction_length`.

### 3. Registrador de instrução (IR) e decodificador

**Função:** retém a instrução buscada para a unidade de controle. Na ISA atual, cada instrução ocupa dois bytes: o IR mantém o opcode e o operando em registradores de 8 bits separados.

**Implementação em `hw/cpu/instruction_register.vhd`:** `opcode_reg` e `operand_reg` são registradores independentes, ambos com reset síncrono ativo alto para `0x00`. Cada um tem seu próprio enable de carga. O primeiro byte da memória é capturado com `load_opcode`; o segundo byte é capturado com `load_operand`. Se os dois enables estiverem ativos na mesma borda, ambos capturam o mesmo `instruction_data`. A unidade de controle deve ativar somente o enable correspondente ao byte válido.

| Entradas | O que fazem |
|---|---|
| `clk` | Capturas ocorrem na borda de subida. |
| `reset` | Reset síncrono ativo em nível alto; limpa opcode e operando para `0x00`. |
| `load_opcode` | Na borda de subida, captura `instruction_data[7:0]` como opcode. |
| `load_operand` | Na borda de subida, captura `instruction_data[7:0]` como operando. |
| `instruction_data[7:0]` | Byte retornado pela memória; primeiro contém o opcode, depois o operando. |

| Saídas | O que fazem |
|---|---|
| `opcode[7:0]` | Opcode retido, conectado à decodificação da unidade de controle. |
| `operand[7:0]` | Operando retido; pode ser imediato, endereço absoluto ou destino de salto. |

**Sequência de busca:** o PC aponta para o opcode; a FSM solicita leitura, espera o dado síncrono ficar válido e pulsa `load_opcode`; incrementa o PC; solicita a leitura seguinte, espera o dado e pulsa `load_operand`; incrementa novamente. Ao iniciar a execução, o PC aponta para o primeiro byte da próxima instrução. Não há decoder separado neste módulo: a unidade de controle decodifica `opcode` e usa `operand` quando necessário.

### 4. Registradores A e B

**Função:** mantêm operandos da ULA; A também é o acumulador principal e pode fornecer seu valor ao barramento interno. B é somente o segundo operando da ULA: nesta versão ele não dirige o barramento e não tem sinal `output_enable`.

**Características:** 8 bits cada. A possui habilitação de saída (`a_out_enable`), implementada como seleção de entrada no multiplexador do barramento, não como saída tri-state interna da FPGA. B não possui habilitação de saída. Ambos têm limpeza (`clear`) síncrona, associada ao reset da CPU; não há instrução de clear independente nesta versão. Outros registradores só devem ser acrescentados se a ISA exigir.

| Entradas | O que fazem |
|---|---|
| `clk` | Sincroniza as atualizações dos registradores. |
| `reset` / `clear` | Limpa A e B para zero de forma síncrona na borda ativa; o reset também inicializa os demais estados definidos da CPU. |
| `load_a`, `load_b` | Habilitam a captura de um valor na borda ativa do clock. |
| `a_in[7:0]` | Entrada de A; o datapath escolhe o barramento ou o resultado da ULA. |
| `b_in[7:0]` | Entrada de B, normalmente ligada ao barramento interno. |
| `a_out_enable` | Seleciona A como fonte do barramento interno. O controlador deve evitar selecionar outra fonte ao mesmo tempo. |

| Saídas | O que fazem |
|---|---|
| `a_value[7:0]` | Alimenta a entrada A da ULA e pode ser selecionado como fonte do barramento quando `a_out_enable` estiver ativo. |
| `b_value[7:0]` | Alimenta somente a entrada B da ULA; não é conectado como fonte do barramento nesta versão. |

**Caminho de dados:** `a_out_enable` controla a seleção de A no multiplexador do barramento. A saída combinacional `a_value` também pode alimentar diretamente a ULA, independentemente de estar selecionada no barramento. A saída `b_value` conecta-se à ULA, sem caminho de saída para o barramento. `load_a` pode selecionar como entrada de A o barramento ou o resultado da ULA; essa seleção deve ser especificada no datapath/controle.

### 5. Unidade lógica e aritmética (ULA) e flags

**Função:** calcula operações aritméticas/lógicas e atualiza condições usadas por desvios.

**Características implementadas no módulo `hw/cpu/alu.vhd`:** operações de 8 bits com resultado combinacional e flags registradas. SUB também serve como CMP: a unidade de controle atualiza as flags, mas não ativa `load_a` quando quiser apenas comparar. XOR com a flag Z também permite testar igualdade.

| `alu_op` | Operação | Uso típico |
|---|---|---|
| `000` | ADD: `A + B` | Soma; resultado pode ser carregado em A. |
| `001` | SUB/CMP: `A - B` | Subtração ou comparação por flags. |
| `010` | AND: `A and B` | Máscaras de bits. |
| `011` | OR: `A or B` | Combinação de bits. |
| `100` | XOR: `A xor B` | Comparação de igualdade via Z e manipulação de bits. |
| `101` | NOT_A: `not A` | Inversão de bits. |
| `110` | PASS_A: `A` | Encaminha A como resultado da ULA. |
| `111` | Reservado | Resultado zero; não usar na ISA inicial. |

**Flags:** Z indica resultado zero; N copia o bit 7 do resultado; C em ADD é o carry para fora do bit 7; em SUB, C=1 significa que não houve borrow (A maior ou igual a B como valores sem sinal); V indica overflow em complemento de dois. Nas operações lógicas, C e V são zero. As flags só mudam na borda de subida quando `flags_write='1'`; `clear='1'` limpa as flags e tem prioridade.

| Entradas | O que fazem |
|---|---|
| `a_value[7:0]`, `b_value[7:0]` | Operandos vindos dos registradores A e B. |
| `alu_op[2:0]` | Seleciona uma operação da tabela acima. |
| `clk` | Clock para atualização das flags. |
| `clear` | Limpa as flags sincronamente, ativo em nível alto. |
| `flags_write` | Atualiza as flags na borda ativa; se estiver inativo, elas mantêm o valor. |
| `alu_out_enable` | Seleciona o resultado como fonte do barramento interno. |

| Saídas | O que fazem |
|---|---|
| `result[7:0]` | Resultado combinacional da operação selecionada. |
| `bus_out[7:0]` | Resultado quando `alu_out_enable` está ativo; zero quando desativado. É seleção lógica de barramento, não tri-state. |
| `flag_zero`, `flag_carry`, `flag_negative`, `flag_overflow` | Flags registradas para desvios condicionais e decisões do controlador. |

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

**Características:** meta arquitetural de 256 × 8. A FPGA pode implementar isso em Block RAM ou LUT RAM; a quantidade física disponível depende do kit. Com endereço de 8 bits, o espaço total endereçável é 256 bytes antes de reservar endereços para ROM e E/S. Para esta arquitetura, usar uma interface síncrona: endereço e controles são amostrados na borda do clock, e `read_data` fica válido no ciclo seguinte à leitura aceita. A unidade de controle deve incluir o estado/espera necessário antes de consumir o dado. Escrita ocorre na borda ativa quando `chip_enable` e `write_enable` estiverem ativos.

| Entradas | O que fazem |
|---|---|
| `clk` | Amostra requisições e sincroniza leitura/escrita. |
| `addr[7:0]` | Seleciona posição; conectado diretamente a `MAR.mar_addr[7:0]`. |
| `write_data[7:0]` | Byte a armazenar. |
| `write_enable` | Distingue escrita de leitura; ativo significa escrita na borda ativa. |
| `chip_enable` | Seleciona a RAM e aceita a operação; inativo mantém a RAM sem nova operação. |

| Saídas | O que fazem |
|---|---|
| `read_data[7:0]` | Byte do endereço solicitado, válido a partir do ciclo seguinte à leitura aceita. Durante escrita ou sem leitura válida, seu conteúdo não deve ser usado pela CPU. |
| `ready` (opcional) | Se a interface expuser este sinal, indica que a leitura foi concluída e `read_data` pode ser consumido. Para uma RAM fixa de um ciclo, pode ser substituído por um estado de espera fixo na unidade de controle. |

**Sequência de leitura:** a CPU coloca o endereço desejado no MAR; o controlador ativa `chip_enable` com `write_enable=0`; a RAM amostra o endereço na borda do clock; no ciclo seguinte a CPU consome `read_data` (ou espera `ready`). **Sequência de escrita:** MAR mantém o endereço, a CPU/controlador coloca o byte em `write_data` e ativa `chip_enable` e `write_enable`; a RAM grava na borda ativa. A implementação final deve manter esse comportamento compatível com o tipo de memória inferido pela ferramenta FPGA.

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
