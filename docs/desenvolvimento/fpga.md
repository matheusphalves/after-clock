# Implementação na FPGA

## Projeto principal

Abra `hw/after-clock-hw.qpf` no Quartus Prime Lite 25.1. O topo é `after_clock_hw_top` e inclui a CPU v2, UART, GPIO, painel e a ROM de autoteste `v2/memory/rom_image_pkg.vhd`. As portas de VGA, PS/2 e áudio permanecem no HDL, mas não fazem parte da montagem física planejada.

```bash
cd hw
quartus_sh --flow compile after-clock-hw
```

O projeto foi sintetizado anteriormente com aproximadamente 868 elementos lógicos, 147 Kbit de memória e frequência máxima em torno de 65 MHz. Esses números são resultados de uma compilação específica, não uma garantia para alterações futuras.

## Kit

O projeto `hw/kit/after_clock_kit.qpf` usa uma imagem de bring-up com autoteste, música e piano. Para o sistema operacional, gere a ROM e compile a revisão correspondente:

```bash
python3 sw/tools/build_sistema.py
cd hw/kit
quartus_sh --flow compile after_clock_sistema
```

A revisão `after_clock_sistema.qsf` inclui `rom_sistema_pkg.vhd` e o topo `after_clock_kit_top`.

## Programação temporária

```bash
cd hw/kit
quartus_pgm -c "USB-Blaster" -m jtag \
  -o "p;output_files/after_clock_sistema.sof"
```

A gravação JTAG perde-se ao desligar a placa. A geração de `.pof` e o uso da flash dependem da configuração do kit e devem ser tratados como uma etapa separada.

## Programação permanente (AS/flash)

A programação AS grava o sistema na memória de configuração EPCS16. Isso faz o computador iniciar o
`after_clock_sistema` depois de um desligamento, mas **apaga o programa de fábrica da placa**. Use este passo
somente depois de decidir que o programa de fábrica não será mais necessário.

O cabo flat do USB-Blaster não pode ser movido com a placa ligada:

1. desligue a placa;
2. retire o cabo do conector **JTAG**;
3. conecte-o ao conector **AS**, respeitando o pino 1 e a chave mecânica;
4. ligue a placa;
5. execute:

```bash
cd /home/math/dev/ifsp/after-clock
export PATH=$HOME/altera_lite/25.1std/quartus/bin:$PATH
quartus_pgm -c "USB-Blaster" -m as \
  -o "p;hw/kit/output_files/after_clock_sistema.pof"
```

O arquivo `.pof` é gerado junto com a revisão do kit. A operação bem-sucedida informa o dispositivo `EPCS16`,
lê o silicon ID e termina com `Successfully performed operation(s)`.

Depois da gravação:

1. desligue a placa;
2. se precisar usar JTAG novamente, mova o cabo de AS para JTAG com a placa desligada;
3. ligue a placa e use o `.sof` para testes temporários.

Não use `jtagconfig` como teste de conexão enquanto o cabo estiver no AS: a cadeia JTAG pode aparecer como
`JTAG chain broken`, porque o cabo está no conector de programação serial ativo.


As atribuições de pinos existentes nos `.qsf` podem incluir portas opcionais herdadas do topo HDL. Elas não significam que VGA, PS/2 ou áudio serão montados. Antes da compilação final da montagem física, use apenas a pinagem de UART, GPIO e painel frontal e mantenha as portas opcionais sem conexão externa.
