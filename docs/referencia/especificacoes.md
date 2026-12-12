# Especificações técnicas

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

## Memória e vídeo

| Recurso | Capacidade / formato |
|---|---|
| ROM | 4 KiB × 8 |
| RAM | 8 KiB × 8 |
| VRAM | 2 KiB × 8 |
| Texto VGA | 40×30 caracteres em 640×480 |
| Fonte | glifos 8×8 ampliados 2× |

## E/S

| Recurso | Implementação |
|---|---|
| UART | TX/RX, padrão do topo 50 MHz / 9600 baud |
| GPIO | 8 bits de entrada e 8 bits de saída |
| PS/2 | receptor de scancode set 2, dados brutos |
| Áudio | saída de 8 bits para DAC R-2R |
| Painel | MAR 16 bits, dados 8 bits, estado 4 bits e HALT |

## Síntese registrada

Uma compilação anterior do projeto principal registrou 868 elementos lógicos, 394 registradores, 147 Kbit de memória, 67 pinos e Fmax aproximada de 65 MHz. O kit possui relatórios próprios em `hw/kit/output_files`; use o relatório correspondente ao `.qsf` que foi compilado.

Esses números são referências de uma execução do Quartus. Depois de modificar HDL, pinagem ou ROM, gere novos relatórios antes de publicar uma especificação atualizada.
