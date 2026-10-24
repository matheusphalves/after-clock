/* Dados da CPU v2 (hw/v2): ISA, E/S e cartões da aba "Componentes VHDL".
 * A ISA e os ciclos vêm de notes/isa-v2.md (ciclos medidos no VHDL). */
window.V2 = {
  // [opcode, mnemônico, bytes, efeito, flags, ciclos]
  isa: [
    ['00', 'NOP', 1, 'nada', '', '5'],
    ['01', 'HLT', 1, 'para a CPU até o reset', '', '—'],
    ['02', 'LDA (HL)', 1, 'A ← [HL]', '', '7'],
    ['03', 'STA (HL)', 1, '[HL] ← A', '', '6'],
    ['04', 'LDB (HL)', 1, 'B ← [HL]', '', '7'],
    ['05', 'INC HL', 1, 'HL ← HL + 1', '', '5'],
    ['06', 'DEC HL', 1, 'HL ← HL − 1', '', '5'],
    ['07', 'PUSH A', 1, 'SP ← SP − 1; [SP] ← A', '', '7'],
    ['08', 'POP A', 1, 'A ← [SP]; SP ← SP + 1', '', '7'],
    ['09', 'RET', 1, 'PC ← pop16 (baixo, depois alto)', '', '10'],
    ['0A', 'MOV B,A', 1, 'B ← A', '', '5'],
    ['20', 'ADD', 1, 'A ← A + B', 'Z C N V', '5'],
    ['21', 'SUB', 1, 'A ← A − B', 'Z C N V', '5'],
    ['22', 'CMP', 1, 'calcula A − B só para as flags (A não muda)', 'Z C N V', '5'],
    ['23', 'AND', 1, 'A ← A and B', 'Z C N V', '5'],
    ['24', 'OR', 1, 'A ← A or B', 'Z C N V', '5'],
    ['25', 'XOR', 1, 'A ← A xor B', 'Z C N V', '5'],
    ['26', 'NOT', 1, 'A ← not A', 'Z C N V', '5'],
    ['27', 'SHL', 1, 'A ← A << 1; C = bit 7 antigo', 'Z C N V', '5'],
    ['28', 'SHR', 1, 'A ← A >> 1 (entra 0); C = bit 0 antigo', 'Z C N V', '5'],
    ['40', 'LDI A,n', 2, 'A ← n', '', '7'],
    ['41', 'LDI B,n', 2, 'B ← n', '', '7'],
    ['80', 'LDA end', 3, 'A ← [end]', '', '12'],
    ['81', 'STA end', 3, '[end] ← A', '', '11'],
    ['82', 'LDB end', 3, 'B ← [end]', '', '12'],
    ['83', 'LDI HL,nn', 3, 'HL ← nn', '', '10'],
    ['84', 'LDI SP,nn', 3, 'SP ← nn', '', '10'],
    ['90', 'JMP end', 3, 'PC ← end', '', '10'],
    ['91', 'JZ end', 3, 'salta se Z = 1', '', '10'],
    ['92', 'JNZ end', 3, 'salta se Z = 0', '', '10'],
    ['93', 'JC end', 3, 'salta se C = 1', '', '10'],
    ['94', 'JN end', 3, 'salta se N = 1', '', '10'],
    ['98', 'CALL end', 3, 'push16(PC); PC ← end', '', '16']
  ],
  // [endereço, nome, leitura, escrita]
  io: [
    ['0xF000', 'UART_DATA', 'último byte recebido (e limpa RX_VALID e FRAMING_ERROR)', 'envia o byte, se TX_READY = 1'],
    ['0xF001', 'UART_STATUS', 'bit0 RX_VALID · bit1 TX_READY · bit2 FRAMING_ERROR', 'ignorada'],
    ['0xF002', 'GPIO_IN', 'teclas e chaves (sincronizadas)', 'ignorada'],
    ['0xF003', 'GPIO_OUT', 'valor atual dos LEDs', 'define os LEDs'],
    ['0xF004', 'PS2_DATA', 'último scancode (e limpa PS2_VALID e PS2_ERROR)', 'ignorada'],
    ['0xF005', 'PS2_STATUS', 'bit0 PS2_VALID · bit1 PS2_ERROR', 'ignorada'],
    ['0xF006', 'AUDIO', 'valor atual do DAC', 'define o DAC de 8 bits'],
    ['0xF007', 'VIDEO_CTRL', 'bit7 VBLANK · bits 5:0 = {fundo, texto}', 'bits 2:0 cor do texto · 5:3 cor do fundo']
  ]
};

window.COMPONENTS_V2 = [
  {
    id: 'pc16', group: 'CPU', name: 'PC16 — contador de programa de 16 bits', file: 'hw/v2/cpu/program_counter16.vhd', test: 'tb_datapath_v2',
    role: 'Guarda o endereço de 16 bits da próxima instrução. Agora também pode ser <b>carregado por bytes</b>, para o <code>RET</code>.',
    analogy: 'O marcador de página, agora de um livro com 65.536 páginas.',
    ports: [
      ['clk', 'in', 1, 'clock'], ['reset', 'in', 1, 'PC ← 0x0000 (síncrono, ativo em ‘1’)'],
      ['inc', 'in', 1, 'PC ← PC + 1 (dá a volta de 0xFFFF para 0x0000)'],
      ['load16', 'in', 1, 'PC ← load16_value (JMP, Jcc tomado, CALL)'], ['load16_value', 'in', 16, 'destino do salto (imediato do IR)'],
      ['load_lo, load_hi', 'in', 2, 'carregam só o byte baixo ou alto de PC com load_byte (RET)'], ['load_byte', 'in', 8, 'byte vindo do DBUS'],
      ['pc_value', 'out', 16, 'valor atual (vai ao ADDR_MUX e, por bytes, ao DBUS)']
    ],
    how: `<p>Prioridade: <em>reset</em> &gt; <em>load16</em> &gt; <em>load_lo/hi</em> &gt; <em>inc</em>. O <code>RET</code> desempilha dois bytes: o baixo entra com <code>load_lo</code> e o alto com <code>load_hi</code>, em ciclos diferentes — por isso a carga por bytes.</p>
          <p>Na v2 não há mais <code>*_out_enable</code>: quem decide se o PC fala no barramento é o <code>BUS_SEL</code> (fontes <code>PC_LO</code> e <code>PC_HI</code>, usadas pelo <code>CALL</code> para empilhar o endereço de retorno).</p>`,
    code: `if reset = '1' then
    pc_reg <= (others => '0');
elsif load16 = '1' then
    pc_reg <= unsigned(load16_value);
elsif load_lo = '1' or load_hi = '1' then
    if load_lo = '1' then
        pc_reg(7 downto 0) <= unsigned(load_byte);
    end if;
    if load_hi = '1' then
        pc_reg(15 downto 8) <= unsigned(load_byte);
    end if;
elsif inc = '1' then
    pc_reg <= pc_reg + 1;
end if;`
  },
  {
    id: 'mar16', group: 'CPU', name: 'MAR16 — registrador de endereço de 16 bits', file: 'hw/v2/cpu/memory_address_register16.vhd', test: 'tb_datapath_v2',
    role: 'Segura o endereço de 16 bits enquanto a memória responde. Recebe o endereço já escolhido pelo ADDR_MUX.',
    analogy: 'O post-it com o endereço, agora com 4 dígitos hexadecimais.',
    ports: [['clk', 'in', 1, 'clock'], ['reset', 'in', 1, 'zera o MAR'], ['mar_load', 'in', 1, 'captura mar_in'],
            ['mar_in', 'in', 16, 'endereço vindo do ADDR_MUX'], ['mar_addr', 'out', 16, 'vai às memórias, ao decodificador e aos LEDs do painel']],
    how: `<p>Registrador simples. Como o endereço agora tem 16 bits, ele <b>não passa mais pelo DBUS de 8 bits</b>: vem pelo caminho próprio do <code>ADDR_MUX</code>. A saída também alimenta os 16 LEDs de endereço do painel frontal.</p>`,
    code: `if rising_edge(clk) then
    if reset = '1' then
        mar_reg <= (others => '0');
    elsif mar_load = '1' then
        mar_reg <= mar_in;
    end if;
end if;
mar_addr <= mar_reg;`
  },
  {
    id: 'ir3', group: 'CPU', name: 'IR3 — registrador de instrução de 1 a 3 bytes', file: 'hw/v2/cpu/instruction_register3.vhd', test: 'tb_datapath_v2',
    role: 'Guarda o opcode e até dois bytes de operando, carregados em momentos diferentes à medida que são lidos.',
    analogy: 'A receita aberta na bancada: título, depois o primeiro ingrediente, depois o segundo.',
    ports: [['clk', 'in', 1, 'clock'], ['reset', 'in', 1, 'zera tudo'],
            ['load_opcode, load_imm_lo, load_imm_hi', 'in', 3, 'qual byte capturar'], ['instruction_data', 'in', 8, 'byte do DBUS'],
            ['opcode', 'out', 8, 'vai à unidade de controle'], ['imm_lo', 'out', 8, 'imediato de 8 bits (fonte IMM_LO do mux)'],
            ['imm16', 'out', 16, '{imm_hi, imm_lo}: endereço ou destino de 16 bits']],
    how: `<p>Os dois bytes de operando formam o imediato de 16 bits em <b>little-endian</b> (baixo primeiro). O <code>imm16</code> alimenta direto o PC (saltos), o HL e o SP (<code>LDI HL/SP</code>) e o ADDR_MUX (<code>LDA/STA end</code>), sem passar pelo DBUS.</p>`,
    code: `if load_opcode = '1' then opcode_reg <= instruction_data; end if;
if load_imm_lo = '1' then lo_reg     <= instruction_data; end if;
if load_imm_hi = '1' then hi_reg     <= instruction_data; end if;
...
imm16 <= hi_reg & lo_reg;`
  },
  {
    id: 'hl', group: 'CPU', name: 'HL — ponteiro de 16 bits', file: 'hw/v2/cpu/register_hl.vhd', test: 'tb_datapath_v2',
    role: 'Par de registradores usado como ponteiro: <code>LDA (HL)</code>, <code>STA (HL)</code>, <code>LDB (HL)</code>, com <code>INC HL</code> e <code>DEC HL</code>.',
    analogy: 'O dedo que percorre uma lista: aponta para um item e anda um passo de cada vez.',
    ports: [['clk', 'in', 1, 'clock'], ['reset', 'in', 1, 'HL ← 0x0000'], ['load16', 'in', 1, 'HL ← value16'], ['value16', 'in', 16, 'vem do imm16 do IR'],
            ['inc, dec', 'in', 2, 'HL ← HL ± 1'], ['hl', 'out', 16, 'vai ao ADDR_MUX']],
    how: `<p>É isto que permite <b>laços sobre memória</b> (copiar um bloco, percorrer uma string, preencher a tela): em vez de escrever um endereço fixo em cada instrução, o programa move o ponteiro. O carry entre os bytes é automático (<code>0x40FF + 1 = 0x4100</code>).</p>`,
    code: `if reset = '1' then
    hl_reg <= (others => '0');
elsif load16 = '1' then
    hl_reg <= unsigned(value16);
elsif inc = '1' then
    hl_reg <= hl_reg + 1;
elsif dec = '1' then
    hl_reg <= hl_reg - 1;
end if;`
  },
  {
    id: 'sp', group: 'CPU', name: 'SP — ponteiro de pilha', file: 'hw/v2/cpu/stack_pointer.vhd', test: 'tb_datapath_v2',
    role: 'Aponta para o topo da pilha, usada por <code>PUSH</code>, <code>POP</code>, <code>CALL</code> e <code>RET</code>.',
    analogy: 'Uma pilha de pratos: só se mexe no de cima, e ela cresce para baixo na memória.',
    ports: [['RESET_VALUE', 'in', 0, 'generic: valor após o reset (0x6000)'], ['clk', 'in', 1, 'clock'], ['reset', 'in', 1, 'SP ← RESET_VALUE'],
            ['load16, value16', 'in', 17, 'LDI SP,nn'], ['inc, dec', 'in', 2, 'POP / PUSH'], ['sp', 'out', 16, 'vai ao ADDR_MUX']],
    how: `<p>Reset em <code>0x6000</code>, um endereço acima do fim da RAM (<code>0x5FFF</code>), de modo que o primeiro <code>PUSH</code> grava em <code>0x5FFF</code>. <code>PUSH</code> decrementa e depois grava; <code>POP</code> lê e depois incrementa.</p>
          <p>O <code>CALL</code> empilha o endereço de retorno em duas gravações (alto em <code>SP−1</code>, baixo em <code>SP−2</code>), e o <code>RET</code> desfaz na ordem inversa. Na memória fica em little-endian.</p>`,
    code: `if reset = '1' then
    sp_reg <= unsigned(RESET_VALUE);
elsif load16 = '1' then
    sp_reg <= unsigned(value16);
elsif inc = '1' then
    sp_reg <= sp_reg + 1;
elsif dec = '1' then
    sp_reg <= sp_reg - 1;
end if;`
  },
  {
    id: 'amux', group: 'CPU', name: 'ADDR_MUX — escolha do endereço', file: 'hw/v2/cpu/addr_mux.vhd', test: 'tb_datapath_v2',
    role: 'Escolhe de onde vem o endereço de 16 bits que entra no MAR: PC, HL, SP ou o imediato do IR.',
    analogy: 'Um seletor de quatro chaves: “qual lista eu vou consultar agora?”',
    ports: [['addr_sel', 'in', 2, '00 PC · 01 HL · 10 SP · 11 IMM16'], ['pc, hl, sp, imm16', 'in', 64, 'as quatro fontes de 16 bits'], ['addr_out', 'out', 16, 'endereço escolhido']],
    how: `<p>Lógica combinacional pura. Existe porque o DBUS tem só 8 bits: endereços de 16 bits ganham um caminho <b>próprio</b>, em paralelo ao de dados. Por exemplo: a busca usa <code>PC</code>; <code>LDA (HL)</code> usa <code>HL</code>; <code>PUSH</code> usa <code>SP</code>; <code>LDA 0x4000</code> usa <code>IMM16</code>.</p>`,
    code: `with addr_sel select
    addr_out <= pc    when ADDR_PC,
                hl    when ADDR_HL,
                sp    when ADDR_SP,
                imm16 when others; -- ADDR_IMM`
  },
  {
    id: 'alu2', group: 'CPU', name: 'ALU_V2 — ULA com deslocamentos', file: 'hw/v2/cpu/alu_v2.vhd', test: 'tb_datapath_v2',
    role: 'Soma, subtrai, AND, OR, XOR, NOT e, novidade, <b>SHL</b> e <b>SHR</b> (deslocamentos de 1 bit).',
    analogy: 'A mesma calculadora, com duas teclas novas para multiplicar e dividir por 2.',
    ports: [['a_value, b_value', 'in', 16, 'operandos A e B'], ['alu_op', 'in', 3, 'operação (000 a 111, todos os códigos usados)'],
            ['clk, clear', 'in', 2, 'clock; zera as flags'], ['flags_write', 'in', 1, 'grava as flags'],
            ['result', 'out', 8, 'resultado combinacional (fonte ALU do mux)'], ['flag_zero/carry/negative/overflow', 'out', 4, 'Z, C, N, V registradas']],
    how: `<div class="tbl-wrap"><table><tr><th>alu_op</th><th>000</th><th>001</th><th>010</th><th>011</th><th>100</th><th>101</th><th>110</th><th>111</th></tr>
          <tr><th>operação</th><td>ADD</td><td>SUB e CMP</td><td>AND</td><td>OR</td><td>XOR</td><td>NOT A</td><td>SHL</td><td>SHR</td></tr></table></div>
          <p>Em <code>SHL</code> o carry é o bit 7 que saiu; em <code>SHR</code>, o bit 0. Deslocar à esquerda multiplica por 2; à direita, divide por 2 (sem sinal). Não há mais <code>bus_out</code>: o <code>result</code> vai direto ao BUS_MUX, escolhido pelo <code>BUS_SEL</code>.</p>`,
    code: `when "110" => res := a_value(6 downto 0) & '0'; c := a_value(7); -- SHL
when others => res := '0' & a_value(7 downto 1); c := a_value(0); -- SHR`
  },
  {
    id: 'mux2', group: 'CPU', name: 'BUS_MUX_V2 + bus_sel_v2_pkg', file: 'hw/v2/cpu/bus_mux_v2.vhd · hw/v2/cpu/bus_sel_v2_pkg.vhd', test: 'tb_datapath_v2',
    role: 'Escolhe quem fala no barramento de dados de 8 bits (DBUS), agora entre <b>9 fontes</b>.',
    analogy: 'O mesmo moderador da reunião, com duas cadeiras novas: o PC (em duas metades) e a VRAM.',
    ports: [['bus_sel', 'in', 4, 'qual fonte (tabela abaixo)'], ['pc_lo, pc_hi, a_value, alu_res, rom_data, ram_data, vram_data, io_rdata, imm_lo', 'in', 72, 'as 9 fontes de 8 bits'], ['dbus', 'out', 8, 'o barramento compartilhado']],
    how: `<div class="tbl-wrap"><table><tr><th>bus_sel</th><th>0</th><th>1</th><th>2</th><th>3</th><th>4</th><th>5</th><th>6</th><th>7</th><th>8</th><th>9</th><th>10–15</th></tr>
          <tr><th>fonte</th><td>nenhuma</td><td>PC_LO</td><td>PC_HI</td><td>A</td><td>ULA</td><td>ROM</td><td>RAM</td><td>VRAM</td><td>E/S</td><td>IMM_LO</td><td>nenhuma (0x00)</td></tr></table></div>
          <p>Combinacional, sem tri-state. Como A e a ULA não têm mais o <code>*_out_enable</code>, o <code>BUS_SEL</code> sozinho decide a fonte (basta um sinal, em vez de dois).</p>`,
    code: `with bus_sel select
    dbus <= pc_lo     when BUS_PC_LO,
            pc_hi     when BUS_PC_HI,
            a_value   when BUS_A,
            alu_res   when BUS_ALU,
            rom_data  when BUS_ROM,
            ram_data  when BUS_RAM,
            vram_data when BUS_VRAM,
            io_rdata  when BUS_IO,
            imm_lo    when BUS_IMM_LO,
            x"00"     when others;`
  },
  {
    id: 'cu2', group: 'CPU', name: 'Unidade de controle v2 + isa_v2_pkg', file: 'hw/v2/cpu/control_unit_v2.vhd · hw/v2/cpu/isa_v2_pkg.vhd', test: 'tb_cpu_system_v2 (autoteste)',
    role: 'O maestro da v2: busca instruções de <b>1 a 3 bytes</b> e executa as 33 instruções, inclusive pilha e chamadas.',
    analogy: 'O regente de uma orquestra maior: mais músicos, mas a mesma partitura de estados.',
    ports: [['clk, reset', 'in', 2, 'clock e reset'], ['ce', 'in', 1, '1 = roda; 0 = congela (passo a passo)'], ['ir_opcode', 'in', 8, 'opcode atual'], ['alu_flags', 'in', 4, '{Z, C, N, V}'],
            ['rom_ce, ram_ce, vram_ce, io_sel', 'in', 4, 'qual memória o decodificador acionou'],
            ['pc_inc, pc_load16, pc_load_lo, pc_load_hi', 'out', 4, 'PC_CTRL'], ['mar_load, addr_sel', 'out', 3, 'MAR_CTRL'], ['load_opcode, load_imm_lo, load_imm_hi', 'out', 3, 'IR_CTRL'],
            ['load_a, load_b', 'out', 2, 'REG_CTRL'], ['alu_op, flags_write', 'out', 4, 'ALU_CTRL'], ['hl_load16, hl_inc, hl_dec', 'out', 3, 'HL_CTRL'],
            ['sp_load16, sp_inc, sp_dec', 'out', 3, 'SP_CTRL'], ['mem_read, mem_write', 'out', 2, 'MEM_CTRL'], ['bus_sel', 'out', 4, 'fonte do DBUS'],
            ['instr_boundary, halted, state_code', 'out', 6, 'observação (painel frontal)']],
    how: `<p>FSM de Moore com 12 estados. A <b>busca</b> é um laço: <code>S_MAR → S_RD → S_LD</code> repetido uma vez por byte; um contador <code>fetch_idx</code> diz se o byte vai para o opcode, o <code>imm_lo</code> ou o <code>imm_hi</code>. O estado <code>S_DEC</code> descobre, pelos 2 bits altos do opcode, se há mais bytes — e já adianta o <code>MAR ← PC</code>.</p>
          <p>Depois, <code>S_EXEC</code> faz o trabalho de 1 ciclo ou inicia as sequências longas em <code>S_X1…S_X6</code> (<code>CALL</code> usa os seis). Detalhes: pilha e cada sequência em <b>Arquitetura</b>.</p>
          <ul><li><b>mem_src</b>: memoriza qual memória respondeu, para selecionar o mux no ciclo seguinte (agora entre ROM, RAM, VRAM e E/S).</li>
          <li><b>ce</b>: com <code>ce = '0'</code> a CU não muda de estado e todas as saídas ficam inativas — é como o painel frontal congela a CPU sem gatear o clock.</li>
          <li>Opcodes indefinidos agem como <code>NOP</code>; <code>HLT</code> trava até o reset.</li></ul>`,
    code: `when S_LD =>
    if fetch_idx = 0 then
        state <= S_DEC;
    elsif fetch_idx = 1 and operand_bytes(ir_opcode) = 2 then
        fetch_idx <= 2;
        state <= S_MAR;
    else
        state <= S_EXEC;
    end if;`
  },
  {
    id: 'step', group: 'CPU', name: 'step_control — passo a passo', file: 'hw/v2/cpu/step_control.vhd', test: 'tb_cpu_system_v2',
    role: 'Controla a execução pelo painel frontal: roda livre, avança <b>um ciclo</b> ou <b>uma instrução</b> a cada aperto de botão.',
    analogy: 'O botão de “quadro a quadro” de um vídeo.',
    ports: [['DEBOUNCE_CYCLES', 'in', 0, 'generic: tempo de debounce (500000 = 10 ms a 50 MHz)'], ['clk, reset', 'in', 2, 'clock e reset'],
            ['run_sw', 'in', 1, '1 = executa livre'], ['instr_mode', 'in', 1, '1 = passo por instrução'], ['step_btn', 'in', 1, 'botão STEP (ativo em ‘1’)'],
            ['instr_boundary', 'in', 1, 'da CU: início de instrução'], ['ce', 'out', 1, 'vai à unidade de controle']],
    how: `<p>Sincroniza as chaves, filtra o botão (debounce) e gera o <code>ce</code> que vai à unidade de controle. <b>Não corta o clock</b>: a FPGA continua com um único domínio de clock e a CPU é apenas “segurada” pela CU.</p>
          <ul><li><b>Por ciclo</b>: cada aperto vira um pulso de <code>ce</code> de exatamente 1 ciclo.</li>
          <li><b>Por instrução</b>: cada aperto libera a CU até ela voltar ao início da próxima instrução (<code>instr_boundary</code>), e para ali.</li></ul>`,
    code: `ce <= '1' when run_s2 = '1'
          or pulse_reg = '1'
          or (active = '1' and not (instr_boundary = '1' and left = '1'))
      else '0';`
  },
  {
    id: 'dec2', group: 'Memória', name: 'Decodificador de endereços v2', file: 'hw/v2/memory/address_decoder_v2.vhd', test: 'tb_memory_v2',
    role: 'Liga <b>um só alvo</b> entre ROM, RAM, VRAM e E/S, olhando o endereço de 16 bits do MAR.',
    analogy: 'O porteiro de um prédio com quatro andares.',
    ports: [['mar_addr', 'in', 16, 'endereço'], ['mem_read, mem_write', 'in', 2, 'pedidos'], ['rom_ce, ram_ce, vram_ce, io_sel', 'out', 4, 'um alvo por vez']],
    how: `<div class="tbl-wrap"><table><tr><th>Faixa</th><th>Alvo</th><th>Quando liga</th></tr>
          <tr><td><code>0x0000–0x0FFF</code></td><td>ROM 4 KB</td><td>só em leitura</td></tr><tr><td><code>0x4000–0x5FFF</code></td><td>RAM 8 KB</td><td>leitura ou escrita</td></tr>
          <tr><td><code>0x8000–0x87FF</code></td><td>VRAM 2 KB</td><td>leitura ou escrita</td></tr><tr><td><code>0xF000–0xF007</code></td><td>E/S</td><td>leitura ou escrita</td></tr></table></div>
          <p>Basta comparar os <b>bits altos</b> do endereço (por exemplo, a ROM é “os 4 bits altos são 0000”), o que é barato em hardware. Testado nos 65.536 endereços × 4 combinações de pedido.</p>`,
    code: `rom_ce  <= '1' when mar_addr(15 downto 12) = "0000" and mem_read = '1' else '0';
ram_ce  <= '1' when mar_addr(15 downto 13) = "010" and request = '1' else '0';
vram_ce <= '1' when mar_addr(15 downto 11) = "10000" and request = '1' else '0';
io_sel  <= '1' when mar_addr(15 downto 3) = "1111000000000" and request = '1' else '0';`
  },
  {
    id: 'rom4k', group: 'Memória', name: 'ROM 4096 × 8 + rom_image_pkg', file: 'hw/v2/memory/rom_4kx8.vhd · hw/v2/memory/rom_image_pkg.vhd', test: 'tb_memory_v2',
    role: 'Memória só de leitura com 4 KB (<code>0x0000–0x0FFF</code>), onde mora o programa que a máquina executa ao ligar.',
    analogy: 'O manual de fábrica, agora com 32 vezes mais páginas.',
    ports: [['clk', 'in', 1, 'clock'], ['rom_ce', 'in', 1, 'habilita a leitura'], ['mar_addr', 'in', 16, 'só os 12 bits baixos contam'], ['rom_data', 'out', 8, 'byte lido (1 ciclo depois)']],
    how: `<p>O conteúdo vem de <code>rom_image_pkg.vhd</code>, um arquivo <b>gerado pelo montador</b> (<code>sw/tools/asm.py</code>) — não se edita à mão. Para trocar o programa: escrever o <code>.asm</code>, montar e recompilar. Hoje a imagem é o <b>autoteste</b> da CPU (415 bytes); no futuro, será o bootloader e o monitor.</p>
          <p>Leitura síncrona (1 ciclo), igual à RAM. O Quartus a transforma em blocos de memória interna da FPGA.</p>`,
    code: `if rising_edge(clk) then
    if rom_ce = '1' then
        data_reg <= ROM_IMAGE(to_integer(unsigned(mar_addr(11 downto 0))));
    end if;
end if;`
  },
  {
    id: 'ram8k', group: 'Memória', name: 'RAM 8192 × 8', file: 'hw/v2/memory/ram_8kx8.vhd', test: 'tb_memory_v2',
    role: 'Memória de leitura e escrita de 8 KB (<code>0x4000–0x5FFF</code>): programas carregados, dados e a pilha.',
    analogy: 'O caderno de rascunho, agora do tamanho de um caderno de verdade.',
    ports: [['clk', 'in', 1, 'clock'], ['enable', 'in', 1, 'ram_ce'], ['write_enabled', 'in', 1, '1 = grava, 0 = lê'], ['mar_addr_in', 'in', 16, 'só os 13 bits baixos contam'], ['data_in', 'in', 8, 'dado a gravar'], ['data_out', 'out', 8, 'dado lido (1 ciclo depois)']],
    how: `<p>Mesma ideia da RAM da v1, com mais endereços. <b>Sem reset</b>: o conteúdo sobrevive a um reset da CPU. A pilha ocupa o topo (<code>0x5FFF</code> para baixo) e os programas e dados ficam no início.</p>`,
    code: `idx := to_integer(unsigned(mar_addr_in(12 downto 0)));
if write_enabled = '1' then
    ram(idx) <= data_in;
else
    data_reg <= ram(idx);
end if;`
  },
  {
    id: 'vram', group: 'Memória', name: 'VRAM 2048 × 8 (dupla porta)', file: 'hw/v2/memory/vram_2kx8.vhd', test: 'tb_memory_v2, tb_video_text',
    role: 'A “memória de tela”: cada byte é o código do caractere de uma célula do texto 40×30. Duas portas: uma para a CPU, outra para o vídeo.',
    analogy: 'Um quadro-negro que o professor (CPU) escreve e a plateia (vídeo) lê ao mesmo tempo.',
    ports: [['clk', 'in', 1, 'clock único'], ['a_ce, a_we', 'in', 2, 'porta A (CPU)'], ['a_addr', 'in', 11, 'endereço da CPU'], ['a_din', 'in', 8, 'dado a gravar'], ['a_dout', 'out', 8, 'dado lido pela CPU'],
            ['b_addr', 'in', 11, 'endereço do vídeo'], ['b_dout', 'out', 8, 'caractere lido pelo vídeo']],
    how: `<p>A CPU escreve em <code>0x8000 + linha × 40 + coluna</code> e, <b>ao mesmo tempo</b>, o gerador de vídeo lê outras células pela porta B para desenhar a tela. Isso é possível porque os blocos de memória da FPGA têm duas portas independentes. Começa cheia de espaços (<code>0x20</code>).</p>`,
    code: `if a_ce = '1' then
    if a_we = '1' then
        ram(to_integer(unsigned(a_addr))) <= a_din;
    end if;
    a_reg <= ram(to_integer(unsigned(a_addr)));
end if;
b_reg <= ram(to_integer(unsigned(b_addr)));`
  },
  {
    id: 'font', group: 'Vídeo', name: 'font_rom_8x8 — fonte de caracteres', file: 'hw/v2/video/font_rom_8x8.vhd (gerado por sw/tools/gen_font.py)', test: 'tb_video_text',
    role: 'ROM com o desenho de 256 caracteres (8×8 pixels cada). Dá a “linha de pontos” de um caractere.',
    analogy: 'O carimbo de cada letra.',
    ports: [['clk', 'in', 1, 'clock'], ['addr', 'in', 11, '{código do caractere (8 bits), linha (3 bits)}'], ['data', 'out', 8, '8 pixels da linha (bit 7 = esquerda)']],
    how: `<p>Os caracteres <code>0x20–0x7E</code> (ASCII) vêm da fonte <b>font8x8_basic</b> de Daniel Hepper, em <b>domínio público</b> (derivada das fontes VGA públicas de Marcel Sondaar / IBM), conferida byte a byte contra o original. Os códigos <code>0x80–0x95</code> são gráficos do projeto: blocos, sombra, comida, corpo e cabeça da cobra, bordas.</p>`,
    code: `data_reg <= FONT(to_integer(unsigned(addr)));
-- addr = código do caractere (8 bits) & linha do glifo (3 bits)`
  },
  {
    id: 'vtext', group: 'Vídeo', name: 'video_text — gerador VGA de texto', file: 'hw/v2/video/video_text.vhd', test: 'tb_video_text (pixel a pixel)',
    role: 'Varre a tela de 640×480 a 60 Hz, busca cada caractere na VRAM, pega a linha de pontos na fonte e produz <code>hsync</code>, <code>vsync</code> e a cor do pixel.',
    analogy: 'O pincel do televisor antigo: passa linha por linha, acendendo ou não cada pontinho.',
    ports: [['clk, reset', 'in', 2, 'clock e reset'], ['fg, bg', 'in', 6, 'cor do texto e do fundo (3 bits cada)'], ['vram_data', 'in', 8, 'caractere vindo da VRAM (porta B)'], ['vram_addr', 'out', 11, 'endereço da célula atual'],
            ['hsync, vsync', 'out', 2, 'sincronismos (polaridade negativa)'], ['rgb', 'out', 3, 'cor do pixel {R, G, B}'], ['vblank', 'out', 1, '1 fora da área visível']],
    how: `<ul><li><b>Pixel clock sem segundo clock</b>: a cada 2 ciclos de 50 MHz avança 1 pixel (25 MHz), por <i>clock-enable</i>.</li>
          <li><b>Célula de 16×16</b>: a fonte 8×8 é ampliada 2×, então 640 ÷ 16 = 40 colunas e 480 ÷ 16 = 30 linhas.</li>
          <li><b>Endereço da célula</b> = <code>linha × 40 + coluna</code>, calculado como <code>linha×32 + linha×8 + coluna</code> (só deslocamentos e somas).</li>
          <li><b>Pipeline</b>: VRAM → fonte → pixel levam ciclos; por isso as saídas usam os contadores atrasados de um pixel (<code>x_d</code>, <code>y_d</code>), e <code>rgb</code>, <code>hsync</code> e <code>vsync</code> saem registrados juntos.</li>
          <li><b>Temporização</b>: linha de 800 pixels (640 visíveis + 16 + 96 de sincronismo + 48); quadro de 525 linhas (480 + 10 + 2 + 33).</li></ul>`,
    code: `col <= resize(x(9 downto 4), 11);
row <= resize(y(8 downto 4), 11);
vram_addr <= std_logic_vector(shift_left(row, 5) + shift_left(row, 3) + col);
font_addr <= vram_data & std_logic_vector(y(3 downto 1));`
  },
  {
    id: 'ps2', group: 'E/S', name: 'ps2_rx — receptor de teclado', file: 'hw/v2/io/ps2_rx.vhd', test: 'tb_ps2_rx',
    role: 'Recebe os bytes que o teclado PS/2 envia em série e avisa quando um byte válido chegou.',
    analogy: 'Anotar um recado ditado devagar, conferindo o “dígito verificador” no final.',
    ports: [['TIMEOUT_CYCLES', 'in', 0, 'generic: descarta quadro parado (100000 = 2 ms)'], ['clk, reset', 'in', 2, 'clock e reset'], ['ps2_clk, ps2_data', 'in', 2, 'linhas do teclado (assíncronas)'],
            ['rx_data', 'out', 8, 'último byte válido'], ['rx_done', 'out', 1, 'pulso: byte novo'], ['rx_error', 'out', 1, 'pulso: start, paridade ou stop inválidos']],
    how: `<p>Quadro: <b>1 start</b> (0), <b>8 dados</b> (LSB primeiro), <b>1 paridade ímpar</b>, <b>1 stop</b> (1), amostrado na borda de descida do clock do teclado (10 a 16 kHz).</p>
          <ul><li><b>Filtro de glitch</b>: o clock do teclado só muda de nível depois de 8 amostras iguais seguidas.</li>
          <li><b>Timeout</b>: se o clock parar no meio do quadro, ele é descartado e o receptor ressincroniza.</li>
          <li>Entrega o <b>scancode bruto</b> (conjunto 2): inclui os prefixos <code>0xF0</code> (tecla solta) e <code>0xE0</code> (estendida), que o software interpreta.</li></ul>`,
    code: `filt <= filt(6 downto 0) & ps2_clk;
if filt = "11111111" then
    clk_f <= '1';
elsif filt = "00000000" then
    clk_f <= '0';
end if;`
  },
  {
    id: 'io2', group: 'E/S', name: 'io_peripherals_v2 — registradores de E/S', file: 'hw/v2/io/io_peripherals_v2.vhd', test: 'tb_io_v2',
    role: 'A “porta” da CPU para o mundo: <b>oito registradores</b> em <code>0xF000–0xF007</code> (UART, GPIO, PS/2, áudio, controle de vídeo).',
    analogy: 'O balcão de atendimento, agora com oito escaninhos.',
    ports: [['CLKS_PER_BIT, PS2_TIMEOUT', 'in', 0, 'generics'], ['clk, reset', 'in', 2, 'clock e reset'], ['io_sel, mem_read, mem_write', 'in', 3, 'seleção e pedido'], ['io_addr', 'in', 3, 'qual registrador (3 bits baixos do MAR)'], ['io_wdata', 'in', 8, 'dado de escrita'],
            ['uart_rx, gpio_in, ps2_clk, ps2_data', 'in', 11, 'pinos de entrada'], ['vblank', 'in', 1, 'do gerador de vídeo'],
            ['io_rdata', 'out', 8, 'dado lido (1 ciclo depois)'], ['uart_tx, gpio_out, audio_out', 'out', 17, 'pinos de saída'], ['video_fg, video_bg', 'out', 6, 'cores do texto e do fundo']],
    how: `<div class="tbl-wrap"><table id="io2-table"></table></div>
          <p>Reaproveita <code>uart_tx</code> e <code>uart_rx</code> da v1 e instancia o <code>ps2_rx</code>. Cada acesso dura um ciclo, porque <b>ler</b> <code>UART_DATA</code> ou <code>PS2_DATA</code> consome o dado. Use <i>polling</i>: leia o status antes de ler o dado.</p>`,
    code: `case io_addr is
    when A_UART_DATA   => rdata_reg <= rx_byte;
    when A_UART_STATUS => rdata_reg <= "00000" & frame_error & (not tx_busy) & rx_valid;
    when A_GPIO_IN     => rdata_reg <= gpio_s2;
    ...
    when others        => rdata_reg <= vblank & "0" & bg_reg & fg_reg;
end case;`
  },
  {
    id: 'sys2', group: 'Sistema', name: 'cpu_system_v2 — o computador completo', file: 'hw/v2/cpu_system_v2.vhd', test: 'tb_cpu_system_v2',
    role: 'Liga todos os módulos da v2. Expõe os pinos externos: serial, GPIO, PS/2, áudio, VGA e o painel frontal.',
    analogy: 'A placa-mãe do computador de garagem.',
    ports: [['CLKS_PER_BIT, PS2_TIMEOUT, DEBOUNCE_CYCLES', 'in', 0, 'generics'], ['clk, reset', 'in', 2, 'clock e reset'], ['uart_rx, gpio_in, ps2_clk, ps2_data', 'in', 11, 'entradas'],
            ['run_sw, instr_sw, step_btn', 'in', 3, 'painel frontal'], ['uart_tx, gpio_out, audio_out', 'out', 17, 'saídas'], ['vga_hsync, vga_vsync, vga_rgb', 'out', 5, 'vídeo'],
            ['panel_addr, panel_data, panel_state, panel_halt', 'out', 29, 'LEDs do painel frontal']],
    how: `<p>Instancia 18 módulos (datapath, controle, memórias, vídeo e E/S). O fio central é o <code>dbus</code>: sai do BUS_MUX e entra em IR, A, B, RAM, VRAM, E/S e (por bytes) no PC. O endereço percorre o caminho próprio <code>ADDR_MUX → MAR → memórias</code>.</p>
          <p>Reaproveita da v1: <code>register_a</code>, <code>register_b</code>, <code>uart_tx</code> e <code>uart_rx</code> (com <code>a_out_enable = '1'</code>, pois o BUS_SEL já escolhe a fonte).</p>`,
    code: `u_amux : entity work.addr_mux
    port map (addr_sel => addr_sel, pc => pc_value, hl => hl, sp => sp,
              imm16 => imm16, addr_out => mar_in);

u_mar : entity work.memory_address_register16
    port map (clk => clk, reset => reset, mar_load => mar_load,
              mar_in => mar_in, mar_addr => mar_addr);`
  },
  {
    id: 'top2', group: 'Sistema', name: 'after_clock_hw_top — topo da FPGA', file: 'hw/after_clock_hw_top.vhd (+ .qsf, .sdc)', test: 'tb_top',
    role: 'A raiz do projeto no Quartus: liga o <code>cpu_system_v2</code> aos recursos da placa e trata o reset.',
    analogy: 'A tomada na parede: é onde o computador se encontra com o mundo real.',
    ports: [['clk', 'in', 1, 'oscilador de 50 MHz'], ['reset_n', 'in', 1, 'tecla RESET (ativa em 0)'], ['uart_rx / uart_tx', 'in', 2, 'RS232 via SP3232'], ['key_n[3:0], dip[3:0]', 'in', 8, 'teclas (ativas em 0) e chaves → GPIO_IN'],
            ['led[3:0], gpio_hi[3:0]', 'out', 8, 'GPIO_OUT'], ['ps2_clk, ps2_data', 'in', 2, 'teclado'], ['audio[7:0]', 'out', 8, 'DAC R-2R'], ['vga_hs, vga_vs, vga_r, vga_g, vga_b', 'out', 5, 'VGA'],
            ['run_sw, instr_sw, step_btn_n', 'in', 3, 'painel frontal'], ['led_addr, led_data, led_state, led_halt', 'out', 29, 'LEDs do painel frontal']],
    how: `<ul><li><b>Reset</b>: a tecla (ativa em ‘0’) é sincronizada e invertida; além disso, um <b>reset de energização</b> mantém a CPU parada por 16 ciclos depois que a FPGA é configurada.</li>
          <li><b>GPIO_IN</b> = {chaves DIP, teclas invertidas}. <b>LED_ACTIVE_LOW</b> (generic) inverte os LEDs se a placa os ligar ao contrário.</li>
          <li><span class="chip todo">a completar</span> Os <b>pinos físicos</b> ainda não estão atribuídos no <code>.qsf</code> (há um gabarito comentado): dependem do pinout da placa. A polaridade dos LEDs e das teclas também é um palpite a confirmar.</li></ul>`,
    code: `reset <= '1' when (rst_sync(1) = '0' or por_cnt /= 15) else '0';
gpio_in <= dip & (not key_n);`
  },
  {
    id: 'v1shared', group: 'Reaproveitados da v1', name: 'Módulos que a v2 reaproveita da v1', file: 'hw/cpu/register_a.vhd · register_b.vhd · hw/io/uart_tx.vhd · uart_rx.vhd', test: 'tb_uart, tb_cpu_system_v2',
    role: 'Os registradores A e B e a UART (transmissor e receptor) são <b>os mesmos arquivos</b> nas duas versões.',
    analogy: 'Peças que servem nos dois modelos.',
    ports: [],
    how: `<p>Veja os cartões correspondentes na versão <b>v1</b> (botão no topo desta aba). Na v2, <code>register_a</code> é usado com <code>a_out_enable = '1'</code> (o <code>BUS_SEL</code> escolhe a fonte) e a ULA nova (<code>alu_v2</code>) substitui a <code>alu</code> da v1.</p>`,
    code: `-- em cpu_system_v2.vhd
u_a : entity work.register_a
    port map (clk => clk, reset => reset, load_a => load_a, a_in => dbus,
              a_out_enable => '1', a_value => a_value, bus_out => open);`
  }
];
