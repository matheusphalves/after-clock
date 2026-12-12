# Roteiro

## Concluído ou implementado

- CPU v2 com espaço de endereços de 16 bits.
- ROM, RAM, VRAM e decodificador de endereços.
- UART, GPIO e painel frontal integrados ao perfil físico.
- Blocos de VGA, PS/2 e áudio mantidos no HDL para simulação e futuras variantes, mas fora da montagem física.
- Painel frontal com execução livre e passo a passo.
- Montador e autoteste da ISA.
- BIOS, bootloader, monitor e aplicativos residentes em simulação.
- Projetos Quartus para o topo principal, bring-up e kit.

## Próximas verificações

- Recompilar e gravar a imagem do sistema na placa-alvo.
- Validar eletricamente o painel frontal, UART, GPIO e os sinais compartilhados com a expansão.
- Decidir se a CPU v1 deve continuar sendo distribuída como simulador educacional separado.
- Acrescentar testes de casos de saturação e comportamento de overrun dos periféricos.

O roteiro deve ser atualizado junto com os `.qsf`, testbenches e scripts. Uma tarefa só é considerada concluída quando o teste correspondente deixa um resultado reproduzível.
