# Arquitetura do computador

A CPU v2 e os periféricos compartilham um sistema síncrono de 50 MHz. O caminho de dados usa sinais internos e multiplexadores, não tristates dentro da FPGA.

```text
PC/HL/SP/imediato -> multiplexador de endereço -> MAR -> decodificador
                                      |                 |-> ROM
                                      |                 |-> RAM
                                      |                 |-> VRAM
                                      |                 `-> E/S
                                      `
ROM/RAM/VRAM/E/S -> barramento de dados -> A, B, IR, PC, ULA
                                           `-> painel frontal
```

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
