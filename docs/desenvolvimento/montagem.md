# Montagem do hardware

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
