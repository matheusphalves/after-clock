# Proposta — Projeto Garagem: do bit ao jogo

> Rascunho dos 13 campos. O envio é em PDF de 1 a 2 páginas (modelo `modelo_proposta_garagem.docx`), até 23h59 de 29/10/2026.
> Trechos entre `[colchetes]` são dados que só o aluno pode confirmar. A seção final **não vai no PDF**.

---

## 1. Nome da máquina e do aluno
**After Clock** — micro de garagem de 8 bits.
Autor: **Matheus Phelipe Alves Pinto** (individual).

## 2. Ideia em uma frase
Um micro dos anos 80 projetado do zero em FPGA — CPU própria em VHDL, **painel frontal estilo Altair que mostra o ciclo de máquina ao vivo** e um monitor acessado pelo **terminal serial do notebook** — que recebe programas pela serial e roda um **Snake** escrito e alterado ao vivo pelo próprio aluno.

## 3. Plataforma e justificativa
**Kit didático com FPGA Cyclone IV E EP4CE6E22C8N** (50 MHz, RS232, 4 LEDs, teclas, flash de configuração), com **CPU de 8 bits descrita em VHDL** pelo aluno, evoluída a partir do SAP-1 de Malvino & Brown.
Motivos: (a) continuidade direta do SAP-1 estudado; (b) a CPU é minha e a arquitetura pode ser desenhada em função do sistema operacional e do jogo; (c) o kit já traz a serial, e a PCB de expansão traz o que ele não tem (painel frontal e áudio); (d) permite simulação completa antes do hardware.
*Pedido de aprovação por escrito: CPU própria em HDL no kit FPGA (conforme a tabela de plataformas).*

## 4. Como será implementada
**Fase 1 (objetivo):** a máquina conversa com o notebook pela **serial** (RS232 do kit), que faz o papel de teclado e tela. **Fase 2 (opcional, só se sobrar tempo):** vídeo VGA de texto e teclado PS/2 do próprio kit, já descritos em VHDL.

```
 ┌────────────────────── FPGA ───────────────────────┐
 │ CPU 8 bits: PC · MAR · IR · A · B · HL · SP · ULA │
 │ unidade de controle (FSM)                         │
 │ barramento: dados de 8 bits, endereços de 16      │
 │ ROM 4 KB · RAM 8 KB · E/S: UART · GPIO · áudio    │
 │ (fase 2: VGA de texto · PS/2)                     │
 └────────┬────────────────────────────┬─────────────┘
   RS232 (kit) ↔ terminal              cabeçalhos ↔ PCB de expansão:
   do notebook                         painel frontal · áudio
```

**Estado atual:** a **CPU v2** (dados de 8 bits, **endereços de 16 bits**, ponteiro HL, pilha com `CALL`/`RET`/`PUSH`/`POP`, deslocamentos) está em VHDL, com 16 testbenches passando no Questa e um autoteste na ROM que roda do reset ao `HLT` no computador completo. Sintetiza no EP4CE6 com 14% dos elementos lógicos e 53% da memória. A **CPU v1** (8 bits de endereço) fica como plano B. Faltam: bootloader, monitor e jogo, os pinos da placa e a PCB de expansão.

**Mapa de memória:** ROM 4 KB em `0x0000–0x0FFF` (bootloader, monitor, tabela de chamadas de sistema; vetor de reset em `0x0000`); RAM 8 KB em `0x4000–0x5FFF` (programas, dados e pilha); E/S em `0xF000–0xF007` (UART dados/status, GPIO, áudio; PS/2 e vídeo na fase 2). A decodificação compara os bits altos do endereço e liga um alvo por vez.
**Clock:** 50 MHz do kit, **um único domínio**. Sem barramento three-state interno (não recomendado em FPGA).

## 5. Bootloader
Fica na **ROM interna da FPGA**, gravada na flash do kit (modo AS), de modo que a máquina inicia sozinha ao ligar. Ao sair do reset (PC = `0x0000`): inicializa a pilha, a UART e o GPIO, escreve um banner no terminal e entrega o controle ao monitor. Os programas são carregados **pela serial**: um protocolo simples (endereço, tamanho, dados e checksum) copia a imagem para a RAM. *(Fallback: copiar uma imagem da ROM para a RAM e saltar para ela.)*

## 6. Sistema operacional
Monitor monotarefa, **escrito em assembly da minha CPU**, com montador próprio em Python. Comandos: `L` carregar programa pela serial, `G` executar, `D` despejar memória, `M` alterar memória, `?` ajuda. Chamadas de sistema por `CALL` a uma tabela de saltos fixa na ROM: `putc`, `getc`, `puts`, `gotoxy` (por sequências ANSI do terminal), `tone`, `delay`.

## 7. O que vai rodar
**Snake em modo texto no terminal do notebook**, controlado pelas setas do teclado do notebook (ou WASD), com efeitos sonoros, escrito pelo aluno em assembly. O que o torna especial: roda numa CPU criada por mim e, na demonstração, **altero uma linha do jogo (por exemplo a velocidade ou o caractere da cobra), reenvio pela serial em segundos e o efeito aparece na hora**, com o painel frontal mostrando o ciclo de busca-execução.

## 8. Entrada e saída
- **Teclado e tela:** terminal do notebook, pela **serial RS232** do kit (carregador, monitor e jogo). Na fase 2: PS/2 e VGA do kit.
- **Som:** DAC R-2R na PCB de expansão (o kit só tem buzzer de 1 bit).
- **Painel frontal:** LEDs de endereço, dados e estado, chaves RUN/STEP/RESET.

## 9. Placa de circuito impresso
**Placa de expansão** ligada aos cabeçalhos do kit, com: painel frontal (29 LEDs com resistores: 16 de endereço, 8 de dados, 4 de estado e 1 de HALT; chave RUN/STEP; reset) e estágio de áudio (DAC R-2R e amplificador pequeno com alto-falante). Lógica de 3,3 V, alimentação de 5 V apenas; sem rede elétrica. Ferramenta: **KiCad** (esquemático e layout, 2 camadas, componentes *through-hole*). Produção: encomendada a um fabricante [a definir]. O protótipo em protoboard vem antes, para o checkpoint.

## 10. Lista de componentes e custo (estimativas a validar; preços de lojas nacionais pesquisados em 26/10/2026, sem frete)
| Item | Onde | Custo estimado |
|---|---|---|
| Kit FPGA EP4CE6 com USB Blaster (já comprado; entrega prevista 09 a 19/11) | AliExpress | R$ 300 |
| Adaptador USB–RS232 com DB9 (null-modem só se necessário) | nacional | cerca de R$ 55 |
| PCB de expansão (fabricação e envio) | [fabricante] | [R$ 50 a 200] |
| 2 protoboards, jumpers, 29 LEDs e resistores, chaves, botões, DAC R-2R, módulo PAM8403, alto-falante | nacional | R$ 120 a 200 |
| **Total estimado** | | **R$ 525 a 755** |

## 11. Cronograma
| Data | Marco |
|---|---|
| até 29/10 | proposta enviada; repositório Git organizado; aprovação da CPU própria |
| 30/10 a 8/11 | (kit em trânsito) montador, bootloader, monitor e carregador em simulação; esquemático da PCB |
| 9 a 19/11 | chega o kit; fecha-se o pinout; autoteste na placa (LEDs) e eco pela serial; **encomenda da PCB (até ~16/11, se os cabeçalhos estiverem confirmados)** |
| 20/11 a 9/12 | bootloader e monitor na placa; Snake, painel frontal na protoboard, som |
| **10/12** | **checkpoint**: protótipo em protoboard funcionando |
| **14/12** | Mostra Garagem |
| **17/12, 18h** | artigo e documentação |

*Fase 2 (VGA e PS/2): só se houver folga depois do checkpoint; caso contrário, trabalho futuro.*

## 12. Riscos e plano B
| Risco | Plano B |
|---|---|
| Kit atrasa (previsto até 19/11) ou chega com defeito; sem pinout do vendedor | adiantar o software em simulação (Questa); pedir o esquemático ao vendedor; emprestar uma placa; evidência em vídeo |
| CPU v2 apresenta problema na placa real (tempo, pinos, memória) | a v1 (endereços de 8 bits) já está pronta e testada: seguir com ela, terminal serial e painel frontal, com jogo menor; decisão até ~26/11 |
| PCB atrasa ou vem com defeito (2 a 4 semanas; encomenda tardia pode não chegar à Mostra) | apresentar a versão em protoboard |
| Bytes perdidos na serial (receptor de 1 byte, sem fila) | conferir o RX durante o envio, usar teclas simples ou acrescentar um FIFO pequeno em VHDL |
| Carga pela serial falha | ROM com a imagem fixa e recompilação, como fallback da demo |
| Falha do notebook na demonstração | segundo computador com o terminal configurado |
| USB Blaster sem driver ou permissão no Linux | regra `udev` ou outro computador para gravar |

## 13. Como vou testar
- **Simulação (já em uso):** 16 testbenches em VHDL no Questa (por módulo, de sistema e do topo); **testes de mutação** (15 defeitos injetados na unidade de controle, todos detectados); síntese no Quartus com folga em 50 MHz (Fmax ≈ 65 MHz). O monitor e o carregador serão testados em simulação com um testbench que envia caracteres pela UART.
- **Hardware:** autoteste na ROM com marcadores nos LEDs; eco pela serial com o notebook; análise de tempo do Quartus; [Signal Tap, se disponível na edição Lite]; teste da PCB por continuidade e inspeção visual antes de ligar.
- **Orçamento de tempo:** de 5 a 16 ciclos por instrução (medidos no VHDL) a 50 MHz, alguns milhões de instruções por segundo, o que dá folga para o jogo.
- **Repositório:** commits regulares, README com passos para reproduzir.

---

## Pendências antes de enviar (remover esta seção do PDF)

- [x] Nome do aluno preenchido. [ ] Confirmar o nome da máquina (After Clock).
- [x] Decisões: sem joystick; terminal serial primeiro, VGA e PS/2 na fase 2.
- [ ] Preencher os `[colchetes]`: loja e valor pago do kit, fabricante e preços da PCB, Signal Tap.
- [ ] Pedir ao professor, por escrito, (a) a aprovação da CPU própria em VHDL no kit FPGA, (b) se o terminal serial do notebook é aceito como entrada e saída principal e (c) confirmar as datas: o checkpoint é 10/12, a Mostra é 14/12, e o artigo vence 17/12, depois da Mostra.
- [ ] Conferir o tamanho: este texto ainda precisa ser colocado no modelo oficial e medido em 2 páginas.
- [ ] Fazer os commits iniciais antes do envio (o histórico é avaliado).
