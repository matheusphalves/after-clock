# Montagem do hardware

<div class="grid cards" markdown>

-   :material-map: __Roteiro__

    ---

    Os marcos do projeto, do bring-up à mostra.

    [:octicons-arrow-right-24: Roteiro](roteiro.md)

-   :material-download-box: __Implementação na FPGA__

    ---

    Compilar, gravar por JTAG e por AS/flash.

    [:octicons-arrow-right-24: Implementação na FPGA](fpga.md)

-   :material-source-branch: __Contribuição__

    ---

    Como colaborar com o repositório.

    [:octicons-arrow-right-24: Contribuição](contribuicao.md)

</div>

O hardware principal usa a placa Cyclone IV E `EP4CE6E22C8N`/RZ-EasyFPGA A2.2, com o projeto e a pinagem em `hw/after_clock_hw_top.qsf`. O painel frontal tem projeto KiCad em `hw/pcb/after_clock_panel`.

## Regras de segurança

- Desligue a placa antes de montar ou remover fios.
- Use somente níveis de 3,3 V; não aplique 5 V aos pinos da FPGA.
- Deixe o conector LCD vazio quando os sinais do painel usam esses pinos.
- Mantenha pinos não usados como `AS INPUT TRI-STATED`, configuração já presente nos projetos Quartus.
- Não trate a pinagem do arquivo como prova de funcionamento físico: ela foi aceita pelo fitter, mas vários sinais de expansão ainda precisam ser validados na bancada.

## Painel

O kit reserva saídas para os oito bits de `panel_data`, quatro bits de `panel_state` e `panel_halt`. Os sinais `STEP`, reset externo e modo de execução usam entradas com pull-up no projeto do kit. Consulte `hw/kit/LEIAME.md` e `notes/pinagem-placa.md` antes de ligar LEDs ou botões.

Use resistor em série com cada LED e confira a polaridade: os LEDs da placa principal são ativos em nível baixo conforme `LED_ACTIVE_LOW`.

## Ordem recomendada

1. Rode `hw/bringup/run_sim.sh` e o projeto de bring-up.
2. Sintetize e programe o kit com o autoteste.
3. Teste reset, clock, UART e LEDs.
4. Só então monte o painel frontal e conecte a UART/GPIO conforme o esquema.

## Expansão atual do KiCad

O projeto da placa está em:

```text
hw/pcb/after_clock_panel/
```

Visualização 3D do painel:

![Render 3D da placa de expansão After Clock: 13 LEDs em cima, D-pad A/W/S/D e botões K/L embaixo, controles STEP/RESET/RUN e conector do speaker](../assets/prototipo-pcb.png)

A placa contém o painel de 13 LEDs, soquetes fêmea P1/P2, STEP, RESET e RUN/STEP. Os 13 LEDs mostram, em binário,
o barramento de dados (8 LEDs), o estado da FSM (4 LEDs) e o sinal de HALT (1 LED): são a "janela" pela qual se
observa o ciclo de máquina no modo passo a passo. A revisão atual também reserva seis botões em um arranjo de
controle, para uma futura entrada de jogo:

| Botão | Contato P2 | Pino FPGA | Net |
|---|---:|---:|---|
| A | 11 | 73 | `KEY_A` |
| W | 12 | 72 | `KEY_W` |
| S | 13 | 71 | `KEY_S` |
| D | 16 | 68 | `KEY_D` |
| K | 14 | 70 | `KEY_K` |
| L | 15 | 69 | `KEY_L` |

Esses seis sinais estão apenas preparados na placa. O top-level VHDL atual ainda não possui essas entradas.
A implementação futura deverá desabilitar qualquer uso conflitante da SDRAM e adicionar os sinais ao top-level e ao
`.qsf`.

O conector `J3` reserva três vias para um módulo de speaker:

```text
SPK_BEEP → P1-3 / FPGA 110
SPK_3V3  → alimentação do módulo
GND      → retorno
```

Não ligue um speaker passivo diretamente ao pino da FPGA. Use um transistor, buzzer ativo ou módulo amplificador.
A placa KiCad ainda é uma prévia mecânica: faltam trilhas, DRC, medida final da distância P1/P2 e Gerbers.

