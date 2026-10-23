/* Interface do simulador (aba "Simulador"). Usa o modelo de cpu-sim.js. */
(function () {
  'use strict';
  const AC = window.AfterClock, PR = window.AfterClockPrograms;
  const $ = (s, r) => (r || document).querySelector(s);
  const $$ = (s, r) => Array.from((r || document).querySelectorAll(s));
  const hex2 = AC.hex2;
  const NS = 'http://www.w3.org/2000/svg';
  const RATES = [1, 2, 5, 10, 30, 100, 300, 1000, 5000, 20000];

  const cpu = new AC.Computer({ txCycles: 80 });
  let listing = [];
  let curInstrAddr = 0;
  let lastTrace = null;
  const ring = [];          // últimos ciclos para a tabela
  let running = false;
  let memMode = 'rom';
  let lastWrite = null;

  // ---------------------------------------------------------------- construção da UI
  const sel = $('#prog-select');
  PR.list.forEach((p, i) => { const o = document.createElement('option'); o.value = i; o.textContent = p.title; sel.appendChild(o); });

  // pílulas de flags na ULA
  const fp = $('#flagpills');
  const flagNames = ['Z', 'C', 'N', 'V'];
  flagNames.forEach((n, i) => {
    const g = document.createElementNS(NS, 'g'); g.setAttribute('class', 'pill'); g.id = 'fl-' + n;
    g.innerHTML = `<rect x="${512 + i * 42}" y="512" width="36" height="20" rx="5"/><text x="${512 + i * 42 + 18}" y="526" text-anchor="middle">${n}=0</text>`;
    fp.appendChild(g);
  });

  // pílulas da FSM
  const fsmHost = $('#fsmpills');
  AC.STATES.forEach((n, i) => {
    const col = Math.floor(i / 4), row = i % 4;
    const g = document.createElementNS(NS, 'g'); g.setAttribute('class', 'pill'); g.id = 'fs-' + i;
    g.innerHTML = `<rect x="${640 + col * 150}" y="${598 + row * 28}" width="142" height="22" rx="6"/><text x="${640 + col * 150 + 71}" y="${598 + row * 28 + 15}" text-anchor="middle" style="font-size:10px">${n}</text>`;
    fsmHost.appendChild(g);
  });
  const fsmLabel = document.createElementNS(NS, 'text');
  fsmLabel.setAttribute('class', 'grp-t'); fsmLabel.setAttribute('x', '640'); fsmLabel.setAttribute('y', '588'); fsmLabel.textContent = 'ESTADOS DA FSM (laranja = executado agora)';
  fsmHost.appendChild(fsmLabel);

  // sinais
  const sigHost = $('#signals');
  const sigDefs = window.AC_SIGNALS;
  sigHost.innerHTML = sigDefs.map(([n, g]) => `<span class="sig ${g}" data-s="${n}">${n}</span>`).join('') +
    '<span class="sig bus" id="sig-bus">bus_sel</span><span class="sig alu" id="sig-alu">alu_op</span>';

  // LEDs e chaves
  const ledsHost = $('#leds');
  for (let i = 7; i >= 0; i--) { const d = document.createElement('div'); d.className = 'led'; d.title = 'GPIO_OUT[' + i + ']'; d.id = 'led' + i; ledsHost.appendChild(d); }
  const swHost = $('#switches');
  for (let i = 7; i >= 0; i--) {
    const l = document.createElement('label');
    l.innerHTML = `<input type="checkbox" id="sw${i}" aria-label="chave ${i}">${i}`;
    swHost.appendChild(l);
  }
  $$('input[type=checkbox]', swHost).forEach(c => c.addEventListener('change', () => {
    let v = 0;
    for (let i = 0; i < 8; i++) if ($('#sw' + i).checked) v |= (1 << i);
    cpu.gpioIn = v;
  }));
  function setSwitches(v) { for (let i = 0; i < 8; i++) $('#sw' + i).checked = !!((v >> i) & 1); cpu.gpioIn = v; }

  // memória
  const memHost = $('#memview');
  let memCells = [];
  function buildMem() {
    const base = memMode === 'rom' ? 0x00 : 0x80, n = memMode === 'rom' ? 128 : 96;
    memHost.innerHTML = '';
    const g = document.createElement('div'); g.className = 'mem-grid';
    memCells = [];
    for (let r = 0; r < n / 8; r++) {
      const h = document.createElement('div'); h.className = 'h'; h.textContent = (base + r * 8).toString(16).toUpperCase().padStart(2, '0'); g.appendChild(h);
      for (let c = 0; c < 8; c++) { const d = document.createElement('div'); d.className = 'c'; g.appendChild(d); memCells.push(d); }
    }
    memHost.appendChild(g);
  }
  $$('[data-mem]').forEach(b => b.addEventListener('click', () => {
    memMode = b.dataset.mem; $$('[data-mem]').forEach(x => x.classList.toggle('on', x === b)); buildMem(); renderMem();
  }));

  // ---------------------------------------------------------------- carregar programa
  function loadSource(src, gpioIn, fresh) {
    const asm = AC.assemble(src);
    $('#asm-err').textContent = asm.errors.map(e => (e.line ? `linha ${e.line}: ` : '') + e.msg).join('\n');
    if (asm.errors.length) return false;
    listing = asm.listing;
    cpu.loadRom(asm.bytes);
    if (fresh) { cpu.ram.fill(0); cpu.romData = 0; cpu.ramData = 0; }
    cpu.reset(); cpu.console = '';
    if (gpioIn !== undefined) setSwitches(gpioIn);
    ring.length = 0; lastTrace = null; curInstrAddr = 0; lastWrite = null;
    renderDis();
    render();
    return true;
  }
  function selectProgram() {
    const p = PR.list[+sel.value];
    $('#prog-desc').textContent = p.desc;
    $('#asm-src').value = p.code;
    loadSource(p.code, p.gpioIn, true);
  }
  sel.addEventListener('change', () => { stop(); selectProgram(); });
  $('#b-asm').addEventListener('click', () => { stop(); loadSource($('#asm-src').value, undefined, true); });

  // ---------------------------------------------------------------- explicações
  function mnemonic(op) { const i = AC.BY_OP[op]; return i ? i.name : '???'; }
  function describe(t) {
    const o = t.outputs, S = AC.S, h = hex2;
    switch (t.state) {
      case S.FETCH_MAR_OP: return `<b>Busca 1/6.</b> O PC (<code>${h(t.pcBefore)}</code>) vai ao barramento (fonte PC) e o MAR o captura: agora o MAR aponta para o <b>opcode</b> da próxima instrução.`;
      case S.FETCH_READ_OP: return `<b>Busca 2/6.</b> A CU pede leitura (<code>mem_read</code>). O decodificador vê MAR = <code>${h(t.marBefore)}</code> e liga <b>${t.target || 'nenhuma memória'}</b>. O byte só ficará disponível no <em>próximo</em> ciclo. Enquanto isso, o PC é incrementado.`;
      case S.FETCH_IR_OP: return `<b>Busca 3/6.</b> O byte lido (<code>${h(t.dbus)}</code>) chega ao barramento (fonte ${AC.BUS_NAMES[t.busSel]}) e é guardado no IR como <b>opcode</b>: <code>${mnemonic(t.dbus)}</code>.`;
      case S.FETCH_MAR_ARG: return `<b>Busca 4/6.</b> O PC, já avançado (<code>${h(t.pcBefore)}</code>), vai ao MAR: agora aponta para o <b>operando</b>.`;
      case S.FETCH_READ_ARG: return `<b>Busca 5/6.</b> Nova leitura (${t.target || '—'}); o PC é incrementado outra vez e passa a apontar para a instrução seguinte.`;
      case S.FETCH_IR_ARG: return `<b>Busca 6/6.</b> O operando (<code>${h(t.dbus)}</code>) é guardado no IR. A instrução <code>${AC.disassemble(t.opcodeBefore, t.dbus)}</code> está completa e será executada no próximo ciclo.`;
      case S.EXECUTE: {
        const op = t.opcodeBefore, opr = t.operandBefore, i = AC.BY_OP[op];
        const nm = i ? i.name : null;
        if (!nm) return `<b>Execução.</b> Opcode <code>${h(op)}</code> não definido: a CU o trata como NOP.`;
        if (op === 0x10 || op === 0x11) return `<b>Execução: ${nm}.</b> O operando (<code>${h(opr)}</code>) sai do IR, atravessa o BUS_MUX (fonte OPERAND) e ${op === 0x10 ? 'A' : 'B'} o captura. Só 1 ciclo.`;
        if (op === 0x12 || op === 0x14 || op === 0x13) return `<b>Execução: ${nm}.</b> O operando (<code>${h(opr)}</code>) é um <b>endereço</b>: vai ao MAR. Nos próximos ciclos a memória será ${op === 0x13 ? 'escrita' : 'lida'}.`;
        if (op >= 0x20 && op <= 0x26) {
          const r = t.alu;
          return op === 0x22
            ? `<b>Execução: CMP.</b> A ULA calcula A − B só para atualizar as flags (Z=${r.z} C=${r.c} N=${r.n} V=${r.v}). O resultado <em>não</em> é guardado.`
            : `<b>Execução: ${nm}.</b> A ULA calcula <code>${h(r.res)}</code>; o resultado vai ao barramento (fonte ULA) e A o guarda. Flags gravadas: Z=${r.z} C=${r.c} N=${r.n} V=${r.v}.`;
        }
        if (op === 0x30 || (op >= 0x31 && op <= 0x34)) {
          return o.pc_load
            ? `<b>Execução: ${nm}.</b> ${op === 0x30 ? 'Salto incondicional' : 'A condição é verdadeira'}: o operando (<code>${h(opr)}</code>) vai ao barramento e o PC é <b>carregado</b> com ele.`
            : `<b>Execução: ${nm}.</b> A condição é <b>falsa</b>: o PC não muda e o programa segue para a instrução seguinte.`;
        }
        if (op === 0x01) return '<b>Execução: HLT.</b> A CU vai para o estado HALTED e fica lá até o reset.';
        return '<b>Execução: NOP.</b> Nada a fazer neste ciclo.';
      }
      case S.MEM_READ: return `<b>${mnemonic(t.opcodeBefore)}: leitura.</b> A CU pede <code>mem_read</code> no endereço <code>${h(t.marBefore)}</code>; responde <b>${t.target || 'ninguém (endereço reservado: lê 0x00)'}</b>. O dado chega no próximo ciclo.`;
      case S.MEM_LOAD: return `<b>${mnemonic(t.opcodeBefore)}: carga.</b> O dado (<code>${h(t.dbus)}</code>), vindo de ${AC.BUS_NAMES[t.busSel]}, é guardado em ${t.opcodeBefore === 0x12 ? 'A' : 'B'}.`;
      case S.MEM_STORE: return `<b>STA: escrita.</b> A é colocado no barramento e <b>${t.target || 'ninguém'}</b> grava <code>${h(t.dbus)}</code> no endereço <code>${h(t.marBefore)}</code>.`;
      default: return '<b>HALTED.</b> A CPU está parada por um HLT. Use <b>Reset</b> para recomeçar.';
    }
  }

  // ---------------------------------------------------------------- renderização
  const svgTxt = (id, t) => { const e = document.getElementById(id); if (e && e.textContent !== t) e.textContent = t; };
  const wires = $$('#simsvg .wire');
  const blocks = $$('#simsvg .blk');
  const srcWire = { 1: 'w-pc-src', 2: 'w-a-src', 3: 'w-alu-src', 4: 'w-rom-src', 5: 'w-ram-src', 6: 'w-io-src', 7: 'w-ir-src' };
  const srcBlock = { 1: 'b-pc', 2: 'b-a', 3: 'b-alu', 4: 'b-rom', 5: 'b-ram', 6: 'b-io', 7: 'b-ir' };

  function renderSVG() {
    svgTxt('v-pc', hex2(cpu.pc)); svgTxt('v-mar', hex2(cpu.mar));
    svgTxt('v-ir', hex2(cpu.opcode).slice(2) + ' ' + hex2(cpu.operand).slice(2));
    svgTxt('v-dis', AC.disassemble(cpu.opcode, cpu.operand));
    svgTxt('v-a', hex2(cpu.a)); svgTxt('v-b', hex2(cpu.b));
    svgTxt('v-rom', hex2(cpu.romData)); svgTxt('v-ram', hex2(cpu.ramData)); svgTxt('v-io', hex2(cpu.ioRdata));
    const al = AC.aluCompute(cpu.a, cpu.b, lastTrace ? lastTrace.outputs.alu_op : 0);
    svgTxt('v-alures', hex2(al.res));
    const opn = lastTrace ? lastTrace.outputs.alu_op : 0;
    svgTxt('v-aluop', ['A + B', 'A − B', 'A and B', 'A or B', 'A xor B', 'not A'][opn] || 'A + B');
    const fl = { Z: cpu.z, C: cpu.c, N: cpu.n, V: cpu.v };
    flagNames.forEach(n => { const g = document.getElementById('fl-' + n); g.classList.toggle('on', !!fl[n]); g.querySelector('text').textContent = n + '=' + fl[n]; });
    svgTxt('v-state', AC.STATES[cpu.state]);
    svgTxt('v-cu2', lastTrace ? 'último ciclo: ' + AC.STATES[lastTrace.state] : 'último ciclo: — (após o reset)');
    svgTxt('v-cu3', 'opcode no IR: ' + mnemonic(cpu.opcode) + '  ·  origem da leitura (mem_src): ' + AC.BUS_NAMES[cpu.memSrc]);

    blocks.forEach(b => b.classList.remove('load', 'drive', 'sel'));
    wires.forEach(w => w.classList.remove('on'));
    AC.STATES.forEach((n, i) => {
      const g = document.getElementById('fs-' + i);
      g.classList.toggle('on', !!lastTrace && lastTrace.state === i);
    });
    const t = lastTrace;
    if (!t) { svgTxt('busval', 'DBUS = —'); return; }
    const o = t.outputs, on = id => document.getElementById(id).classList.add('on');
    const cl = (id, c) => document.getElementById(id).classList.add(c);
    if (o.bus_sel) { on(srcWire[o.bus_sel]); cl(srcBlock[o.bus_sel], 'drive'); }
    svgTxt('busval', o.bus_sel ? `DBUS = ${hex2(t.dbus)}   ← fonte: ${AC.BUS_NAMES[o.bus_sel]}` : 'DBUS = (ninguém fala)');
    const dst = { pc: ['w-pc-dst', 'b-pc'], mar: ['w-mar-dst', 'b-mar'], ir: ['w-ir-dst', 'b-ir'], a: ['w-a-dst', 'b-a'], b: ['w-b-dst', 'b-b'] };
    t.dest.forEach(d => {
      if (dst[d]) { on(dst[d][0]); cl(dst[d][1], 'load'); }
      if (d === 'ram') { on('w-ram-dst'); cl('b-ram', 'load'); }
      if (d === 'io') { on('w-io-dst'); cl('b-io', 'load'); }
      if (d === 'alu') cl('b-alu', 'load');
    });
    if (o.pc_load === 0 && o.pc_enable) { /* incremento do PC: sem fio de dados */ cl('b-pc', 'load'); }
    if (t.memAccess) {
      on('w-addr'); on('w-addr-dec'); cl('b-dec', 'sel');
      if (t.decoder.rom_ce) { on('w-addr-rom'); on('w-ce-rom'); if (!o.bus_sel) cl('b-rom', 'sel'); }
      if (t.decoder.ram_ce) { on('w-addr-ram'); on('w-ce-ram'); if (!t.dest.includes('ram')) cl('b-ram', 'sel'); }
      if (t.decoder.io_sel) { on('w-ce-io'); if (!t.dest.includes('io')) cl('b-io', 'sel'); }
    }
    if (o.flags_write || o.alu_out_enable) { on('w-a-alu'); on('w-b-alu'); }
    if (t.state === AC.S.EXECUTE || t.state >= AC.S.MEM_READ) on('w-ir-cu');
    if (t.state === AC.S.EXECUTE && t.opcodeBefore >= 0x31 && t.opcodeBefore <= 0x34) on('w-flags');
  }

  function renderSignals() {
    const o = lastTrace ? lastTrace.outputs : {};
    $$('.sig[data-s]', sigHost).forEach(s => s.classList.toggle('on', !!o[s.dataset.s]));
    const sb = $('#sig-bus'); sb.classList.toggle('on', !!(o.bus_sel));
    sb.textContent = 'bus_sel=' + (o.bus_sel !== undefined ? AC.BUS_NAMES[o.bus_sel] : '—');
    const sa = $('#sig-alu'); sa.classList.toggle('on', !!(o.flags_write || o.alu_out_enable));
    sa.textContent = 'alu_op=' + (o.flags_write || o.alu_out_enable ? ['ADD', 'SUB', 'AND', 'OR', 'XOR', 'NOTA'][o.alu_op] : '—');
  }

  function renderExplain() {
    const e = $('#explain');
    if (!lastTrace) {
      e.innerHTML = '<span class="st">Pronto para começar.</span> A CPU acabou de ser resetada: PC = 0x00 e a FSM está em <code>FETCH_MAR_OP</code>. Clique em <b>▸ 1 ciclo</b> para avançar um pulso de clock, ou em <b>▶ Executar</b>.';
      return;
    }
    const t = lastTrace;
    e.innerHTML = `<span class="st">Ciclo ${t.cycle} · ${AC.STATES[t.state]}</span> → próximo: <code>${AC.STATES[t.nextState]}</code><br>${describe(t)}` +
      (t.events.length ? `<div class="small muted" style="margin-top:.3rem">${t.events.join(' · ')}</div>` : '');
  }

  function renderLog() {
    const rows = ring.slice().reverse().map((t, i) =>
      `<tr class="${i === 0 ? 'last' : ''}"><td class="num">${t.cycle}</td><td>${AC.STATES[t.state]}</td><td>${t.busSel ? AC.BUS_NAMES[t.busSel] + ' ' + hex2(t.dbus) : '—'}</td><td>${window.activeSignals(t.outputs).join(' ') || '—'}</td></tr>`).join('');
    $('#cyclelog').innerHTML = '<tr><th class="num">ciclo</th><th>estado</th><th>DBUS</th><th>sinais</th></tr>' + rows;
  }

  function renderDis() {
    $('#dis').innerHTML = listing.map(l => `<div data-a="${l.addr}"><span class="a">${hex2(l.addr)}</span><span class="b">${hex2(l.op).slice(2)} ${hex2(l.operand).slice(2)}</span><span>${l.label ? l.label + ': ' : ''}${l.text}</span></div>`).join('') || '<div class="muted">(vazio)</div>';
  }
  function renderDisCur() {
    let el = null;
    $$('#dis div').forEach(d => { const c = +d.dataset.a === curInstrAddr; d.classList.toggle('cur', c); if (c) el = d; });
    if (el && running === false) el.scrollIntoView({ block: 'nearest' });
  }

  function renderMem() {
    const base = memMode === 'rom' ? 0x00 : 0x80;
    memCells.forEach((d, i) => {
      const a = base + i, v = memMode === 'rom' ? cpu.rom[a] : cpu.ram[a];
      const txt = v.toString(16).toUpperCase().padStart(2, '0');
      if (d.textContent !== txt) d.textContent = txt;
      d.className = 'c' + (v === 0 ? ' z' : '') + (a === cpu.pc ? ' pc' : '') + (a === cpu.mar ? ' mar' : '') + (lastWrite && lastWrite === a ? ' flash' : '');
    });
  }

  function renderIO() {
    for (let i = 0; i < 8; i++) $('#led' + i).classList.toggle('on', !!((cpu.gpioOut >> i) & 1));
    svgTxt('led-val', hex2(cpu.gpioOut));
    const c = $('#console'); const t = cpu.console || '';
    if (c.dataset.t !== t) { c.dataset.t = t; c.textContent = t + '▌'; }
    $('#uart-state').textContent = `status = ${hex2(cpu.status)}  (RX_VALID=${cpu.rxValid} TX_READY=${cpu.txBusy ? 0 : 1})`;
  }

  function render() {
    renderSVG(); renderSignals(); renderExplain(); renderLog(); renderMem(); renderIO(); renderDisCur();
    $('#sim-cycles').textContent = 'ciclo ' + cpu.cycle;
    $('#sim-instr').textContent = cpu.instrCount + ' instruç' + (cpu.instrCount === 1 ? 'ão' : 'ões');
    $('#sim-halt').hidden = !cpu.halted;
    $('#b-cycle').disabled = $('#b-instr').disabled = false;
  }

  // ---------------------------------------------------------------- execução
  function doStep() {
    const t = cpu.step();
    if (t.state === AC.S.FETCH_MAR_OP) curInstrAddr = t.pcBefore;
    lastWrite = (t.memAccess && t.memAccess.kind === 'write' && t.memAccess.target === 'RAM') ? t.memAccess.addr : null;
    lastTrace = t;
    ring.push(t); if (ring.length > 14) ring.shift();
    return t;
  }
  $('#b-cycle').addEventListener('click', () => { stop(); doStep(); render(); });
  $('#b-instr').addEventListener('click', () => {
    stop();
    if (cpu.halted) { render(); return; }
    let n = 0;
    do { doStep(); n++; } while (cpu.state !== AC.S.FETCH_MAR_OP && !cpu.halted && n < 50);
    render();
  });
  $('#b-reset').addEventListener('click', () => {
    stop(); cpu.reset(); cpu.console = ''; ring.length = 0; lastTrace = null; curInstrAddr = 0; lastWrite = null; render();
  });
  $('#b-send').addEventListener('click', sendUart);
  $('#uart-in').addEventListener('keydown', e => { if (e.key === 'Enter') sendUart(); });
  function sendUart() {
    const inp = $('#uart-in');
    for (const ch of inp.value) cpu.sendSerialByte(ch.charCodeAt(0));
    inp.value = '';
  }

  let last = 0, acc = 0, raf = 0;
  function frame(ts) {
    if (!running) return;
    const dt = Math.min(0.1, (ts - last) / 1000); last = ts;
    acc += dt * RATES[+$('#speed').value];
    let n = Math.floor(acc); acc -= n;
    if (n > 5000) n = 5000;
    while (n-- > 0 && !cpu.halted) doStep();
    render();
    if (cpu.halted) { stop(); return; }
    raf = requestAnimationFrame(frame);
  }
  function start() {
    if (cpu.halted) return;
    running = true; last = performance.now(); acc = 0;
    $('#b-run').textContent = '⏸ Pausar'; raf = requestAnimationFrame(frame);
  }
  function stop() {
    running = false; cancelAnimationFrame(raf); $('#b-run').textContent = '▶ Executar';
  }
  $('#b-run').addEventListener('click', () => { running ? stop() : start(); });
  const speed = $('#speed');
  function speedLabel() { $('#speed-label').textContent = RATES[+speed.value].toLocaleString('pt-BR') + ' ciclos/s'; }
  speed.addEventListener('input', speedLabel); speedLabel();
  window.addEventListener('ac-tab', e => { if (e.detail !== 'sim') stop(); });

  // ---------------------------------------------------------------- início
  buildMem();
  selectProgram();
})();
