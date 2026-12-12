# Objetivos e recursos

## Objetivos

- Construir uma CPU simples o bastante para ser entendida ciclo a ciclo.
- Relacionar lógica digital, HDL, assembly, sistema operacional e FPGA em um único projeto.
- Expor sinais internos em um painel frontal, com execução livre ou passo a passo.
- Oferecer uma plataforma pequena para experiências com UART, GPIO e painel frontal. O HDL mantém implementações opcionais de VGA, PS/2 e áudio para estudo e futuras variantes.
- Manter a implementação verificável por simulação e por programas de autoteste.

## Recursos da CPU v2

- Dados de 8 bits e espaço de endereços de 16 bits.
- Registradores `A`, `B`, `HL`, `SP`, `PC`, `MAR` e uma instrução corrente de três bytes.
- ULA com soma, subtração, comparação, operações lógicas e deslocamentos.
- Flags `Z`, `C`, `N` e `V`.
- Pilha descendente com `PUSH`, `POP`, `CALL` e `RET`.
- Instruções de acesso direto e indireto por `HL`.
- Unidade de controle como FSM de Moore, com memória síncrona de latência de um ciclo.
- Opcode desconhecido tratado como `NOP`.

## Recursos da montagem física

- ROM de 4 KiB e RAM de 8 KiB.
- UART a 9600 baud com registradores de status.
- GPIO de entrada e saída.
- Painel com MAR, barramento de dados, estado da FSM e indicação de `HLT`.

## Blocos opcionais do HDL

Os blocos abaixo estão implementados e podem ser simulados, mas não serão instalados na montagem física planejada:

- Receptor PS/2 com scancodes brutos do conjunto 2.
- VGA 640×480, texto 40×30 e três bits de cor.
- Saída de áudio de 8 bits para DAC R-2R.

!!! note
    A E/S é consultada por *polling*. Não há interrupções nem fila para bytes recebidos; se dois bytes chegarem antes de uma leitura, o mais recente prevalece.
