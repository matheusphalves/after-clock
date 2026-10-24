# Proposta — Projeto Garagem: do bit ao jogo

> Rascunho dos 13 campos. O envio é em PDF de 1 a 2 páginas (modelo `modelo_proposta_garagem.docx`), até 23h59 de 29/10/2026.
> Trechos entre `[colchetes]` são decisões ainda abertas. A seção final **não vai no PDF**.

---

## 1. Nome da máquina e do aluno
**After Clock** — micro de garagem de 8 bits.
Autor: **Matheus Phelipe Alves Pinto** (individual).

## 2. Ideia em uma frase
Um micro dos anos 80 projetado do zero em FPGA — CPU própria em VHDL, **painel frontal estilo Altair que mostra o ciclo de máquina ao vivo**, tela de texto VGA e teclado — que recebe programas pela serial e roda um **Snake** escrito e alterado ao vivo pelo próprio aluno.

## 3. Plataforma e justificativa
**Kit didático com FPGA Cyclone IV E EP4CE6E22C8N** (50 MHz, VGA, PS/2, RS232, 4 LEDs, teclas, flash de configuração), com **CPU de 8 bits descrita em VHDL** pelo aluno, evoluída a partir do SAP-1 de Malvino & Brown.
Motivos: (a) continuidade direta do SAP-1 estudado; (b) a CPU é minha e a arquitetura pode ser desenhada em função do sistema operacional e do jogo; (c) o kit já traz vídeo, teclado e serial, deixando a PCB de expansão para o que ele não tem; (d) permite simulação completa antes do hardware.
*Pedido de aprovação por escrito: CPU própria em HDL no kit FPGA (conforme a tabela de plataformas).*

## 4. Como será implementada
**Blocos** (um único barramento de dados, multiplexado — sem three-state interno, que não se recomenda em FPGA):

```
 ┌─────────────────────── FPGA ───────────────────────┐
 │  CPU 8 bits:  PC · MAR · IR · A · B · HL · SP · ULA │
 │               unidade de controle (FSM)             │
 │      ┌──────── barramento (dados 8 / endereço 16) ──┤
 │   ROM 4 KB   RAM 8 KB   VRAM 40×30   E/S mapeada    │
 │   (boot/SO)                │          UART · PS/2 · │
 │                       gerador VGA     GPIO · áudio  │
 └──────────────────────────────┬──────────────────────┘
        VGA · PS/2 · RS232 (kit)│   cabeçalhos de expansão
                       PCB de expansão: painel frontal · áudio
```

**Estado atual:** a **CPU v1** (8 bits de dado e endereço, 19 instruções) e a **CPU v2** descrita abaixo já estão em VHDL, com 16 testbenches passando no Questa e um autoteste na ROM que roda do reset ao `HLT` no computador completo; a v2 sintetiza no EP4CE6 com 14% dos elementos lógicos e 53% da memória. A v1 fica como plano B. Faltam: bootloader e monitor, pinos da placa e a PCB de expansão.

**CPU v2 (implementada em simulação):** dados de 8 bits, **endereços de 16 bits**; ponteiro HL (`LDA (HL)`, `STA (HL)`, `INC/DEC`), pilha com `CALL`/`RET`/`PUSH`/`POP`, deslocamentos.

**Mapa de memória (v2, implementado):**

| Faixa | Uso |
|---|---|
| `0x0000–0x0FFF` | ROM 4 KB: bootloader, monitor, chamadas de sistema (vetor de reset em `0x0000`) |
| `0x4000–0x5FFF` | RAM 8 KB: programas e dados |
| `0x8000–0x84AF` | RAM de vídeo, texto 40×30 |
| `0xF000–0xF007` | E/S: UART dados/status, GPIO entrada/saída, PS/2 dados/status, DAC de áudio |

**Decodificação:** lógica combinacional por comparação de faixas dos bits altos do endereço (já implementada na v1 como `address_decoder`), habilitando um alvo por vez.
**Clock:** 50 MHz do kit, **um único domínio**. O pixel clock do VGA (25 MHz) sai de um clock-enable, sem segundo domínio de clock.

## 5. Bootloader
Fica na **ROM interna da FPGA**, gravada na flash do kit (modo AS), de modo que a máquina inicia sozinha ao ligar. Ao sair do reset (PC = `0x0000`): inicializa UART, vídeo e GPIO, escreve um banner na tela e entrega o controle ao monitor. O carregamento do sistema e dos programas é feito **pela serial**: um protocolo simples (endereço, tamanho, dados e checksum) copia a imagem para a RAM. *(Fallback já previsto: copiar uma imagem da ROM para a RAM e saltar para ela.)*

## 6. Sistema operacional
Monitor monotarefa, **escrito em assembly da minha CPU**, com montador próprio em Python. Comandos: `L` carregar programa pela serial, `G` executar, `D` despejar memória, `M` alterar memória, `?` ajuda. Chamadas de sistema por `CALL` a uma tabela de saltos fixa na ROM: `putc`, `getc`, `puts`, `gotoxy`, `readkey`, `tone`, `delay`.

## 7. O que vai rodar
**Snake em modo texto no VGA**, controlado pelo teclado PS/2 (setas), com efeitos sonoros, escrito pelo aluno em assembly. O que o torna especial: roda numa CPU criada por mim e, na demonstração, **altero uma linha do jogo (por exemplo a velocidade ou o caractere da cobra), reenvio pela serial em segundos e o efeito aparece na hora**, com o painel frontal mostrando o ciclo de busca-execução.

## 8. Entrada e saída
- **Teclado:** PS/2 do kit. **Vídeo:** VGA do kit, texto 40×30 gerado em VHDL. **Serial:** RS232 do kit (carregador e depuração).
- **Som:** saída de áudio por DAC R-2R na PCB de expansão (o kit só tem buzzer de 1 bit).
- **Painel frontal:** LEDs de endereço, dados e estado, chaves RUN/STEP/RESET.

## 9. Placa de circuito impresso
**Placa de expansão** ligada aos cabeçalhos do kit, com: painel frontal (29 LEDs com resistores (16 de endereço, 8 de dados, 4 de estado e 1 de HALT), chave RUN/STEP, reset), estágio de áudio (DAC R-2R e amplificador pequeno com alto-falante). Lógica de 3,3 V, alimentação de 5 V apenas; sem rede elétrica. Ferramenta: **KiCad** (esquemático e layout, 2 camadas, componentes *through-hole*). Produção: encomendada a um fabricante [a definir]. O protótipo em protoboard vem antes, para o checkpoint.

## 10. Lista de componentes e custo (estimativas a validar)
| Item | Onde | Custo estimado |
|---|---|---|
| Kit FPGA EP4CE6 com USB Blaster (anúncio AliExpress) | AliExpress | R$ 227,40 + frete R$ 103,59 + impostos estimados R$ 46,59 |
| Adaptador USB–RS232 | nacional | [R$ 30 a 60] |
| PCB de expansão (fabricação e envio) | [fabricante] | [R$ 50 a 200] |
| LEDs, resistores, chaves, DAC R-2R, amplificador, conectores | nacional | [R$ 100 a 200] |

Prazos: kit com entrega prevista de 03 a 11/11; PCB de 2 a 4 semanas, incluída no cronograma.

## 11. Cronograma
| Data | Marco |
|---|---|
| até 29/10 | proposta enviada; repositório Git organizado; aprovação da CPU própria; compra do kit |
| 30/10 a 12/11 | chega o kit; fecha-se o pinout e roda o autoteste da CPU v2 na placa (LEDs); esquemático da PCB |
| ~12 a 16/11 | **encomenda da PCB** |
| 13 a 26/11 | montador, bootloader e monitor com carga pela serial; gerador de vídeo de texto |
| 27/11 a 9/12 | teclado PS/2, Snake, painel frontal na protoboard, som |
| **10/12** | **checkpoint**: protótipo em protoboard funcionando |
| **14/12** | Mostra Garagem |
| **17/12, 18h** | artigo e documentação |

## 12. Riscos e plano B
| Risco | Plano B |
|---|---|
| CPU v2 apresenta problema na placa real (tempo, pinos, memória) | a v1 (endereços de 8 bits) já está pronta e testada: seguir com ela, terminal serial e painel frontal, com jogo de texto menor; decisão por volta de 19/11 |
| Kit atrasa ou chega com defeito | continuar em simulação (Questa e simulador próprio) e emprestar uma placa; evidência em vídeo |
| PCB atrasa ou vem com defeito | apresentar a versão em protoboard |
| Vídeo VGA instável | usar o terminal serial com tela do PC |
| Carga pela serial falha | ROM com a imagem fixa e recompilação, como fallback da demo |
| USB Blaster clone sem driver no Linux | regra `udev` ou outro computador para gravar |

## 13. Como vou testar
- **Simulação (já em uso):** 16 testbenches em VHDL no Questa (por módulo, de sistema e do topo), incluindo uma comparação do vídeo pixel a pixel; **testes de mutação** (15 defeitos injetados na unidade de controle, todos detectados); um simulador em JavaScript conferido contra o VHDL ciclo a ciclo; síntese no Quartus com 50 MHz de folga (Fmax ≈ 65 MHz).
- **Hardware:** autoteste na ROM com marcadores nos LEDs; análise de tempo do Quartus (frequência máxima); [Signal Tap, se disponível na edição Lite]; teste da PCB por continuidade e inspeção visual antes de ligar.
- **Orçamento de tempo:** de 5 a 16 ciclos por instrução (medidos no VHDL) a 50 MHz, ou seja, alguns milhões de instruções por segundo, o que dá folga para o jogo.
- **Repositório:** commits regulares, README com passos para reproduzir.

---

## Pendências antes de enviar (remover esta seção do PDF)

- [x] Nome do aluno preenchido. [ ] Confirmar o nome da máquina (After Clock).
- [x] Vitrine decidida: Snake jogado com o teclado PS/2, sem joystick.
- [ ] Confirmar a **CPU v2**. Se não, reescrever o campo 4 com a v1: mapa de 256 bytes, ROM de 128 bytes.
- [ ] Revisar preços e prazos dos campos 10 e 11 (marcados como estimativas).
- [ ] Pedir ao professor, por escrito, a aprovação da CPU própria em VHDL no kit FPGA, e confirmar as datas: o checkpoint é 10/12, a Mostra é 14/12, e o artigo vence 17/12, depois da Mostra.
- [ ] Cortar para caber em 2 páginas no modelo oficial.
- [ ] Fazer os commits iniciais antes do envio (o histórico é avaliado).
