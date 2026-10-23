/* Dados dos cartões da aba "Componentes VHDL". Cada item descreve um arquivo de hw/. */
window.COMPONENTS = [
  {
    id: 'pc', group: 'CPU', name: 'PC — Program Counter', file: 'hw/cpu/program_counter.vhd', test: 'tb_program_counter',
    role: 'Guarda o endereço da <b>próxima instrução</b> a buscar.',
    analogy: 'O marcador de página de um livro de receitas: diz em que linha você está.',
    ports: [
      ['clk', 'in', 1, 'clock; o PC só muda na borda de subida'],
      ['reset', 'in', 1, 'zera o PC para 0x00 (síncrono, ativo em ‘1’)'],
      ['enable', 'in', 1, 'habilita qualquer mudança no PC'],
      ['increment', 'in', 1, 'PC ← PC + 1 (se enable e não houver pc_load)'],
      ['pc_load', 'in', 1, 'PC ← load_value (salto); tem prioridade sobre increment'],
      ['load_value', 'in', 8, 'destino do salto (vem do DBUS)'],
      ['pc_out_enable', 'in', 1, 'coloca o PC em bus_out'],
      ['pc_value', 'out', 8, 'valor atual (uso interno)'],
      ['bus_out', 'out', 8, 'PC quando pc_out_enable=1, senão 0x00']
    ],
    how: `<p>É um <b>contador de 8 bits</b> com três comportamentos, em ordem de prioridade: <em>reset</em> zera; <em>pc_load</em> carrega um endereço (é assim que <code>JMP</code> funciona); <em>increment</em> soma 1.
          Ao passar de <code>0xFF</code> volta a <code>0x00</code> (a aritmética de 8 bits “dá a volta”).</p>
          <p>A CU incrementa o PC <b>duas vezes por instrução</b> (uma por byte lido). Por isso, ao começar a execução, o PC já aponta para a instrução seguinte — e um salto só precisa <em>sobrescrever</em> o PC.</p>`,
    code: `if rising_edge(clk) then
    if reset = '1' then
        pc_reg <= (others => '0');
    elsif enable = '1' then
        -- Carga de destino tem prioridade sobre incremento.
        if pc_load = '1' then
            pc_reg <= unsigned(load_value);
        elsif increment = '1' then
            pc_reg <= pc_reg + 1;
        end if;
    end if;
end if;

bus_out <= std_logic_vector(pc_reg) when pc_out_enable = '1'
           else (others => '0');`
  },
  {
    id: 'mar', group: 'CPU', name: 'MAR — Memory Address Register', file: 'hw/cpu/memory_address_register.vhd', test: 'tb_memory_address_register',
    role: 'Guarda o <b>endereço</b> que a memória deve acessar. Sua saída vai direto às memórias e ao decodificador.',
    analogy: 'Um post-it com o endereço da gaveta que você vai abrir.',
    ports: [
      ['clk', 'in', 1, 'clock'], ['reset', 'in', 1, 'zera o MAR'],
      ['mar_load', 'in', 1, 'captura bus_in na borda de subida'],
      ['bus_in', 'in', 8, 'endereço vindo do DBUS'],
      ['mar_addr', 'out', 8, 'endereço registrado, estável durante o acesso']
    ],
    how: `<p>Um registrador de 8 bits simples. Existe porque o endereço precisa ficar <b>estável</b> enquanto o barramento de dados é usado para outra coisa.
          Quem decide <em>o que</em> entra no MAR (o PC na busca; o operando em <code>LDA/STA</code>) é a unidade de controle, escolhendo a fonte do BUS_MUX.</p>`,
    code: `if rising_edge(clk) then
    if reset = '1' then
        mar_reg <= (others => '0');
    elsif mar_load = '1' then
        mar_reg <= bus_in;
    end if;
end if;
mar_addr <= mar_reg;`
  },
  {
    id: 'ir', group: 'CPU', name: 'IR — Instruction Register', file: 'hw/cpu/instruction_register.vhd', test: 'verificado em tb_cpu_system',
    role: 'Guarda a instrução que está sendo executada: <b>opcode</b> e <b>operando</b>, em dois registradores independentes.',
    analogy: 'A receita que você está lendo agora, copiada para a bancada.',
    ports: [
      ['clk', 'in', 1, 'clock'], ['reset', 'in', 1, 'zera os dois bytes'],
      ['load_opcode', 'in', 1, 'captura instruction_data como opcode'],
      ['load_operand', 'in', 1, 'captura instruction_data como operando'],
      ['instruction_data', 'in', 8, 'byte vindo do DBUS'],
      ['opcode', 'out', 8, 'vai para a unidade de controle'],
      ['operand', 'out', 8, 'vai para o BUS_MUX (fonte OPERAND)']
    ],
    how: `<p>Como cada instrução tem 2 bytes lidos em momentos diferentes, o IR tem <b>dois registradores</b> com sinais de carga separados. O opcode alimenta a FSM; o operando pode virar
          um valor imediato (<code>LDI</code>), um endereço (<code>LDA</code>, <code>STA</code>) ou um destino de salto — por isso entra no BUS_MUX como fonte.</p>`,
    code: `if reset = '1' then
    opcode_reg  <= (others => '0');
    operand_reg <= (others => '0');
else
    if load_opcode = '1' then
        opcode_reg <= instruction_data;
    end if;
    if load_operand = '1' then
        operand_reg <= instruction_data;
    end if;
end if;`
  },
  {
    id: 'rega', group: 'CPU', name: 'Registrador A (acumulador)', file: 'hw/cpu/register_a.vhd', test: 'verificado em tb_cpu_system',
    role: 'O registrador principal: recebe resultados da ULA e dados da memória, e fornece o primeiro operando à ULA.',
    analogy: 'A mão principal: quase tudo passa por ela.',
    ports: [
      ['clk', 'in', 1, 'clock'], ['reset', 'in', 1, 'zera A'],
      ['load_a', 'in', 1, 'captura a_in'],
      ['a_in', 'in', 8, 'dado vindo do DBUS'],
      ['a_out_enable', 'in', 1, 'coloca A em bus_out'],
      ['a_value', 'out', 8, 'valor de A, ligado direto à ULA'],
      ['bus_out', 'out', 8, 'A quando a_out_enable=1, senão 0x00']
    ],
    how: `<p>Tem <b>duas saídas</b>: <code>a_value</code> está sempre ligada à ULA; <code>bus_out</code> só mostra o valor quando a CU quer que A “fale” no barramento (por exemplo, no <code>STA</code>).</p>`,
    code: `if rising_edge(clk) then
    if reset = '1' then
        a_reg <= (others => '0');
    elsif load_a = '1' then
        a_reg <= a_in;
    end if;
end if;
a_value <= a_reg;
bus_out <= a_reg when a_out_enable = '1' else (others => '0');`
  },
  {
    id: 'regb', group: 'CPU', name: 'Registrador B', file: 'hw/cpu/register_b.vhd', test: 'verificado em tb_cpu_system',
    role: 'O segundo operando da ULA. Só é <b>escrito</b> pelo barramento e <b>lido</b> pela ULA — nunca fala no barramento.',
    analogy: 'A outra mão: segura o segundo número da conta.',
    ports: [
      ['clk', 'in', 1, 'clock'], ['reset', 'in', 1, 'zera B'],
      ['load_b', 'in', 1, 'captura b_in'], ['b_in', 'in', 8, 'dado vindo do DBUS'],
      ['b_value', 'out', 8, 'valor de B, ligado direto à ULA']
    ],
    how: `<p>Mais simples que o A porque <b>não tem saída para o barramento</b>. Para usar o valor de B em outro lugar seria preciso uma instrução nova (a ISA atual não tem).</p>`,
    code: `if rising_edge(clk) then
    if reset = '1' then
        b_reg <= (others => '0');
    elsif load_b = '1' then
        b_reg <= b_in;
    end if;
end if;
b_value <= b_reg;`
  },
  {
    id: 'alu', group: 'CPU', name: 'ALU — Unidade Lógica e Aritmética', file: 'hw/cpu/alu.vhd', test: 'tb_alu',
    role: 'Faz as contas: soma, subtração, AND, OR, XOR e NOT. Também produz as quatro <b>flags</b>.',
    analogy: 'A calculadora da CPU: você escolhe a operação e ela responde na hora.',
    ports: [
      ['a_value', 'in', 8, 'primeiro operando (registrador A)'], ['b_value', 'in', 8, 'segundo operando (registrador B)'],
      ['alu_op', 'in', 3, 'qual operação (000 ADD … 101 NOT A)'],
      ['clk', 'in', 1, 'clock (só as flags são registradas)'], ['clear', 'in', 1, 'zera as flags (ligado ao reset)'],
      ['flags_write', 'in', 1, 'grava as flags na borda de subida'],
      ['alu_out_enable', 'in', 1, 'coloca o resultado em bus_out'],
      ['result', 'out', 8, 'resultado combinacional'], ['bus_out', 'out', 8, 'result se alu_out_enable=1, senão 0x00'],
      ['flag_zero', 'out', 1, 'Z — resultado igual a zero'], ['flag_carry', 'out', 1, 'C — carry (soma) / “sem borrow” (subtração)'],
      ['flag_negative', 'out', 1, 'N — bit 7 do resultado'], ['flag_overflow', 'out', 1, 'V — estouro em complemento de dois']
    ],
    how: `<p>O <b>resultado é combinacional</b> (aparece assim que A, B e <code>alu_op</code> mudam). Só as <b>flags</b> são registradas: elas guardam o resultado da última operação marcada com <code>flags_write</code> — e é isso que os saltos condicionais consultam depois.</p>
          <div class="tbl-wrap"><table><tr><th>alu_op</th><th>Operação</th><th>Instrução</th></tr>
          <tr><td>000</td><td>A + B</td><td>ADD</td></tr><tr><td>001</td><td>A − B</td><td>SUB e CMP</td></tr><tr><td>010</td><td>A and B</td><td>AND</td></tr>
          <tr><td>011</td><td>A or B</td><td>OR</td></tr><tr><td>100</td><td>A xor B</td><td>XOR</td></tr><tr><td>101</td><td>not A</td><td>NOTA</td></tr></table></div>
          <div class="callout ok"><b>Bug encontrado e corrigido.</b> O carry da subtração saía invertido (a conta invertia também o bit 8 de B). Hoje <code>C=1</code> significa <em>“sem empréstimo”</em> (A ≥ B). O <code>tb_alu</code> garante isso.</div>`,
    code: `when "001" => -- SUB/CMP; carry=1 significa sem borrow.
    -- Inverte só os 8 bits de B; o bit 8 (carry) deve entrar como 0.
    tmp := a_ext + ('0' & (not unsigned(b_value))) + 1;
    res := std_logic_vector(tmp(7 downto 0));
    c := tmp(8);
    v := (a_value(7) xor b_value(7)) and (a_value(7) xor res(7));`
  },
  {
    id: 'mux', group: 'CPU', name: 'BUS_MUX + bus_sel_pkg', file: 'hw/cpu/bus_mux.vhd · hw/cpu/bus_sel_pkg.vhd', test: 'tb_bus_mux',
    role: 'Escolhe <b>quem fala</b> no barramento de dados (DBUS), entre 7 fontes possíveis.',
    analogy: 'O moderador de uma reunião: dá a palavra a uma pessoa por vez.',
    ports: [
      ['bus_sel', 'in', 3, 'qual fonte escolher (códigos abaixo)'],
      ['pc_bus_out', 'in', 8, 'fonte PC'], ['a_bus_out', 'in', 8, 'fonte A'], ['alu_bus_out', 'in', 8, 'fonte ULA'],
      ['rom_data', 'in', 8, 'fonte ROM'], ['ram_data', 'in', 8, 'fonte RAM'], ['io_rdata', 'in', 8, 'fonte E/S'],
      ['ir_operand', 'in', 8, 'fonte operando do IR'],
      ['dbus', 'out', 8, 'o barramento de dados compartilhado']
    ],
    how: `<p>É <b>lógica combinacional pura</b>: a saída acompanha a entrada escolhida, sem clock. Os 8 códigos de <code>bus_sel</code> estão todos definidos (não existe código inválido):</p>
          <div class="tbl-wrap"><table><tr><th>bus_sel</th><th>000</th><th>001</th><th>010</th><th>011</th><th>100</th><th>101</th><th>110</th><th>111</th></tr>
          <tr><th>fonte</th><td>nenhuma (0x00)</td><td>PC</td><td>A</td><td>ULA</td><td>ROM</td><td>RAM</td><td>E/S</td><td>OPERAND</td></tr></table></div>
          <div class="callout"><b>Atenção.</b> PC, A e ULA já “zeram” seu <code>bus_out</code> sem o respectivo <code>*_out_enable</code>. Para colocar um deles no barramento a CU ativa <b>os dois</b>: o <code>bus_sel</code> e o <code>*_out_enable</code>.</div>`,
    code: `with bus_sel select
    dbus <= pc_bus_out  when BUS_SEL_PC,
            a_bus_out   when BUS_SEL_A,
            alu_bus_out when BUS_SEL_ALU,
            rom_data    when BUS_SEL_ROM,
            ram_data    when BUS_SEL_RAM,
            io_rdata    when BUS_SEL_IO,
            ir_operand  when BUS_SEL_OPERAND,
            x"00"       when others;  -- BUS_SEL_NONE`
  },
  {
    id: 'cu', group: 'CPU', name: 'Unidade de Controle (FSM) + isa_pkg', file: 'hw/cpu/control_unit.vhd · hw/cpu/isa_pkg.vhd', test: 'tb_cpu_system (autoteste)',
    role: 'O <b>maestro</b>: a cada ciclo decide quais sinais ligar, para que as outras peças façam a coisa certa na ordem certa.',
    analogy: 'O regente de uma orquestra: não toca nada, mas diz a cada músico quando entrar.',
    ports: [
      ['clk', 'in', 1, 'clock'], ['reset', 'in', 1, 'volta ao início da busca'],
      ['ir_opcode', 'in', 8, 'opcode da instrução atual'], ['alu_flags', 'in', 4, '{Z, C, N, V} da ULA'],
      ['rom_ce / ram_ce / io_sel', 'in', 3, 'qual memória o decodificador acionou'],
      ['pc_enable, pc_increment, pc_load, pc_out_enable', 'out', 4, 'grupo PC_CTRL'],
      ['mar_load', 'out', 1, 'grupo MAR_CTRL'], ['load_opcode, load_operand', 'out', 2, 'grupo IR_CTRL'],
      ['load_a, a_out_enable, load_b', 'out', 3, 'grupo REG_CTRL'],
      ['alu_op, flags_write, alu_out_enable', 'out', 5, 'grupo ALU_CTRL'],
      ['mem_read, mem_write', 'out', 2, 'grupo MEM_CTRL'], ['bus_sel', 'out', 3, 'fonte do BUS_MUX']
    ],
    how: `<p>É uma <b>FSM de Moore</b>: cada <em>estado</em> dura um ciclo e as saídas dependem só do estado (e do opcode/flags). São 11 estados — 6 de busca, <code>EXECUTE</code>, 3 de acesso à memória e <code>HALTED</code> (veja o diagrama na aba Arquitetura).</p>
          <ul>
            <li><b>Busca</b>: sempre igual para todas as instruções (6 ciclos).</li>
            <li><b>EXECUTE</b>: um <code>case</code> no opcode. <code>LDI</code>, ULA e saltos terminam em 1 ciclo; <code>LDA/LDB/STA</code> carregam o MAR e seguem para os estados de memória.</li>
            <li><b>mem_src</b>: como o decodificador só responde no ciclo do <code>mem_read</code> e o dado chega um ciclo depois, a CU <em>anota</em> qual memória respondeu e usa isso para escolher o BUS_MUX.</li>
            <li><b>Cada acesso dura 1 ciclo</b> (importante: ler <code>UART_DATA</code> consome o byte).</li>
            <li>Opcodes indefinidos agem como NOP; <code>HLT</code> trava até o reset.</li>
          </ul>
          <p>O <code>isa_pkg</code> reúne os opcodes e códigos da ULA, para a CU e os testes compartilharem os mesmos nomes.</p>`,
    code: `when FETCH_MAR_OP | FETCH_MAR_ARG =>      -- MAR <- PC
    bus_sel       <= BUS_SEL_PC;
    pc_out_enable <= '1';
    mar_load      <= '1';

when FETCH_READ_OP | FETCH_READ_ARG =>    -- lê e avança o PC
    mem_read_i   <= '1';
    pc_enable    <= '1';
    pc_increment <= '1';

when FETCH_IR_OP =>                       -- usa o dado que chegou
    bus_sel     <= mem_src;
    load_opcode <= '1';`
  },
  {
    id: 'dec', group: 'Memória', name: 'Decodificador de endereços', file: 'hw/memory/address_decoder.vhd', test: 'tb_address_decoder',
    role: 'Olha o endereço do MAR e liga <b>exatamente um</b> alvo: ROM, RAM ou E/S — somente quando há pedido de leitura/escrita.',
    analogy: 'O porteiro de um prédio: pelo número do apartamento, diz em qual andar tocar a campainha.',
    ports: [
      ['mar_addr', 'in', 8, 'endereço do MAR'], ['mem_read', 'in', 1, 'pedido de leitura'], ['mem_write', 'in', 1, 'pedido de escrita'],
      ['rom_ce', 'out', 1, 'habilita a ROM (só em leitura)'], ['ram_ce', 'out', 1, 'habilita a RAM'], ['io_sel', 'out', 1, 'habilita a E/S']
    ],
    how: `<p>Pura lógica combinacional, só comparações de faixa:</p>
          <div class="tbl-wrap"><table><tr><th>Faixa</th><th>Alvo</th><th>Quando liga</th></tr>
          <tr><td><code>0x00–0x7F</code></td><td>ROM</td><td>só com <code>mem_read</code> (escrever na ROM não liga nada)</td></tr>
          <tr><td><code>0x80–0xDF</code></td><td>RAM</td><td>leitura ou escrita</td></tr>
          <tr><td><code>0xE0–0xE3</code></td><td>E/S</td><td>leitura ou escrita</td></tr>
          <tr><td><code>0xE4–0xFF</code></td><td>nenhum</td><td>reservado: a leitura devolve 0x00</td></tr></table></div>`,
    code: `request <= mem_read or mem_write;

rom_ce <= '1' when addr <= ROM_LAST and mem_read = '1' else '0';
ram_ce <= '1' when addr >= RAM_FIRST and addr <= RAM_LAST
                   and request = '1' else '0';
io_sel <= '1' when addr >= IO_FIRST and addr <= IO_LAST
                   and request = '1' else '0';`
  },
  {
    id: 'rom', group: 'Memória', name: 'ROM 128 × 8', file: 'hw/memory/rom_128x8.vhd', test: 'tb_rom_128x8',
    role: 'Memória só de leitura com 128 bytes (endereços 0x00–0x7F). Guarda o programa que a máquina executa ao ligar.',
    analogy: 'O manual de fábrica: já vem escrito e não muda.',
    ports: [
      ['clk', 'in', 1, 'clock'], ['rom_ce', 'in', 1, 'habilita a leitura'],
      ['mar_addr', 'in', 8, 'endereço (só os 7 bits baixos contam)'],
      ['rom_data', 'out', 8, 'byte lido, disponível no ciclo seguinte']
    ],
    how: `<p>O conteúdo é uma <b>constante</b> no próprio VHDL (<code>ROM_CONTENT</code>). Hoje ela guarda o <b>autoteste da CPU</b>, no lugar do futuro bootloader. A leitura é <b>síncrona</b>: o dado só aparece 1 ciclo depois, igual à RAM — assim a FSM trata todas as memórias do mesmo jeito. Sem <code>rom_ce</code>, a saída mantém o último valor.</p>
          <p class="small muted">Para a FPGA, o Quartus transforma esta constante em um bloco de memória interna (M9K).</p>`,
    code: `type rom_type is array (0 to 127) of std_logic_vector(7 downto 0);
constant ROM_CONTENT : rom_type := (
    0 => x"10", 1 => x"05",   -- 0x00: LDI A,0x05
    2 => x"11", 3 => x"03",   -- 0x02: LDI B,0x03
    4 => x"20", 5 => x"00",   -- 0x04: ADD
    ...
    others => x"00"           -- NOP
);

if rising_edge(clk) then
    if rom_ce = '1' then
        data_reg <= ROM_CONTENT(to_integer(unsigned(mar_addr(6 downto 0))));
    end if;
end if;`
  },
  {
    id: 'ram', group: 'Memória', name: 'RAM 256 × 8', file: 'hw/memory/ram_256x8.vhd', test: 'verificado em tb_cpu_system',
    role: 'Memória de leitura e escrita com 256 bytes. O mapa usa <code>0x80–0xDF</code>.',
    analogy: 'O caderno de rascunho: você escreve, lê e apaga à vontade — mas perde tudo se faltar energia.',
    ports: [
      ['clk', 'in', 1, 'clock'], ['enable', 'in', 1, 'habilita o acesso (ram_ce do decodificador)'],
      ['write_enabled', 'in', 1, '1 = grava, 0 = lê (mem_write)'],
      ['mar_addr_in', 'in', 8, 'endereço, ligado direto ao MAR'], ['data_in', 'in', 8, 'dado a gravar (DBUS)'],
      ['data_out', 'out', 8, 'dado lido, disponível no ciclo seguinte']
    ],
    how: `<p>Leitura <b>síncrona</b>: o endereço é capturado na borda do clock e o dado fica disponível depois dela. A RAM <b>não tem reset</b>: o conteúdo sobrevive a um reset da CPU (mas não ao desligamento). O Quartus a transforma em memória interna da FPGA.</p>
          <p class="small muted">Os 96 endereços acessíveis são 0x80–0xDF; o resto da RAM física nunca é habilitado pelo decodificador.</p>`,
    code: `if rising_edge(clk) then
    if enable = '1' then
        address_index := to_integer(unsigned(mar_addr_in));
        if write_enabled = '1' then
            ram(address_index) <= data_in;
        else
            data_reg <= ram(address_index);
        end if;
    end if;
end if;
data_out <= data_reg;`
  },
  {
    id: 'uarttx', group: 'E/S', name: 'UART — transmissor', file: 'hw/io/uart_tx.vhd', test: 'tb_uart',
    role: 'Envia um byte em série (um bit de cada vez) por um único fio: formato <b>8N1</b>.',
    analogy: 'Soletrar uma palavra letra por letra, com um ritmo combinado entre quem fala e quem ouve.',
    ports: [
      ['CLKS_PER_BIT', 'in', 0, 'generic: ciclos de clock por bit (50 MHz ÷ 9600 = 5208)'],
      ['clk', 'in', 1, 'clock'], ['reset', 'in', 1, 'volta ao repouso'],
      ['tx_start', 'in', 1, 'pulso de 1 ciclo: inicia o envio de tx_data'], ['tx_data', 'in', 8, 'byte a enviar'],
      ['tx', 'out', 1, 'linha serial (‘1’ em repouso)'], ['tx_busy', 'out', 1, '1 enquanto envia']
    ],
    how: `<p>Um quadro é: <b>1 bit de start</b> (nível 0), <b>8 bits de dados</b> (o menos significativo primeiro) e <b>1 bit de stop</b> (nível 1). Cada bit dura <code>CLKS_PER_BIT</code> ciclos de clock.</p>
          <svg class="diagram" viewBox="0 0 640 110" role="img" aria-label="Quadro UART 8N1">
            <g stroke="var(--src)" stroke-width="3" fill="none"><polyline points="10,25 58,25 58,75 106,75 106,25 154,25 154,75 202,75 202,75 250,75 250,25 298,25 298,75 346,75 346,25 394,25 394,25 442,25 442,75 490,75 490,25 538,25 538,25 630,25"/></g>
            <g font-size="11" fill="var(--muted)" text-anchor="middle"><text x="82" y="100">start</text><text x="130" y="100">b0</text><text x="178" y="100">b1</text><text x="226" y="100">b2</text><text x="274" y="100">b3</text><text x="322" y="100">b4</text><text x="370" y="100">b5</text><text x="418" y="100">b6</text><text x="466" y="100">b7</text><text x="514" y="100">stop</text><text x="590" y="100">repouso</text></g>
          </svg>
          <p>A FSM tem 4 estados: <code>IDLE → START_BIT → DATA_BITS → STOP_BIT</code>, com um contador de ciclos dentro de cada bit. Uma nova ordem <code>tx_start</code> durante um envio é <b>ignorada</b>.</p>`,
    code: `when DATA_BITS =>
    tx_reg <= shreg(bit_idx);
    if clk_cnt = CLKS_PER_BIT - 1 then
        clk_cnt <= 0;
        if bit_idx = 7 then
            bit_idx <= 0;
            state   <= STOP_BIT;
        else
            bit_idx <= bit_idx + 1;
        end if;
    else
        clk_cnt <= clk_cnt + 1;
    end if;`
  },
  {
    id: 'uartrx', group: 'E/S', name: 'UART — receptor', file: 'hw/io/uart_rx.vhd', test: 'tb_uart',
    role: 'Recebe bytes em série e avisa quando um byte válido chegou (ou quando o quadro veio malformado).',
    analogy: 'Ouvir alguém soletrando: você anota cada letra no meio do tempo dela, para não errar na transição.',
    ports: [
      ['CLKS_PER_BIT', 'in', 0, 'generic: ciclos por bit'],
      ['clk', 'in', 1, 'clock'], ['reset', 'in', 1, 'volta ao repouso'], ['rx', 'in', 1, 'linha serial (assíncrona)'],
      ['rx_data', 'out', 8, 'último byte válido'], ['rx_done', 'out', 1, 'pulso de 1 ciclo: byte novo'],
      ['rx_frame_error', 'out', 1, 'pulso de 1 ciclo: stop bit veio em 0']
    ],
    how: `<ul>
            <li><b>Sincronizador de 2 flip-flops</b>: o sinal externo não tem relação com o nosso clock; passar por 2 registradores evita a <em>metaestabilidade</em>.</li>
            <li><b>Amostragem no meio do bit</b>: ao detectar a descida do start, espera <em>meio bit</em>, confirma que ainda é 0 (rejeita ruído curto) e depois amostra a cada bit inteiro — sempre no ponto mais estável.</li>
            <li><b>Erro de framing</b>: se o stop bit não for 1, sinaliza o erro e espera a linha voltar a 1 (<code>WAIT_HIGH</code>) antes de aceitar novo quadro.</li>
          </ul>`,
    code: `when START_BIT =>
    -- Confirma o start bit no meio do período; rejeita ruído curto.
    if clk_cnt = (CLKS_PER_BIT - 1) / 2 then
        clk_cnt <= 0;
        if rx_sync = '0' then
            state <= DATA_BITS;
        else
            state <= IDLE;
        end if;
    else
        clk_cnt <= clk_cnt + 1;
    end if;`
  },
  {
    id: 'io', group: 'E/S', name: 'Registradores de E/S (UART + GPIO)', file: 'hw/io/io_peripherals.vhd', test: 'tb_io_peripherals',
    role: 'A “porta” da CPU para o mundo: quatro registradores mapeados em memória nos endereços <code>0xE0–0xE3</code>.',
    analogy: 'O balcão de atendimento: a CPU deixa e retira recados em quatro escaninhos numerados.',
    ports: [
      ['CLKS_PER_BIT', 'in', 0, 'generic repassado à UART'],
      ['clk, reset', 'in', 2, 'clock e reset'], ['io_sel', 'in', 1, 'seleção vinda do decodificador'],
      ['mem_read, mem_write', 'in', 2, 'tipo de acesso (1 ciclo cada)'], ['io_addr', 'in', 2, 'dois bits baixos do MAR (qual registrador)'],
      ['io_wdata', 'in', 8, 'dado de escrita (DBUS)'], ['uart_rx', 'in', 1, 'pino serial de entrada'], ['gpio_in', 'in', 8, 'chaves e teclas'],
      ['io_rdata', 'out', 8, 'dado lido, disponível no ciclo seguinte'], ['uart_tx', 'out', 1, 'pino serial de saída'], ['gpio_out', 'out', 8, 'LEDs']
    ],
    how: `<div class="tbl-wrap"><table><tr><th>Endereço</th><th>Nome</th><th>Leitura</th><th>Escrita</th></tr>
          <tr><td><code>0xE0</code></td><td>UART_DATA</td><td>último byte recebido (e <b>limpa</b> RX_VALID e FRAMING_ERROR)</td><td>envia o byte, <em>se</em> TX_READY=1</td></tr>
          <tr><td><code>0xE1</code></td><td>UART_STATUS</td><td>bit0 RX_VALID · bit1 TX_READY · bit2 FRAMING_ERROR</td><td>ignorada</td></tr>
          <tr><td><code>0xE2</code></td><td>GPIO_IN</td><td>chaves/teclas (sincronizadas)</td><td>ignorada</td></tr>
          <tr><td><code>0xE3</code></td><td>GPIO_OUT</td><td>valor atual dos LEDs</td><td>define os LEDs</td></tr></table></div>
          <p>Contém uma instância de <code>uart_tx</code> e outra de <code>uart_rx</code>. Se chegarem dois bytes sem leitura entre eles, o mais recente vence (não há flag de overrun).
          O programa deve usar <b>polling</b>: ler o status antes de ler/enviar.</p>`,
    code: `if read_en = '1' then
    case io_addr is
        when ADDR_UART_DATA   => rdata_reg <= rx_byte;
        when ADDR_UART_STATUS =>
            rdata_reg <= "00000" & frame_error & (not tx_busy) & rx_valid;
        when ADDR_GPIO_IN     => rdata_reg <= gpio_s2;
        when others           => rdata_reg <= gpio_out_reg;
    end case;
end if;`
  },
  {
    id: 'sys', group: 'Sistema', name: 'cpu_system — o computador completo', file: 'hw/cpu_system.vhd', test: 'tb_cpu_system',
    role: 'Liga todos os módulos como no diagrama de blocos. Só expõe o que sai do chip: clock, reset, UART, chaves e LEDs.',
    analogy: 'A placa-mãe: não calcula nada, apenas conecta todas as peças.',
    ports: [
      ['CLKS_PER_BIT', 'in', 0, 'generic da UART'], ['clk', 'in', 1, 'clock de 50 MHz'], ['reset', 'in', 1, 'reset, ativo em ‘1’'],
      ['uart_rx', 'in', 1, 'serial de entrada'], ['gpio_in', 'in', 8, 'chaves e teclas'],
      ['uart_tx', 'out', 1, 'serial de saída'], ['gpio_out', 'out', 8, 'LEDs']
    ],
    how: `<p>Contém 12 instâncias: <code>program_counter</code>, <code>memory_address_register</code>, <code>instruction_register</code>, <code>register_a</code>, <code>register_b</code>, <code>alu</code>,
          <code>address_decoder</code>, <code>rom_128x8</code>, <code>ram_256x8</code>, <code>io_peripherals</code>, <code>bus_mux</code> e <code>control_unit</code>.</p>
          <p>Os sinais que a unidade de controle gera (<code>pc_enable</code>, <code>load_a</code>, <code>bus_sel</code>…) são fios internos que ligam a CU a cada módulo, e o <code>dbus</code> é o fio central: sai do BUS_MUX e entra em PC, MAR, IR, A, B, RAM e E/S.</p>`,
    code: `u_bus_mux : entity work.bus_mux
    port map (
        bus_sel     => bus_sel,
        pc_bus_out  => pc_bus_out,
        a_bus_out   => a_bus_out,
        alu_bus_out => alu_bus_out,
        rom_data    => rom_data,
        ram_data    => ram_data,
        io_rdata    => io_rdata,
        ir_operand  => ir_operand,
        dbus        => dbus
    );`
  },
  {
    id: 'top', group: 'Sistema', name: 'after_clock_hw_top — topo da FPGA', file: 'hw/after_clock_hw_top.vhd', test: '—',
    role: 'O arquivo que o Quartus usa como “raiz” do projeto: ligará o <code>cpu_system</code> aos pinos físicos da placa.',
    analogy: 'A tomada na parede: é onde o computador se conecta ao mundo real.',
    status: 'todo',
    ports: [['clk', 'in', 1, 'hoje: só estes dois pinos existem'], ['reset', 'in', 1, 'a lógica ainda não foi escrita']],
    how: `<div class="callout todo"><b>A completar.</b> Hoje este arquivo está vazio (só declara <code>clk</code> e <code>reset</code>). Falta:</div>
          <ul><li>instanciar o <code>cpu_system</code> com <code>CLKS_PER_BIT = 5208</code>;</li><li>inverter o reset se a tecla da placa for ativa em ‘0’;</li><li>declarar as portas <code>uart_rx/tx</code>, <code>gpio_in</code> e <code>gpio_out</code> (e escolher quais bits vão aos 4 LEDs);</li>
          <li>listar todos os arquivos no <code>.qsf</code> e atribuir os pinos (vê a aba <b>Hardware</b>).</li></ul>`,
    code: `entity after_clock_hw_top is
    port (
        clk   : in std_logic;
        reset : in std_logic
    );
end entity after_clock_hw_top;

architecture rtl of after_clock_hw_top is
begin
    -- A lógica do projeto será adicionada aqui.
end architecture rtl;`
  }
];
