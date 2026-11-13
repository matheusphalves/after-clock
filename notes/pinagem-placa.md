# Pinagem da placa — RZ-EasyFPGA A2.2 (OMDAZZ), EP4CE6E22C8N

> Levantada em 05/11/2026 a partir de: (1) o **esquemático do fabricante** (`Diagrama_Esquematico_RZ-EasyFPGA.pdf`, do repositório público `dualvim/KitEasyFPGA_EP4CE6`), (2) a **serigrafia das fotos da sua placa** e (3) a tabela de pinos e os `.qsf` de dois repositórios de terceiros (`dualvim/KitEasyFPGA_EP4CE6`, `fsmiamoto/EasyFPGA-VGA`).
> O Quartus aceitou os pinos e o fitter os colocou exatamente onde pedido (conferido no arquivo `.pin`). **Nada disso foi testado ainda na placa.** A coluna “Confiança” diz o que ainda precisa de confirmação física.

## Pinos aplicados em `hw/after_clock_hw_top.qsf`

| Sinal do topo | Pino | Recurso | Polaridade (lida do esquemático) | Confiança |
|---|---|---|---|---|
| `clk` | 23 | oscilador de 50 MHz | — | alta (3 fontes) |
| `reset_n` | 25 | tecla RESET | **ativa em 0** (pull-up de 10k, botão ao GND) | alta |
| `uart_tx` | 114 | MAX3232 T1IN → DB9 pino 2 | nível lógico normal (TTL 3,3 V) | alta |
| `uart_rx` | 115 | MAX3232 R1OUT ← DB9 pino 3 | idem | alta |
| `key_n[0..3]` | 88, 89, 90, 91 | teclas S1 a S4 | **ativas em 0** | alta |
| `led[0..3]` | 87, 86, 85, 84 | LED1 a LED4 | **acendem com 0** (ânodo em 3,3 V) | polaridade alta; ordem alta pelo traçado do esquemático (ver abaixo), a confirmar na placa |
| `vga_hs`, `vga_vs` | 101, 103 | VGA | normal | alta (fase 2) |
| `vga_r`, `vga_g`, `vga_b` | 106, 105, 104 | VGA, 1 bit por cor (resistor de 1k) | normal | alta (fase 2) |
| `ps2_clk`, `ps2_data` | 119, 120 | PS/2 | coletor aberto com pull-up | média: origem do pull-up (3,3 V ou 5 V) a confirmar (fase 2) |

Também confirmados, ainda sem uso no projeto: buzzer `BEEP` = 110 (passa por um transistor 8550), receptor IR = 100, I2C do LM75 = 98/99, I2C da EEPROM = 112/113.

## O que o esquemático mudou em relação ao que eu tinha assumido

| Antes (suposição minha) | Agora (esquemático) | Efeito |
|---|---|---|
| LEDs acendem com 1 (`LED_ACTIVE_LOW = false`) | **acendem com 0** | `LED_ACTIVE_LOW` passou a `true`; o `tb_top` agora confere os LEDs apagados no reset |
| Chaves DIP são 4 entradas separadas das teclas | **no esquemático** as 4 DIP usam os mesmos 4 pinos das teclas (rede KEY1 a KEY4, pull-up de 10k, chave ao GND). O repositório `dualvim`, que testou a placa, também anota que os pinos do `ckey` são os mesmos dos botões | **a sua placa é outra revisão** (ver a seção abaixo), então isso **não está provado para ela**. A porta `dip[3:0]` do topo continua sem pino |
| pode ser preciso cabo ou adaptador null-modem | no DB9 o MAX3232 **transmite no pino 2 e recebe no pino 3**, como um modem (DCE) | use cabo **direto** (reto) com o adaptador USB–RS232, não null-modem |
| o pino 101 era um I/O comum | é o `nCEO`, pino de configuração que o Quartus reserva | foi preciso `CYCLONEII_RESERVE_NCEO_AFTER_CONFIGURATION "USE AS REGULAR IO"` (o projeto do `EasyFPGA-VGA` faz o mesmo); sem isso o fitter falha com “multiple pins at Pin_101” |
| pino não usado fica inofensivo | o padrão do Quartus é **saída em nível baixo**, e a placa liga muitos pinos a SDRAM, display, LCD e IR | `RESERVE_ALL_UNUSED_PINS "AS INPUT TRI-STATED"` |

## Ordem dos LEDs: lida no esquemático

No desenho, os fios entre os diodos e os resistores se cruzam. Traçando o fio de cada diodo (esquemático ampliado):

| Diodo (serigrafia) | resistor | rede | pino |
|---|---|---|---|
| 1 (`LED1`) | R30 | `LED4` | **87** |
| 2 (`LED2`) | R31 | `LED3` | **86** |
| 3 (`LED3`) | R32 | `LED2` | **85** |
| 4 (`LED4`) | R33 | `LED1` | **84** |

Portanto o `LED1` da serigrafia é o pino 87, como no `.qsf`, e coincide com a tabela do `dualvim`. Os nomes `LED1..LED4` que aparecem no conector P3 são os nomes das **redes** (84 a 87), e não os da serigrafia.

## A sua placa é outra revisão do esquemático

Comparando as fotos com o esquemático, os números dos componentes diferem:

| | Esquemático | Sua placa (fotos) |
|---|---|---|
| Resistores dos LEDs | R30 a R33 | R41 a R44 |
| Em volta da chave DIP | 4 pull-ups (R42 a R45) | 8 resistores (R27 a R30 e R55 a R58) |

Outra diferença já medida: o pino 4 (VCC) do conector JTAG tem **3,27 V** na sua placa, e o esquemático dizia 2,5 V.

Por isso o que vale para o **esquemático** (principalmente "a DIP divide os pinos com as teclas") ainda precisa ser confirmado na sua placa, medindo continuidade ou com o programa de teste. Os pinos de clock, reset, UART, LEDs, teclas e VGA são consistentes entre o esquemático, as duas tabelas de terceiros e a serigrafia do P3.

## O que cada conector expõe

Lido do esquemático; os números batem com a serigrafia das suas fotos.

| Conector | Conteúdo (pinos da FPGA) | Observação para a PCB de expansão |
|---|---|---|
| **P3** (2×10) | LEDs (84 a 87), teclas (88 a 91), I2C (98, 99), IR (100), VGA (101, 103 a 106), GND, 3V3, 5V | **todos já têm função na placa**: não serve para o painel |
| **P1** (2×19) | BEEP 110, I2C 112/113, UART 114/115, PS/2 119/120, segmentos (121 a 129, 132), dígitos (133 a 137), LCD (138, 141 a 144, 1, 2, 3, 7, 10, 11, 24) | pinos livres de verdade só se o display de 7 segmentos e o LCD forem deixados sem uso |
| **P2** (2×22) | 28, 30 a 34, 38, 39, 42 a 44, 46, 49 a 55, 58 a 60, 64 a 77, 80, 83 | é o **barramento da SDRAM** (HY57V641620); utilizável só com a SDRAM parada (ver abaixo) |

Os pinos dos três conectores também têm 3V3, 5V e GND. Toda a E/S é de 3,3 V.

## O que ainda falta decidir

A compilação com os pinos acima deixa **48 sinais sem pino** (`Critical Warning 169085`). São todos da placa de expansão e das chaves:

| Sinais | Quantos |
|---|---|
| `led_addr[15:0]`, `led_data[7:0]`, `led_state[3:0]`, `led_halt` | 29 |
| `audio[7:0]` | 8 |
| `gpio_hi[3:0]` | 4 |
| `dip[3:0]` | 4 (**sem pinos físicos**: a DIP divide os pinos das teclas) |
| `run_sw`, `instr_sw`, `step_btn_n` | 3 |

Antes de gravar na placa, esses sinais precisam de pinos, senão o Quartus escolhe os que quiser (podendo cair em pinos ligados à SDRAM ou ao display). Decisões para você:

1. **De onde sai o painel de 29 LEDs?** A única região grande de pinos livres é o conector **P2**, que é o barramento da SDRAM. Dá para usá-lo se a SDRAM ficar inativa (a ideia é manter `SDRAM_CS` em 1 e `CKE` em 0 no topo, para ela ignorar o que a FPGA fizer nos outros pinos). **Isso é uma ideia minha, ainda não verificada.** Alternativa: reduzir o painel (por exemplo, 8 LEDs de dados, 4 de estado e HALT, ou o display de 7 segmentos da placa para o MAR).
2. **O autoteste não roda como está na placa.** Ele espera `GPIO_IN = 0x25`, que no teste de simulação vem de `dip = 0010` e duas teclas apertadas. Na placa só existem 4 entradas (as teclas, que dividem pinos com a DIP). Para o primeiro teste na placa, o mais simples é um programa de bring-up próprio (por exemplo, piscar os LEDs e fazer eco na serial), em vez do autoteste.
3. **Áudio:** o buzzer da placa (pino 110) é acionado por transistor e funciona com onda quadrada. Dá para fazer o `tone` sem DAC. O DAC R-2R continua opcional.

## Conferir na placa (checklist)

- [ ] O LED aceso por `led[0]` é o **LED1 da serigrafia**? (O traçado do esquemático diz que sim, ver acima.) Se a ordem sair invertida, é só trocar os pinos de `led[3:0]` no `.qsf`.
- [ ] A chave DIP está nos mesmos pinos das teclas (88 a 91) na **sua** revisão?
- [ ] O RESET reinicia a CPU ao apertar (nível 0) e a CPU roda ao soltar.
- [ ] As teclas, ao apertar, entregam 0 (`key_n`).
- [ ] O eco pela serial funciona com **cabo direto**. Se não, troque `uart_tx` e `uart_rx` no `.qsf`.
- [ ] O conector serial da placa é macho ou fêmea (a foto não permite ver).
- [ ] (Fase 2) PS/2: de onde vem o pull-up.
