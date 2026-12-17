# Arquitetura do computador

<div class="grid cards" markdown>

-   :material-sitemap: __Barramento__

    ---

    Fontes do DBUS, seleção por ciclo e o painel.

    [:octicons-arrow-right-24: Barramento do sistema](barramento.md)

-   :material-memory: __Memória__

    ---

    Mapa de ROM, RAM, VRAM e E/S, e a decodificação de endereços.

    [:octicons-arrow-right-24: Organização da memória](memoria.md)

-   :material-cpu-64-bit: __CPU__

    ---

    Registradores visíveis, a FSM de controle e os limites atuais.

    [:octicons-arrow-right-24: Arquitetura da CPU](cpu.md)

</div>

Antes dos detalhes, a ideia central em uma frase: a CPU repete, para sempre, o mesmo ciclo de **buscar** uma
instrução na memória, **decodificar** o que ela pede e **executar**. Tudo o mais existe para servir esse ciclo.

Dois caminhos percorrem a máquina e vale a pena separá-los na cabeça:

- o **caminho de endereço** responde "qual posição da memória vou acessar?";
- o **caminho de dados** responde "qual byte está indo ou voltando?".

A CPU v2 e os periféricos compartilham um sistema síncrono de 50 MHz. O desenho abaixo mostra os dois caminhos
juntos. Dentro da FPGA não há barramento elétrico *three-state*: em vez de vários blocos disputarem um fio, um
multiplexador escolhe, a cada ciclo, quem fala.

## Caminho de endereçamento

![Diagrama da arquitetura v2: endereçamento, dados e ciclo de busca](../assets/arquitetura-caminhos.svg)

O `MAR` é o último registrador do caminho. Ele mantém o endereço estável para que o decodificador escolha ROM,
RAM, VRAM ou E/S. O `MAR` não guarda o dado lido: ele guarda apenas o endereço.

### O que pode alimentar o multiplexador

- `PC`: busca a próxima instrução;
- `HL`: acessos indiretos, como `LDA (HL)`;
- `SP`: operações de pilha;
- imediato de 16 bits do `IR`: saltos, chamadas e endereços absolutos.

A unidade de controle escolhe uma dessas fontes por meio do `ADDR_SEL`. Depois, o `MAR` captura o resultado.

## Caminho de dados



O `DBUS` não é um fio que todos os blocos dirigem ao mesmo tempo. O `BUS_MUX` escolhe uma única fonte por ciclo.
As cargas (`load_a`, `load_b`, `load_opcode`, `pc_load` etc.) dizem qual registrador captura o byte na borda do
clock. O painel observa o valor do barramento; ele não participa da execução.

A ULA recebe `A` e `B`, calcula operações como `ADD`, `SUB`, `AND` ou `SHL`, e coloca o resultado de volta entre as
fontes possíveis do `DBUS`. As flags `Z`, `C`, `N` e `V` ficam no caminho de controle e influenciam os saltos
condicionais.

## Como os dois caminhos se encontram



Esse ciclo explica o primeiro ciclo após o reset:

1. `PC = 0x0000` entra no `ADDR_MUX`;
2. o resultado é capturado pelo `MAR`;
3. o decodificador seleciona a ROM;
4. a ROM devolve o byte da instrução pelo `DBUS` no ciclo seguinte;
5. o `IR` captura o opcode;
6. a FSM decide se deve buscar mais bytes ou executar.

A leitura é registrada. Por isso uma busca não é apenas “PC lê ROM”: ela passa por `MAR`, pedido de leitura, resposta
memorizada e captura no `IR`. Esse detalhe aparece no rastreio como `S_MAR → S_RD → S_LD`.

## Topo

`hw/v2/cpu_system_v2.vhd` instancia:

- datapath da CPU;
- unidade de controle e `step_control`;
- decodificador de endereços;
- ROM e RAM usadas pela montagem física;
- UART e GPIO;
- painel frontal;
- VRAM, vídeo, PS/2 e áudio como blocos opcionais do HDL, fora da montagem física planejada.

`hw/after_clock_hw_top.vhd` acrescenta a adaptação elétrica da placa: sincronização do reset, reset de energização de 16 ciclos, polaridade dos LEDs, entradas de teclas/chaves e conexão do painel frontal. O mesmo topo ainda possui portas para VGA, PS/2 e áudio porque esses blocos continuam implementados no HDL; essas portas não serão conectadas na montagem física planejada.

## Temporização

O clock é único. O reset interno é síncrono e ativo em nível alto. A ROM, a RAM e a E/S registram a leitura, deixando o dado disponível um ciclo após o pedido. A unidade de controle memoriza a origem do dado para selecionar a fonte correta no barramento seguinte.

O `step_control` congela as transições da unidade de controle por meio de `ce`; ele não interrompe o clock da FPGA. Em modo de instrução, libera ciclos até alcançar a fronteira da próxima instrução.
