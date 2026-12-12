# Teste de placa (bring-up) — gravar e conferir

Programa pequeno, **sem a CPU**, para conferir pinos, polaridades e clock do kit RZ-EasyFPGA A2.2 antes de gravar o computador. Grava só na **RAM da FPGA** pelo USB Blaster (JTAG): ao desligar a placa ele some e volta o programa de fábrica. **Nada é escrito na flash.**

Estado: simulado (`hw/bringup/run_sim.sh`: passou) e compilado no Quartus (0 erros, 12 pinos, 289 elementos lógicos). **Nunca foi gravado na placa ainda.**

## O que o programa faz

| Comportamento | O que confere |
|---|---|
| **LED correndo**: um LED aceso por vez, LED1 → LED2 → LED3 → LED4, 0,5 s por passo (volta completa em 2 s) | clock de 50 MHz e **ordem** dos LEDs |
| **Apertar S1 a S4**: o LED de mesmo número acende enquanto apertar | polaridade das teclas e os pinos 88 a 91 |
| **Mexer na chave DIP**: se um LED acender ou apagar, a DIP divide os pinos com as teclas | a dúvida da DIP na **sua** revisão da placa |
| **Segurar RESET**: os 4 LEDs acendem juntos | pino 25 e polaridade do RESET |
| **Display de 7 segmentos apaga** | pinos não usados em alta impedância (sem brigar com o display) |
| **Serial** (precisa do adaptador USB–RS232): 1 s depois de ligar manda `After Clock - teste de placa` e depois ecoa o que receber, a 9600 baud 8N1 | pinos 114/115 e o cabo |

## Passo a passo

### 0. Uma vez só: permissão para o USB Blaster no Linux
Sem isso o Quartus não enxerga o gravador (precisa de `sudo`).
```bash
sudo tee /etc/udev/rules.d/51-usbblaster.rules >/dev/null <<'EOF'
SUBSYSTEM=="usb", ATTR{idVendor}=="09fb", ATTR{idProduct}=="6001", MODE="0666"
SUBSYSTEM=="usb", ATTR{idVendor}=="09fb", ATTR{idProduct}=="6002", MODE="0666"
SUBSYSTEM=="usb", ATTR{idVendor}=="09fb", ATTR{idProduct}=="6003", MODE="0666"
SUBSYSTEM=="usb", ATTR{idVendor}=="09fb", ATTR{idProduct}=="6810", MODE="0666"
EOF
sudo udevadm control --reload-rules && sudo udevadm trigger
```

### 1. Compilar (se o `.sof` não existir)
```bash
export PATH=$HOME/altera_lite/25.1std/quartus/bin:$PATH
cd hw/bringup
quartus_sh --flow compile board_test     # ~25 s; gera output_files/board_test.sof
```
O `.sof` não vai para o Git (está no `.gitignore`); ele já existe na sua máquina se foi compilado aqui.

### 2. Ligações, **nesta ordem**
1. Placa **desligada**: sem o cabo azul no "USB PWR".
2. Encaixe o cabo flat do USB Blaster no conector **JTAG** (o da esquerda, não o "AS"). O conector tem chave: só entra de um jeito, não force. O fio colorido do cabo costuma ser o pino 1.
3. Ligue o USB do Blaster no notebook.
4. Só então ligue o cabo azul no "USB PWR" e confirme que a chave vermelha está **apertada**.

> **Nunca encaixe ou retire o cabo flat com a placa energizada.** O manual do vendedor avisa que isso pode danificar a FPGA.

### 3. Conferir que o Blaster foi reconhecido
```bash
jtagconfig
```
Deve listar um `USB-Blaster` e um dispositivo da família do EP4CE6 (o nome pode aparecer como `EP3C5/EP4CE6`, o importante é aparecer uma linha com o ID). Se aparecer `No JTAG hardware available` ou `Unable to lock chain`: revise a regra udev (passo 0), o cabo flat e a energia da placa.

### 4. Gravar
```bash
cd hw/bringup
quartus_pgm -m jtag -o "p;output_files/board_test.sof"
```
Se houver mais de um gravador, ou se reclamar do nome, use `-c "USB-Blaster"` com o texto exato que o `jtagconfig` mostrou.

### 5. O que conferir e anotar
- [ ] LEDs correm na sequência **LED1, LED2, LED3, LED4** da serigrafia, ~2 s por volta? (cronometre 10 voltas: ~20 s)
- [ ] O display de 7 segmentos **apagou**?
- [ ] S1, S2, S3, S4 acendem LED1, LED2, LED3, LED4 respectivamente? (anote se alguma trocar)
- [ ] Cada posição da chave DIP muda algum LED? Qual chave acende qual LED? (anote)
- [ ] Segurar o RESET acende os 4 LEDs?
- [ ] (com adaptador) o banner aparece no terminal e o eco funciona?

### 6. Se algo não bater
Anote exatamente o que viu. Correções típicas, só trocar linhas de `set_location_assignment`:
- LEDs em ordem trocada: trocar os pinos de `led[3:0]` em `board_test.qsf` e em `hw/after_clock_hw_top.qsf`.
- Teclas ou RESET sem efeito: o pino está errado, ou a placa tem outra ligação.
- LEDs acendem ao contrário (acesos quando deveriam apagar): `LED_ACTIVE_LOW` na entidade.

### Se o `jtagconfig` não encontra a FPGA

Sintomas e o que significam (o `lsusb` mostrando `09fb:6001 Altera Blaster` e o `jtagconfig` listando o `USB-Blaster` já provam que o notebook, o `udev` e o USB estão certos; **no Linux não se instala driver**):

| Mensagem | Significado |
|---|---|
| `Unable to read device chain - JTAG chain broken` | o Blaster fala com a placa, mas o sinal de volta (TDO) vem vazio |
| `Unable to lock chain - Hardware not attached` | o Blaster não vê a placa (típico de falta de contato ou de tensão no pino VCC do cabo) |

Pinagem do conector JTAG da placa (lida do esquemático, padrão Altera de 10 pinos):

| Pino | Sinal | | Pino | Sinal |
|---|---|---|---|---|
| 1 | TCK | | 2 | GND |
| 3 | TDO | | 4 | **VCC**: o esquemático diz 2,5 V, mas **na sua placa foi medido 3,27 V** (revisão diferente) |
| 5 | TMS | | 6, 7, 8 | sem ligação |
| 9 | TDI | | 10 | GND |

Roteiro, nesta ordem:
1. **Ciclo completo de energia:** tire o cabo azul da placa; tire o USB do Blaster do notebook; espere 5 s; ligue o USB do Blaster; só então ligue o cabo azul; `killall jtagd; jtagconfig`.
2. **Foto do encaixe:** a ranhura do conector da placa precisa coincidir com a saliência do plugue; o fio colorido do cabo vai no pino 1. Mande uma foto de perto para conferir.
3. **Tensão no pino 4** (precisa de multímetro): com a placa ligada e o cabo tirado, ponta preta em um GND da placa e a vermelha no pino 4 do conector JTAG. **Medido na sua placa em 05/11/2026: 3,27 V** (o esquemático dizia 2,5 V). A placa entrega a tensão que o Blaster espera.
4. Com a tensão correta e o erro persistindo, as suspeitas são, nesta ordem: contato ruim em algum fio de dados do cabo; porta USB ou cabo USB do Blaster; o próprio clone do Blaster.

### Plano B: gravar pelo conector AS (flash), sem usar o JTAG

O modo AS usa outros fios do cabo (DCLK, DATA, nCS, ASDO) e grava na **flash** da placa: o programa fica gravado mesmo desligando. `output_files/board_test.pof` (2 MB) já é gerado na compilação.

**Atenção: gravar a flash apaga o programa de fábrica**, e não há como recuperá-lo a partir da placa (o Quartus não lê a flash de volta). O programa de fábrica pode ser regravado depois se você tiver o `.pof` de exemplo do vendedor. Para saber se o AS funciona **sem apagar nada**, faça primeiro o teste de leitura:

1. Placa **desligada** (sem o cabo azul).
2. Tire o cabo flat do conector JTAG e encaixe no conector **AS** (o da esquerda, com a palavra AS).
3. Ligue o cabo azul.
4. Teste de **leitura** (não grava nem apaga): `quartus_pgm -c "USB-Blaster" -m as -o "v;output_files/board_test.pof"`.
   - Falha do tipo **“verify failed / contents do not match”**: o AS **conversa** com a flash (leu e comparou). O gravador e o cabo estão bons.
   - Falha do tipo **“can't access device / silicon ID”** ou **“hardware not attached”**: o AS também não conversa; o defeito é do gravador, do cabo ou do encaixe.
5. Só se o passo 4 mostrar que o AS conversa, e **só com a sua decisão de perder o programa de fábrica**: `quartus_pgm -c "USB-Blaster" -m as -o "p;output_files/board_test.pof"`, seguido de desligar e ligar a placa.

**Resultado do teste de leitura em 05/11/2026 (conector AS):** `Device 1 silicon ID is 0x14` (é um EPCS16, como esperado) e `Verification failed` por conteúdo diferente, que é o resultado esperado. Ou seja, **o gravador e o cabo funcionam e o AS conversa com a flash**. O problema do JTAG, portanto, é específico do caminho JTAG da placa (ou da sua revisão) e fica para investigar depois: ele não impede de gravar pelo AS.

**Backup do programa de fábrica: não é possível pelo Quartus.** A tentativa de leitura (`-o "E;...;EPCS16@1"`) terminou com uma falha interna do `quartus_pgm` e não criou arquivo. O repositório público `dualvim/KitEasyFPGA_EP4CE6` tem os `.sof` de exemplo do fabricante (por exemplo `Proj10_PeripheralControl_03_LedLampExper/led_water.sof`, o "LED correndo"), que dá para converter em `.pof` para restaurar um comportamento parecido. Não é garantido que seja idêntico ao programa gravado de fábrica.

**Depois de gravar pelo AS:** desligue a placa (tire o cabo azul), **tire o cabo flat do conector AS**, e só então ligue o cabo azul de novo. A FPGA lê a flash ao ligar e roda o teste.

### Teste mínimo `board_alive` (use este primeiro)

O `board_test` tem um defeito de desenho: seus 4 LEDs acendem juntos se o RESET for lido como apertado, se as teclas forem lidas como apertadas, **ou** se a FPGA não carregou, então "tudo aceso" é ambíguo. O `board_alive` só faz o LED correndo e **não lê nenhuma entrada** (só o clock, pino 23, e os LEDs).

```bash
cd hw/bringup
quartus_sh --flow compile board_test -c board_alive      # gera output_files/board_alive.pof
quartus_pgm -c "USB-Blaster" -m as -o "p;output_files/board_alive.pof"
```
Depois: desligue a placa, **tire o cabo flat do AS**, ligue de novo.

| O que você vê | O que significa |
|---|---|
| **um** LED aceso que anda LED1 → LED2 → LED3 → LED4, 0,5 s por passo | carregou; clock de 50 MHz ok; polaridade certa; a ordem vista é a ordem real |
| **um** LED **apagado** que anda entre três acesos | carregou, mas nesta revisão os LEDs acendem com nível **alto** (polaridade invertida) |
| os 4 LEDs acesos e parados | **não carregou** (ou o clock não chega) |

Em todos os casos, o display de 7 segmentos deve **apagar** se o programa carregou.

### 7. Voltar ao normal
Desligue a placa (tire o cabo azul). Ela volta ao programa de fábrica; a flash nunca foi tocada.

## Arquivos
`board_test.vhd` (o teste), `tb_board_test.vhd` (testbench), `run_sim.sh` (simula), `board_test.qpf/.qsf/.sdc` (projeto Quartus com os pinos).
