# Computador no kit RZ-EasyFPGA A2.2 — autoteste, música, piano e painel frontal

A CPU v2 (a mesma de `hw/v2`, **sem nenhuma alteração**) ligada aos pinos desta placa. A ROM (`rom_image_pkg.vhd`, gerada por `sw/tools/gen_bringup_cpu.py`) tem um programa que:

1. roda o **autoteste da CPU** (marcadores 1 a 10 nos LEDs da placa, em menos de 1 ms);
2. se passar: acende os 4 LEDs juntos, **toca "Jingle Bells"** no buzzer (as notas são geradas pela CPU, por contagem de ciclos), acende os 4 LEDs de novo e vira um **piano**;
3. no piano, **S1, S2, S3, S4** tocam dó, mi, sol, dó agudo enquanto apertadas. **S1 + S4 juntas executam `HLT`**.
4. se algum teste falhar: zumbido grave contínuo, e os LEDs mostram o último teste que passou.

Estado: simulado (`./run_sim.sh`: passou) e compilado no Quartus (707 elementos lógicos, 29 pinos, folga de 4,8 ns a 50 MHz). **Os pinos do painel nunca foram testados numa placa.**

## Ligação do painel frontal

Monte tudo com a **placa desligada** (sem o cabo azul). Os números abaixo são os **impressos na placa** ao lado de cada pino dos conectores **P1** (o comprido, à direita do chip) e **P2** (o comprido, à esquerda do chip).

### LEDs (13): pino do conector → resistor de 330 Ω → LED → GND

O LED vai com o **terminal comprido (ânodo) no lado do resistor** e o terminal curto (cátodo) no GND. Use LEDs **vermelhos, amarelos, verdes ou laranja** (azul e branco quase não acendem a 3,3 V).

| Função | Pino (impresso) | Conector |
|---|---|---|
| Barramento de dados bit 7 (D7) | **138** | P1 |
| D6 | **141** | P1 |
| D5 | **142** | P1 |
| D4 | **143** | P1 |
| D3 | **144** | P1 |
| D2 | **1** | P1 |
| D1 | **2** | P1 |
| D0 | **3** | P1 |
| Estado da FSM, bit 3 | **7** | P1 |
| Estado da FSM, bit 2 | **10** | P1 |
| Estado da FSM, bit 1 | **11** | P1 |
| Estado da FSM, bit 0 | **83** | P2 |
| **HALT** | **111** | P1 |

Esses LEDs mostram, em binário, o barramento de dados e o número do estado (0 = S_MAR, 1 = S_RD, 2 = S_LD, 3 = S_DEC, 4 = S_EXEC, 5 a 10 = S_X1 a S_X6, 11 = S_HALT). **Em execução livre** o barramento troca milhões de vezes por segundo, então os LEDs parecem acesos com brilho fraco e variável: é normal. O **passo a passo** é onde eles fazem sentido.

**Os LEDs de estado e os de dados mostram momentos diferentes:** os de **estado** mostram o **próximo** ciclo a executar; os de **dados** mostram o barramento do ciclo que **acabou de executar** (o do estado anterior ao mostrado). Isso é assim porque, no passo a passo, a unidade de controle só liga as suas saídas durante o único ciclo de 20 ns em que o STEP a libera; o barramento ao vivo valeria 0 o resto do tempo. O painel guarda o último valor, e ele fica parado entre os apertos.

### Botões e fio de modo: um terminal no pino, o outro no GND

Não precisam de resistor: a FPGA liga um pull-up interno (testado no relatório do Quartus).

| Função | Pino (impresso) | Conector | Como ligar |
|---|---|---|---|
| **STEP** | **76** | P2 | botão entre o pino e o GND |
| **RESET externo** | **77** | P2 | botão entre o pino e o GND |
| **PASSO A PASSO** | **80** | P2 | **solto** = a CPU roda livre; **fio do pino ao GND** = passo a passo |

O botão RESET da própria placa continua funcionando, e o externo faz o mesmo (qualquer um reinicia a CPU).

O GND fica nos pinos marcados **GND** dos conectores (no P2 e no P1, junto aos pinos 3V3 e 5V, nas pontas).

### Cuidados

- **Nunca ligue nenhum desses pinos ao 5 V.** Todos são 3,3 V.
- Os pinos de P1 (138, 141 a 144, 1, 2, 3, 7, 10, 11) são os do **conector de LCD** da placa. **Deixe o conector de LCD vazio**: se houver um display plugado, ele também receberia esses sinais.
- Os pinos 76, 77, 80 e 83 do P2 são também entradas da memória SDRAM. Como a SDRAM não recebe clock nem comandos neste projeto, ela fica parada e não interfere. Isso foi deduzido do esquemático, e não verificado na placa.
- Se um LED do painel acender **ao contrário** (aceso quando deveria estar apagado), o seu circuito é com o LED entre 3,3 V e o pino: mude `PANEL_ACTIVE_LOW` para `true` no topo e recompile.

## Como gravar e testar

Gravação pelo JTAG (só na RAM da FPGA; ao desligar a placa, some):

```bash
export PATH=$HOME/altera_lite/25.1std/quartus/bin:$PATH      # só vale neste terminal; sem isso: "quartus_pgm: command not found"
cd hw/kit
quartus_pgm -c "USB-Blaster" -m jtag -o "p;output_files/after_clock_kit.sof"
```

(Para não repetir o `export` em todo terminal novo, acrescente essa mesma linha ao final de `~/.bashrc`.)

(Para recompilar: `quartus_sh --flow compile after_clock_kit`. Para simular: `./run_sim.sh`, uns 2 minutos.)

### Roteiro de teste, em ordem

1. **Execução livre** (fio do pino 80 solto): a música toca e os LEDs da placa contam as notas. Os LEDs do painel piscam rápido, fracos. O LED **HALT** fica apagado.
2. **S1 + S4 juntas** (depois do "pronto para tocar"): o LED **HALT acende** e o buzzer silencia. O **RESET** (da placa ou o externo) reinicia, e a música toca de novo.
3. **Passo a passo:** ligue o **fio do pino 80 ao GND**, depois aperte o **RESET** (externo). A CPU congela no estado 0. A cada aperto do **STEP** os LEDs de estado avançam: **0000 → 0001 → 0010 → 0011 → 0100…**. O barramento de dados (guardado entre os apertos) fica em **00000000** nos dois primeiros apertos (S_MAR e S_RD não usam o barramento), e no **terceiro aperto** (o ciclo S_LD acabou de ser executado, e os LEDs de estado mostram 0011) ele passa a **01000000** (0x40, o opcode de `LDI A`, a primeira instrução do autoteste) e **fica assim até o aperto seguinte**. Para voltar a rodar, solte o fio.

### O que cada falha significa

| Visto | Provável causa |
|---|---|
| um LED do painel nunca acende | pino errado nesta placa, LED ao contrário, ou resistor/fio solto: troque o fio de lugar para localizar |
| dois LEDs do painel acendem sempre juntos | os fios estão em pinos vizinhos trocados ou em curto |
| o STEP não faz nada | o fio do pino 80 não está no GND (a CPU está rodando), ou o botão está no pino errado |
| o STEP avança vários estados por aperto | o botão tem repique maior que 10 ms (improvável) |
| o buzzer soa baixinho e contínuo | alguma coisa está segurando o pino 110 em nível baixo |
