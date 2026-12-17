# Especificações técnicas

<div class="grid cards" markdown>

-   :material-book-alphabet: __Glossário__

    ---

    Termos usados no projeto, de A a Z.

    [:octicons-arrow-right-24: Glossário](glossario.md)

-   :material-help-circle: __Perguntas frequentes__

    ---

    Dúvidas comuns sobre a máquina e o fluxo.

    [:octicons-arrow-right-24: Perguntas frequentes](faq.md)

</div>

## CPU v2

| Item | Valor |
|---|---|
| Dados | 8 bits |
| Endereços | 16 bits |
| Clock do topo | 50 MHz |
| Reset | síncrono, ativo em `1` internamente |
| Instruções | 1 a 3 bytes |
| Registradores principais | `A`, `B`, `HL`, `SP`, `PC`, `MAR`, `IR` |
| Flags | `Z`, `C`, `N`, `V` |
| Interrupções | não implementadas |

## Memória e blocos opcionais do HDL

A montagem física usa ROM, RAM, UART, GPIO e painel frontal. VRAM, vídeo VGA, PS/2 e áudio permanecem descritos abaixo porque estão implementados no HDL, mas não serão montados.

| Recurso | Capacidade / formato |
|---|---|
| ROM | 4 KiB × 8 |
| RAM | 8 KiB × 8 |
| VRAM | 2 KiB × 8; **opcional no HDL** |
| Texto VGA | 40×30 caracteres em 640×480; **opcional no HDL** |
| Fonte | glifos 8×8 ampliados 2×; **opcional no HDL** |

## E/S

| Recurso | Implementação |
|---|---|
| UART | TX/RX, padrão do topo 50 MHz / 9600 baud; **montagem física** |
| GPIO | 8 bits de entrada e 8 bits de saída; **montagem física** |
| PS/2 | receptor de scancode set 2, dados brutos; **opcional no HDL** |
| Áudio | saída de 8 bits para DAC R-2R; **opcional no HDL** |
| Painel | MAR 16 bits, dados 8 bits, estado 4 bits e HALT; **montagem física** |

## Síntese registrada

Uma compilação anterior do projeto principal registrou 868 elementos lógicos, 394 registradores, 147 Kbit de memória, 67 pinos e Fmax aproximada de 65 MHz. O kit possui relatórios próprios em `hw/kit/output_files`; use o relatório correspondente ao `.qsf` que foi compilado.

Esses números são referências de uma execução do Quartus. Depois de modificar HDL, pinagem ou ROM, gere novos relatórios antes de publicar uma especificação atualizada.
