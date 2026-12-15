# Roteiro da demonstração e defesa

Este roteiro organiza a apresentação do After Clock conforme a ordem da atividade. A demonstração deve mostrar o
computador ligando, carregando o sistema e executando um programa próprio. A defesa deve explicar o caminho entre o
reset, a primeira instrução, o bootloader, o SO e o aplicativo.

## Antes da demonstração

- Confirmar que o `.pof` foi gravado na flash AS e que a máquina inicia depois de desligar e ligar.
- Se for mudar o cabo USB-Blaster entre JTAG e AS, desligar a placa antes de retirar ou conectar o cabo.
- Deixar o cabo USB–RS232 conectado ao notebook.
- Confirmar a porta serial:

```bash
ls -l /dev/ttyUSB0
```

- Usar o Snake como programa-vitrine principal, porque ele já foi executado na FPGA real.
- Usar o After Quest como alternativa depois de testar na FPGA a versão atual com múltiplas fases.

## Demonstração em 10 minutos

### 1. Ligar a máquina do zero

Ligar a placa sem programá-la pela JTAG durante a demonstração. O programa deve vir da flash AS.

O que explicar:

> O programa de configuração está na flash EPCS16. Depois que a FPGA configura o hardware, o PC começa em
> `0x0000`.

### 2. Mostrar o reset

O mapa atual da ROM é:

```text
0x0000        vetor de reset
0x0010        tabela de chamadas da BIOS
0x0100        BIOS
0x0200        bootloader
0x0500        aplicativos residentes
0x0700        imagem do SO
```

Os três primeiros bytes da ROM são:

```text
0x0000: 90 00 02
```

Isso representa:

```asm
JMP 0x0200
```

Explicação:

> O reset coloca o PC em `0x0000`. A CPU busca a primeira instrução na ROM. O opcode `0x90` é `JMP`, e os bytes
> seguintes formam o endereço `0x0200`, onde começa o bootloader.

### 3. Mostrar o bootloader

No terminal serial, a saída esperada é:

```text
After Clock v2 - bootloader
Testando a RAM... ok
Carregando o SO (ROM -> RAM)... ok
Iniciando o SO.
```

Explicação:

> O bootloader inicializa a pilha, testa a região da RAM do SO, copia a imagem do SO da ROM para `0x5100`,
> confere a soma e salta para `0x5100`.

### 4. Mostrar o sistema operacional

Abrir a serial com:

```bash
minicom -D /dev/ttyUSB0 -b 9600 -8 -o
```

Depois do RESET, esperar o prompt:

```text
>
```

Executar um comando:

```text
?
```

ou:

```text
P
```

O comando `P` lista os aplicativos residentes na ROM.

Explicação:

> O SO é um monitor monotarefa escrito em Assembly da CPU. Ele interpreta comandos e usa a BIOS para conversar
> com a UART.

### 5. Carregar e executar um programa

Fechar o `minicom` antes de usar o remetente. Para carregar um programa:

```bash
cd /home/math/dev/ifsp/after-clock
python3 sw/tools/send_uart.py \
  caminho/do/programa.asm \
  --run --interactive \
  --log /tmp/programa_uart.log
```

O remetente faz:

```text
monta o Assembly
L 4000
envia as linhas de bytes
confere o checksum
G 4000
```

O programa é carregado em `0x4000`. Quando ele executa `RET`, o controle volta ao monitor.

Para a demonstração, a sequência principal é:

```text
SO → L 4000 → checksum OK → G 4000 → jogo
```

### 6. Programa-vitrine

O Snake é a opção principal:

```text
W/A/S/D  movimento
Q        volta ao SO
```

Antes de enviar para a FPGA, use uma cópia com o atraso físico adequado:

```bash
sed -E 's/^DELAY_UNITS[[:space:]]+EQU[[:digit:]]+/DELAY_UNITS EQU 186/' \
  sw/examples/snake.asm > /tmp/snake_fpga.asm
```

Depois:

```bash
python3 sw/tools/send_uart.py \
  /tmp/snake_fpga.asm \
  --run --interactive \
  --log /tmp/snake_uart.log
```

### 7. Mudança ao vivo

Alterar uma linha do programa, montar novamente e reenviar pela UART. Por exemplo, mudar o caractere da cabeça da
cobra:

```asm
LDI A,'@'
```

para:

```asm
LDI A,'$'
```

Depois reenviar o programa com o mesmo comando. A alteração aparece sem mudar a CPU ou recompilar o hardware.

Frase para explicar:

> Não estou reprogramando a CPU. Estou alterando o Assembly, montando uma nova imagem e carregando essa imagem na
> RAM pelo SO.

## Defesa oral em 5 minutos

### Como a CPU começa?

> O reset coloca o PC em `0x0000`. No primeiro ciclo, o MAR captura esse endereço. A ROM devolve o opcode `0x90`,
> que é `JMP`; os dois bytes seguintes formam `0x0200`. A CPU salta para o bootloader.

### Por que `0x0000` pertence à ROM?

> O decodificador reserva `0x0000–0x0FFF` para a ROM. A RAM começa em `0x4000` e não tem conteúdo confiável no
> momento em que a máquina liga.

### Qual é a diferença entre PC e MAR?

> O PC guarda o endereço da próxima instrução. O MAR guarda o endereço do acesso de memória atual. O PC pode
> avançar enquanto o MAR mantém o endereço da leitura em andamento.

### Por que o SO roda na RAM?

> O bootloader mantém a imagem do SO na ROM, copia para `0x5100` e executa de lá. Isso separa o SO dos programas
> carregados em `0x4000` e permite usar dados e trechos auto-modificáveis na RAM.

### O que é a BIOS?

> A BIOS é um conjunto de rotinas fixas na ROM. Por exemplo, `SYS_PUTS` fica no endereço `0x0016`. Um programa
> chama esse endereço e a BIOS envia o texto pela UART. A tabela de chamadas é uma convenção criada no próprio
> projeto, não uma instrução padrão da CPU.

### Por que a leitura da memória leva mais de um ciclo?

> A ROM, a RAM e a E/S têm leitura registrada. Em `S_RD`, a CPU apresenta o endereço e pede a leitura. No ciclo
> seguinte, `S_LD`, o dado fica disponível para ser capturado pelo IR ou por outro registrador.

### O que fazem PC, HL e SP?

> PC aponta para a próxima instrução. HL é um ponteiro de 16 bits usado nos acessos indiretos. SP aponta para o
> topo da pilha, que começa em `0x6000` e cresce para baixo.

### Como um programa volta ao SO?

> O monitor chama o programa com `CALL`. A CPU guarda o endereço de retorno na pilha. O programa executa `RET`,
> recupera esse endereço e retorna ao monitor.

### Por que a UART precisa de um remetente especial?

> O receptor UART do projeto mantém apenas um byte. O `send_uart.py` envia uma linha por vez e espera o prompt `: `
> antes de continuar. Colar o programa inteiro de uma vez pode perder bytes.

## Resposta curta para treinar

Treine explicar esta sequência sem consultar o código:

```text
reset
  → PC = 0x0000
  → ROM[0x0000] = JMP 0x0200
  → bootloader testa RAM
  → bootloader copia SO para 0x5100
  → SO mostra prompt
  → L carrega programa em 0x4000
  → G 4000 executa
  → RET volta ao SO
```
