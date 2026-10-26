# Lista de compras — After Clock

> Escrita em 24/10/2026. Não foi possível abrir o anúncio do AliExpress (a página exige JavaScript) e o manual do vendedor não traz pinout nem conectores de expansão. Tudo abaixo é o que o projeto exige; **confira contra o que a placa trouxer**.
> Os preços estão no campo 10 de `proposta-garagem.md` (estimativas). Aqui não há valores novos.

## 1. Primeiro: o kit FPGA (trava todo o resto)

- [ ] **Kit EP4CE6 (RZ-EasyFPGA A2.2 / OMDAZZ)**, anúncio AliExpress 1005010588748331. Estimativa da proposta: R$ 227,40 + frete R$ 103,59 + impostos R$ 46,59. Entrega estimada: 03 a 11/11.
  - [ ] Confirmar que a opção escolhida **inclui o USB Blaster**. Sem ele não há como gravar a FPGA (`.sof` e `.pof`).
  - [ ] Mandar mensagem ao vendedor pedindo o pacote de exemplos (“3-Experiment code”, com os `.qsf`). **É dali que sai o pinout.** Sem ele não dá para preencher os pinos de `hw/after_clock_hw_top.qsf`.
  - [ ] Idealmente, ter a aprovação **por escrito** do professor (CPU própria em VHDL no kit) antes de pagar. Se ele recusar, o kit já estaria comprado.
- **Alternativa nacional (Mercado Livre):** kit “Altera Cyclone IV E EP4CE6” (MLB5253475437). A página não abriu para mim (exige login); pela descrição colada, a placa tem o **mesmo chip (EP4CE6E22C8N)**, clock de 50 MHz, JTAG/AS (flash EPCS16N), PS/2, RS232, 4 LEDs, teclas, chave DIP, 7 segmentos, buzzer, LCD e LM75A, e **inclui USB Blaster, cabo USB e controle IR**. A descrição veio cortada: **falta confirmar se há saída VGA**. O risco principal é o vendedor não fornecer esquemático nem pinagem; pergunte antes de comprar. Preço e prazo: não verificados.
  - EP4CE10 (mais lógica e memória) também serviria mudando só o `DEVICE` no `.qsf`, mas o projeto não precisa dele (usa 14% da lógica e 53% da memória do EP4CE6).
  - Se faltarem pinos de expansão: o display de 7 segmentos (4 dígitos) pode mostrar o MAR de 16 bits em hexadecimal, e o buzzer pode fazer o som com um bit do registrador `AUDIO`. Isso mexe só no `after_clock_hw_top.vhd`.
- Margem: da entrega estimada (até 11/11) ao checkpoint de 10/12 sobram cerca de 4 semanas. Atraso de envio internacional é comum.

## 2. Para a primeira ligação

| Item | Qtd | Observação |
|---|---|---|
| Adaptador USB–RS232 (DB9) | 1 | Ver a seção 6. É a “tela e teclado” da fase 1: o terminal do notebook. |
| Adaptador DB9 null-modem | 1 | Plano B barato, caso TX/RX venham trocados (ver seção 6). |
| Multímetro | 1 | Se ainda não tiver. |

## 3. Protoboard (checkpoint de 10/12)

| Item | Qtd | Para quê |
|---|---|---|
| Protoboard de 830 pontos | 3 | painel, áudio e ligações |
| Kit de jumpers macho-macho | 1 | ligações na protoboard |
| Jumpers Dupont macho-fêmea, 20 cm | 1 kit | placa → protoboard (o passo dos cabeçalhos da placa é desconhecido) |
| Faixas de pinos macho | 1 | emendas |
| LEDs de 5 mm, cores mistas | 30 | painel: 16 de endereço, 8 de dados, 4 de estado, 1 de HALT |
| Resistores de 330 Ω | 30 | um por LED (cerca de 4 mA a 3,3 V) |
| Chaves deslizantes | 2 | `run_sw` e `instr_sw` |
| Botões de pressão | 2 | STEP e reserva |
| Resistores de 10 kΩ, 1%, filme metálico | 10 | DAC R-2R (7 de R, mais folga) |
| Resistores de 20 kΩ, 1%, filme metálico | 10 | DAC R-2R (9 de 2R, mais folga) |
| Módulo amplificador LM386 ou PAM8403 | 1 | áudio |
| Alto-falante de 8 Ω, 0,5 a 1 W | 1 | áudio |
| Potenciômetro de 10 kΩ | 1 | volume |
| Capacitores: 10 µF, 100 µF, 100 nF | alguns | desacoplamento e acoplamento do áudio |

## 4. Fase 2 (opcional): VGA e teclado próprios

Decisão de 26/10: a fase 1 usa o terminal serial do notebook como tela e teclado. Só compre isto se sobrar tempo depois do checkpoint de 10/12.

| Item | Qtd | Observação |
|---|---|---|
| Teclado PS/2 de verdade | 1 | Teclado USB com adaptador passivo nem sempre funciona. Usado serve. |
| Monitor com entrada VGA | 1 | Se só tiver HDMI, precisa de conversor VGA→HDMI **ativo** (cabo passivo não serve) e de um cabo VGA. |

## 4b. Opcional, mas muito útil

- [ ] Analisador lógico USB de 8 canais (clone do Saleae), com PulseView/sigrok no Linux. Ajuda a depurar PS/2, UART e sincronismos do VGA em uma placa nova.

## 5. O que NÃO comprar ainda

- **PCB de expansão:** só depois do esquemático e de saber os pinos (encomenda por volta de 12 a 16/11).
- **Componentes definitivos da PCB:** junto com a PCB, depois que o protótipo funcionar.
- **Valores finais do DAC e do amplificador:** saem do que funcionar na protoboard.

## 6. Serial: adaptador USB–RS232 e null-modem

- **Por quê:** PCs atuais não têm porta serial. A placa tem DB9 com chip SP3232, que converte os 3,3 V da FPGA para os níveis RS-232 (de cerca de −12 V a +12 V). O adaptador faz o mesmo no PC e aparece como `/dev/ttyUSB0`. A serial do projeto é 9600 baud, 8N1.
- **Nunca** ligue níveis RS-232 direto em pino da FPGA; o SP3232 da placa é o que protege.
- **Chip:** prefira FTDI (FT232), que o Linux reconhece sem instalar nada. CH340 também funciona. CP2102 aparece quase só em módulos USB–TTL, não em adaptadores DB9. Evite PL2303 baratos de procedência duvidosa.
- **Null-modem:** cruza TX e RX. Pode ser necessário se a placa estiver ligada como um PC (DTE); um cabo reto serve se estiver ligada como modem (DCE). Não se sabe qual é o caso. O manual não diz; o gênero do DB9 da placa ajuda (o de PC é macho).
- **Alternativa sem hardware:** se a serial não funcionar na primeira vez, troque no `.qsf` os pinos de `uart_rx` e `uart_tx` e recompile.
- **Teste antes da placa chegar:** com o adaptador, junte os pinos 2 e 3 do DB9 (loopback) e rode `picocom -b 9600 /dev/ttyUSB0`. O que você digitar deve voltar em eco. No Fedora pode ser preciso entrar no grupo `dialout`.
- **Alternativa mais barata:** módulo USB–TTL de 3,3 V ligado direto à FPGA, sem passar pelo DB9. Exige um pino livre nos cabeçalhos.

## 7. Riscos conhecidos

- **Pinos externos:** o topo usa 67 pinos; cerca de 44 vão para fora da placa (GPIO alto, áudio e painel). Não se sabe se os cabeçalhos expõem pinos suficientes.
- **Corrente nos LEDs:** 29 LEDs direto nos pinos, a cerca de 4 mA cada, é viável, mas só dá para confirmar depois de ver o pinout e o banco de I/O de cada pino.
- **Níveis lógicos:** a FPGA usa 3,3 V. O LM386 e o PAM8403 funcionam a 5 V, mas só recebem o sinal analógico do DAC. Nenhum sinal de 5 V pode ir a um pino da FPGA.
- **Polaridade:** reset e LEDs da placa são palpites no VHDL (`reset_n` ativo em ‘0’, `LED_ACTIVE_LOW = false`) e precisam ser confirmados na placa.

## 8. Perguntas abertas

- [x] O kit já foi comprado (entrega prevista 09 a 19/11). [ ] Registrar loja, opção do anúncio e valor pago (campo 10 da proposta).
- [ ] Já se tem monitor VGA, teclado PS/2, multímetro e protoboard?
- [ ] Já se tem ferro de solda e solda? (necessário para a fase da PCB)
