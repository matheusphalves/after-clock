# Projeto mínimo: computador SAP-1 estendido em FPGA

> **Atualização (outubro/2026).** Este documento é o planejamento inicial. O projeto avançou:
> - A **CPU v1** (dados e endereços de 8 bits) está implementada e testada (`hw/cpu`, `hw/memory`, `hw/io`) e
>   permanece como **plano B**.
> - A **CPU v2** (dados de 8 bits, **endereços de 16 bits**, pilha, ponteiro HL, ROM 4 KB, RAM 8 KB, vídeo VGA de texto,
>   PS/2, áudio e painel frontal) está implementada e testada em `hw/v2`. A especificação está em
>   [`isa-v2.md`](isa-v2.md) e o diagrama na primeira página de `C1AOP - Desenho arquitetural - revisado.drawio`.
> - A proposta do projeto (13 campos) está em [`proposta-garagem.md`](proposta-garagem.md).
>
> As seções abaixo mantêm o raciocínio original; onde falam em endereços de 8 bits, 256 bytes de RAM ou "SP"
> como item futuro, vale a v2.

## Leitura do enunciado

O piso da atividade pede CPU em operação, ROM com bootloader, RAM, saída visível e um programa carregado e executado pelo próprio código. A demonstração deve começar com a máquina desligada, mostrar de onde vem a primeira instrução, o bootloader, o sistema operacional, um comando, um programa carregado e uma alteração ao vivo.

O SAP-1 do material do professor é uma base didática, mas não atende sozinho ao projeto: tem apenas 16 bytes, cinco instruções e não tem entrada, carregamento de programas, pilha ou desvios. A extensão precisa acrescentar esses recursos. O enunciado permite kit FPGA, desde que o estudante entenda e explique a CPU. Como as plataformas listadas explicitamente são 8088, Z80 e kit FPGA com CPU HDL/adaptada, uma CPU própria de 8 bits deve ser apresentada como proposta de FPGA e confirmada por escrito pelo professor.

## Escopo mínimo proposto

Manter a ideia do SAP-1 e implementá-la como CPU própria em HDL na FPGA, com largura de dados e endereços de 8 bits. Construir somente o necessário para provar o caminho completo de reset até uma aplicação:

- CPU síncrona com PC, IR, acumulador A, registrador B, ALU, flags, SP e controle sequencial.
- ROM de boot inicializada na configuração da FPGA, RAM de 256 × 8 e mapa de endereços documentado.
- Entrada e saída mapeadas em memória. Para a demonstração interativa, priorizar serial UART via USB-UART do kit ou adaptador USB-UART de 3,3 V; LEDs/display do kit dão retorno visual. Projetar expansão apenas se a placa não oferecer UART ou saída adequada.
- Bootloader próprio que inicializa a E/S, copia um programa da ROM para RAM e transfere a execução para ele.
- Sistema operacional monotarefa próprio: monitor serial com comandos mínimos (por exemplo, `RUN`, `HELP` e `LOAD` se a carga serial couber), retorno ao prompt e uma chamada simples para saída se couber.
- Programa-vitrine curto, escrito para a ISA, que recebe uma entrada e mostra um resultado. Escolher a demonstração após confirmar quais periféricos o kit FPGA oferece.
- Ferramentas no computador de desenvolvimento: especificação da ISA, assembler ou codificador mínimo e gerador da imagem ROM/RAM. O fluxo deve ser reprodutível no Git.

O escopo mínimo não inclui terminal gráfico, som, sistema de arquivos, multitarefa, interrupções, vídeo próprio nem uma PCB completa do computador. A PCB de expansão será limitada aos periféricos necessários e ausentes no kit. Isso mantém o foco na exigência de boot, execução e demonstração.

## Diagrama de blocos

```mermaid
flowchart TB
    subgraph HOST[Computador de desenvolvimento]
        SRC[Assembly: bootloader, monitor e aplicação]
        ISA[Especificação da ISA]
        ASM[Assembler / gerador de imagem]
        SRC --> ASM
        ISA --> ASM
    end

    subgraph BOARD[Kit FPGA e placa de expansão]
        CLK[Clock do kit] --> CPU
        RST[Reset da placa] --> CPU

        subgraph CPU[CPU própria em HDL — 8 bits]
            PC[PC]
            IR[IR e decodificador]
            REG[Registradores A, B e SP]
            ALU[ULA e flags]
            CU[Unidade de controle / sequenciador]
            PC --> IR --> CU
            REG --> ALU
            ALU --> REG
            CU --> PC
            CU --> REG
        end

        BUS[Interconexão interna<br/>endereço, dados e controle]
        ROM[ROM de boot<br/>imagem inicializada na FPGA]
        RAM[RAM de 256 × 8<br/>programa e dados]
        DEC[Decodificador de endereços]
        IO[E/S mapeada em memória]
        UART[UART<br/>RX/TX]
        IN[Entrada de comandos<br/>terminal serial no computador]
        OUT[Saída visível<br/>terminal serial e LEDs/display]

        CPU <--> BUS
        BUS <--> DEC
        DEC --> ROM
        DEC <--> RAM
        DEC <--> IO
        IO <--> UART
        IN -->|USB-UART| UART
        IO <--> OUT
    end

    ASM -.->|imagem de boot incluída no projeto FPGA| ROM
    ASM -.->|imagem do programa para carga inicial| ROM
    USER[Usuário na demonstração] --> IN
    OUT --> USER
```

## Fluxo esperado na demonstração

1. Aplicar reset. O PC recebe o endereço do vetor de reset, mapeado para a ROM.
2. A CPU busca e executa o bootloader da ROM.
3. O bootloader inicializa a E/S, prepara o programa na RAM e salta para o kernel/monitor.
4. O monitor envia um prompt pela UART e aceita um comando digitado em um terminal serial no computador.
5. O comando carrega/inicia a aplicação; ela lê a entrada, processa o valor e escreve a saída.
6. A aplicação retorna ao monitor. Alterar uma linha do programa, regenerar a imagem e demonstrar a mudança ao vivo.

## Mapa de memória inicial

> Mapa da **v1** (8 bits). O mapa de 16 bits da v2 (ROM 4 KB, RAM 8 KB, VRAM, E/S em `0xF000`) está em [`isa-v2.md`](isa-v2.md).

Este mapa é uma proposta de trabalho, não uma decisão fechada. ROM e RAM devem ser selecionadas pelo decodificador; não podem dirigir simultaneamente o barramento. O mapa final depende do tamanho do firmware, da ISA e dos periféricos.

| Endereços | Uso proposto | Observação |
|---|---|---|
| `0x00–0x3F` | RAM: kernel/monitor | A região pode ser movida se o firmware não couber. |
| `0x40–0xBF` | RAM: aplicação | Área para o programa carregado. |
| `0xC0–0xDF` | RAM: dados | Variáveis e buffers pequenos. |
| `0xE0–0xEF` | RAM: pilha | SP cresce conforme convenção definida. |
| `0xF0–0xF1` | Registradores de entrada/saída | Endereços de E/S mapeada; exemplo a validar. |
| ROM separada ou janela definida | Vetor de reset e bootloader | Definir prioridade e estratégia de cópia para RAM. |

Com endereço de 8 bits, reservar ROM no mesmo espaço da RAM reduz os 256 endereços disponíveis. Para simplificar o primeiro protótipo, uma alternativa é ROM apenas para leitura no início do espaço e RAM nos endereços restantes; outra é inicializar uma memória unificada RAM/ROM na FPGA e proteger por convenção a região de firmware. A proposta deve escolher uma estratégia explícita.

## Decisões que faltam antes da proposta

- Modelo do kit FPGA e periféricos disponíveis; isso determina ferramenta HDL, interface UART integrada e níveis elétricos. UART TTL não deve ser ligada diretamente a uma porta RS-232; usar USB-UART compatível com a tensão lógica da FPGA.
- Aprovação do professor para uma CPU própria em HDL como escolha da plataforma FPGA.
- ISA pequena, com instruções para carga/armazenamento, aritmética, desvios, E/S, chamada/retorno e parada. O formato precisa permitir que o bootloader carregue e execute código.
- Origem da aplicação: imagem embutida na ROM e copiada pelo bootloader é a rota mínima. Receber um programa por serial é uma extensão de maior risco; pode entrar depois que o prompt UART e o boot estiverem estáveis.
- Mapa final de ROM, RAM e E/S; vetor de reset; convenção da pilha e mecanismo para retornar ao monitor.
- Conteúdo da placa de expansão e prazo/custo dos componentes, caso o kit não ofereça os periféricos escolhidos.

## Plano B

Se a UART ou a carga externa ameaçar o checkpoint, manter a aplicação embutida na ROM e copiada para RAM pelo bootloader. Demonstrar o comando `RUN` pelo terminal serial se a UART básica funcionar; caso contrário, iniciar a aplicação automaticamente e usar chaves/botões como entrada e LEDs/display como saída. Se a CPU própria não for aprovada como plataforma, propor por escrito um núcleo Z80 ou 8088 em FPGA antes de avançar, explicando como serão compreendidos e demonstrados os componentes exigidos.

## Critérios de conclusão do protótipo mínimo

- Reset sempre inicia a busca no vetor esperado e a primeira instrução vem da ROM definida.
- Bootloader próprio executa, prepara a RAM e transfere o controle.
- O monitor próprio recebe pelo menos um comando e inicia uma aplicação carregada em RAM.
- A aplicação usa uma entrada e produz uma saída observável sem intervenção interna na CPU.
- O aluno consegue explicar o ciclo de busca/execução, o mapa de memória, a decodificação, a carga do programa e o retorno ao monitor.
- Simulação e teste na FPGA cobrem reset, instruções essenciais, leitura/escrita de memória, desvio e E/S; o repositório Git contém fontes, imagens e instruções para reproduzir.

## Referências e relação com o SAP-1

O SAP-1 clássico descrito pelo professor tem barramento W de 8 bits, PC e MAR de 4 bits, RAM 16 × 8, instruções de 8 bits e controlador de seis estados. Este projeto preserva o caminho didático — busca, decodificação, execução, ALU e registradores — e amplia endereços, memória, instruções e E/S para cumprir os requisitos de bootloader, sistema operacional e programa-vitrine. A ISA e o microcódigo do SAP-1 clássico não devem ser tratados como especificação final desta CPU.

Malvino, A. P.; Brown, J. A. *Digital Computer Electronics*. 3. ed. McGraw-Hill, 1993, cap. 10 (SAP-1).
