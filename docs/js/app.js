/* After Clock — documentação: abas, tema, componentes, tabelas geradas pelo modelo. */
(function () {
  'use strict';
  const AC = window.AfterClock;
  const $ = (s, r) => (r || document).querySelector(s);
  const $$ = (s, r) => Array.from((r || document).querySelectorAll(s));
  const esc = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

  // ---------------------------------------------------------------- tema
  const root = document.documentElement;
  const saved = localStorage.getItem('ac-theme');
  const prefersDark = window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches;
  root.dataset.theme = saved || (prefersDark ? 'dark' : 'light');
  $('#theme-toggle').addEventListener('click', () => {
    root.dataset.theme = root.dataset.theme === 'dark' ? 'light' : 'dark';
    localStorage.setItem('ac-theme', root.dataset.theme);
  });

  // ---------------------------------------------------------------- versão da CPU (v1 / v2)
  let cpuVer = localStorage.getItem('ac-ver') === 'v1' ? 'v1' : 'v2';
  function setVersion(v) {
    cpuVer = v;
    localStorage.setItem('ac-ver', v);
    $$('.ver').forEach(el => { el.hidden = el.dataset.ver !== v; });
    $$('.vtoggle button').forEach(b => { b.classList.toggle('on', b.dataset.ver === v); b.setAttribute('aria-pressed', String(b.dataset.ver === v)); });
  }
  $$('.vtoggle button').forEach(b => b.addEventListener('click', () => setVersion(b.dataset.ver)));

  // ---------------------------------------------------------------- abas
  const tabs = $$('button.tab');
  const panels = $$('section.panel-tab');
  function activate(id, focus) {
    tabs.forEach(t => t.setAttribute('aria-selected', String(t.dataset.tab === id)));
    tabs.forEach(t => { t.tabIndex = t.dataset.tab === id ? 0 : -1; });
    panels.forEach(p => p.classList.toggle('active', p.id === id));
    if (focus) $('#t-' + (id === 'inicio' ? 'inicio' : id)).focus();
    window.dispatchEvent(new CustomEvent('ac-tab', { detail: id }));
  }
  function route() {
    const h = decodeURIComponent(location.hash.slice(1));
    if (!h) { activate('inicio'); return; }
    if (panels.some(p => p.id === h)) { activate(h); window.scrollTo(0, 0); return; }
    const el = document.getElementById(h);
    if (el) {
      const panel = el.closest('section.panel-tab');
      const ver = el.closest('.ver');
      if (ver && ver.hidden) setVersion(ver.dataset.ver);
      if (panel) activate(panel.id);
      setTimeout(() => el.scrollIntoView({ behavior: 'smooth', block: 'start' }), 30);
    } else activate('inicio');
  }
  tabs.forEach((t, i) => {
    t.addEventListener('click', () => { history.replaceState(null, '', '#' + t.dataset.tab); activate(t.dataset.tab); window.scrollTo(0, 0); });
    t.addEventListener('keydown', e => {
      if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
        const n = tabs[(i + (e.key === 'ArrowRight' ? 1 : tabs.length - 1)) % tabs.length];
        n.click(); n.focus();
      }
    });
  });
  window.addEventListener('hashchange', route);

  // ---------------------------------------------------------------- realce de VHDL
  const KW = /\b(library|use|entity|is|port|generic|map|end|architecture|of|begin|process|if|then|elsif|else|case|when|others|with|select|signal|constant|variable|type|array|to|downto|in|out|for|loop|package|open|not|and|or|xor|null|rising_edge|natural|range)\b/gi;
  const TY = /\b(std_logic_vector|std_logic|unsigned|integer|positive|natural|time|string)\b/gi;
  function highlight(code) {
    const parts = [];
    const lines = code.split('\n').map(line => {
      const i = line.indexOf('--');
      let body = i >= 0 ? line.slice(0, i) : line;
      const cm = i >= 0 ? line.slice(i) : '';
      body = esc(body)
        .replace(/("[^"]*"|x&quot;[0-9A-Fa-f]+&quot;|'[01]')/g, '<span class="tok-st">$1</span>')
        .replace(/\b(\d+)\b/g, '<span class="tok-nu">$1</span>')
        .replace(TY, '<span class="tok-ty">$&</span>')
        .replace(KW, '<span class="tok-kw">$&</span>');
      return body + (cm ? '<span class="tok-cm">' + esc(cm) + '</span>' : '');
    });
    void parts;
    return lines.join('\n');
  }

  // ---------------------------------------------------------------- bits widget
  (function bits() {
    const host = $('#bits-widget');
    let v = 0x25;
    host.innerHTML = `<div style="display:flex;gap:.4rem;flex-wrap:wrap;align-items:center" id="bw-bits"></div>
      <div class="grid c4" style="margin-top:.8rem">
        <div><span class="muted small">Decimal (sem sinal)</span><div class="val" id="bw-dec" style="font-size:1.6rem;font-weight:800"></div></div>
        <div><span class="muted small">Hexadecimal</span><div id="bw-hex" style="font-size:1.6rem;font-weight:800;font-family:monospace"></div></div>
        <div><span class="muted small">Binário</span><div id="bw-bin" style="font-size:1.6rem;font-weight:800;font-family:monospace"></div></div>
        <div><span class="muted small">Com sinal (complemento de dois)</span><div id="bw-sgn" style="font-size:1.6rem;font-weight:800"></div></div>
      </div>
      <div style="margin-top:.6rem"><button class="btn" id="bw-inc">+1</button> <button class="btn" id="bw-dec1">−1</button> <button class="btn" id="bw-clr">zerar</button>
      <span class="muted small" id="bw-note"></span></div>`;
    const bitsEl = $('#bw-bits', host);
    function draw() {
      bitsEl.innerHTML = '';
      for (let i = 7; i >= 0; i--) {
        const on = (v >> i) & 1;
        const b = document.createElement('button');
        b.className = 'btn' + (on ? ' primary' : '');
        b.style.cssText = 'min-width:3rem;font-family:monospace;font-size:1.3rem';
        b.innerHTML = on + '<div class="small" style="font-size:.65rem;opacity:.8">' + (1 << i) + '</div>';
        b.title = 'bit ' + i + ' (vale ' + (1 << i) + ')';
        b.onclick = () => { v ^= (1 << i); draw(); };
        bitsEl.appendChild(b);
      }
      $('#bw-dec', host).textContent = v;
      $('#bw-hex', host).textContent = '0x' + v.toString(16).toUpperCase().padStart(2, '0');
      $('#bw-bin', host).textContent = v.toString(2).padStart(8, '0');
      $('#bw-sgn', host).textContent = v > 127 ? v - 256 : v;
      $('#bw-note', host).textContent = v === 255 ? '  ← 255 + 1 volta a 0 (por isso o PC “dá a volta”).' : v === 0 ? '  ← 0 − 1 vira 255.' : '';
    }
    $('#bw-inc', host).onclick = () => { v = (v + 1) & 255; draw(); };
    $('#bw-dec1', host).onclick = () => { v = (v - 1) & 255; draw(); };
    $('#bw-clr', host).onclick = () => { v = 0; draw(); };
    draw();
  })();

  // ---------------------------------------------------------------- cartões dos blocos
  (function blocks() {
    const items = [
      ['PC', 'var(--dst)', 'Contador de programa', 'O marcador de página: aponta a próxima instrução.'],
      ['MAR', 'var(--addr)', 'Registrador de endereço', 'O post-it com o endereço que a memória vai abrir.'],
      ['IR', 'var(--dst)', 'Registrador de instrução', 'A instrução atual, aberta na bancada (opcode + operando).'],
      ['A e B', 'var(--dst)', 'Registradores de dados', 'As duas “mãos”: A guarda o resultado; B, o segundo número.'],
      ['ULA', 'var(--src)', 'Unidade lógica e aritmética', 'A calculadora: soma, subtrai, E, OU, OU-exclusivo, NÃO.'],
      ['Unid. de Controle', 'var(--ctl)', 'FSM', 'O maestro: liga os sinais certos em cada ciclo.'],
      ['BUS_MUX', 'var(--src)', 'Multiplexador', 'O moderador: escolhe quem fala no barramento.'],
      ['Decodificador', 'var(--ctl)', 'Seletor de endereço', 'O porteiro: diz se o endereço é da ROM, RAM ou E/S.'],
      ['ROM', 'var(--src)', 'Memória fixa', 'O manual de fábrica: guarda o programa inicial.'],
      ['RAM', 'var(--dst)', 'Memória de trabalho', 'O caderno de rascunho: dados e programas carregados.'],
      ['UART', 'var(--addr)', 'Serial', 'Fala com o terminal do computador, um bit por vez.'],
      ['GPIO', 'var(--addr)', 'Pinos de uso geral', 'Acende LEDs e lê chaves e teclas.']
    ];
    $('#block-cards').innerHTML = items.map(([n, c, t, d]) =>
      `<div class="card" style="border-top:4px solid ${c};margin:0"><b style="font-size:1.1rem">${n}</b><div class="muted small">${t}</div><p style="margin:.4rem 0 0">${d}</p></div>`).join('');
  })();

  // ---------------------------------------------------------------- tabela da ISA
  (function isa() {
    const alu = [0x20, 0x21, 0x22, 0x23, 0x24, 0x25, 0x26];
    const cyc = op => (op === 0x12 || op === 0x14) ? 9 : op === 0x13 ? 8 : 7;
    const operandTxt = i => i.operand === 'imm' ? 'valor (0–255)' : i.operand === 'addr' ? 'endereço' : i.operand === 'target' ? 'destino do salto' : '<span class="muted">0x00 (ignorado)</span>';
    $('#isa-table').innerHTML = '<tr><th>Opcode</th><th>Instrução</th><th>Operando</th><th>Efeito</th><th>Flags</th><th class="num">Ciclos</th></tr>' +
      AC.INSTRUCTIONS.map(i => `<tr><td><code>${AC.hex2(i.op)}</code></td><td><code>${i.name}${i.operand ? (i.name.startsWith('LDI') ? ',n' : ' end') : ''}</code></td><td>${operandTxt(i)}</td><td>${i.text}</td><td>${alu.includes(i.op) ? 'Z C N V' : '<span class="muted">—</span>'}</td><td class="num">${cyc(i.op)}</td></tr>`).join('');
  })();

  // ---------------------------------------------------------------- sinais ativos (compartilhado)
  window.AC_SIGNALS = [
    ['pc_enable', 'pc'], ['pc_increment', 'pc'], ['pc_load', 'pc'], ['pc_out_enable', 'pc'],
    ['mar_load', 'mar'], ['load_opcode', 'ir'], ['load_operand', 'ir'],
    ['load_a', 'reg'], ['a_out_enable', 'reg'], ['load_b', 'reg'],
    ['flags_write', 'alu'], ['alu_out_enable', 'alu'], ['mem_read', 'mem'], ['mem_write', 'mem']
  ];
  window.activeSignals = o => window.AC_SIGNALS.filter(([n]) => o[n]).map(([n]) => n);

  // ---------------------------------------------------------------- anatomia de uma instrução
  (function anatomy() {
    const sel = $('#anat-select');
    const cases = [
      ['LDI A,5 (carrega um valor)', '', 'LDI A,0x05', 'O operando (5) sai do IR, passa pelo mux (fonte OPERAND) e é guardado em A — tudo em 1 ciclo de execução.'],
      ['ADD (soma A + B)', 'LDI A,5\nLDI B,3', 'ADD', 'A ULA calcula A+B; o resultado vai ao barramento (fonte ULA) e volta para A, e as flags são gravadas — no mesmo ciclo.'],
      ['CMP (só compara)', 'LDI A,5\nLDI B,3', 'CMP', 'Igual ao SUB, mas o resultado NÃO é guardado: só as flags mudam (alu_out_enable e load_a ficam desligados).'],
      ['STA 0xC0 (grava na RAM)', 'LDI A,0x2A', 'STA 0xC0', 'Primeiro o endereço do operando vai ao MAR; depois A é colocado no barramento e a RAM grava.'],
      ['LDA 0xC0 (lê da RAM)', 'LDI A,0x2A\nSTA 0xC0\nLDI A,0', 'LDA 0xC0', 'MAR ← endereço; leitura (o dado chega 1 ciclo depois); só então A recebe o dado.'],
      ['STA 0xE3 (acende LEDs)', 'LDI A,0x0F', 'STA 0xE3', 'Igual a gravar na RAM, mas o decodificador escolhe a E/S: GPIO_OUT recebe o valor.'],
      ['LDA 0x00 (lê da ROM)', '', 'LDA 0x00', 'Mesmo caminho do LDA da RAM, mas agora quem responde é a ROM (mem_src = ROM).'],
      ['JMP 0x10 (salto)', '', 'JMP 0x10', 'O operando vai ao barramento e o PC é carregado com ele (pc_load) — o incremento é ignorado.'],
      ['JNZ (salto tomado)', 'LDI A,1\nLDI B,2\nCMP', 'JNZ 0x40', 'Como CMP deu resultado ≠ 0 (Z=0), o salto é tomado: PC ← 0x40.'],
      ['JZ (salto NÃO tomado)', 'LDI A,1\nLDI B,2\nCMP', 'JZ 0x40', 'Z=0, então JZ não salta: nenhum sinal de salto é ativado e o PC segue em frente.'],
      ['NOP', '', 'NOP', 'Só a busca acontece; o ciclo de execução não faz nada.'],
      ['HLT (para a CPU)', '', 'HLT', 'A CU vai para o estado HALTED e fica lá até o reset.']
    ];
    cases.forEach((c, i) => { const o = document.createElement('option'); o.value = i; o.textContent = c[0]; sel.appendChild(o); });

    function run(i) {
      const [, setup, target, note] = cases[i];
      const src = (setup ? setup + '\n' : '') + target + '\nHLT\n';
      const asm = AC.assemble(src);
      const cpu = new AC.Computer();
      cpu.loadRom(asm.bytes);
      cpu.reset();
      const targetAddr = (setup ? setup.split('\n').length : 0) * 2;
      let guard = 0;
      while (!(cpu.state === AC.S.FETCH_MAR_OP && cpu.pc === targetAddr) && guard++ < 500) cpu.step();
      const traces = cpu.stepInstruction();
      const rows = traces.map(t => {
        const sigs = window.activeSignals(t.outputs);
        const extra = t.outputs.flags_write ? ['alu_op=' + AC.ALU_NAMES[t.outputs.alu_op]] : [];
        return `<tr><td class="num">${t.cycle - guard}</td><td><code>${AC.STATES[t.state]}</code></td><td>${AC.BUS_NAMES[t.busSel]}</td><td><code>${t.busSel ? AC.hex2(t.dbus) : '—'}</code></td>
          <td>${t.events.map(esc).join('<br>') || '<span class="muted">—</span>'}</td><td>${sigs.concat(extra).map(s => `<code>${s}</code>`).join(' ')}</td></tr>`;
      });
      $('#anat-table').innerHTML = '<tr><th class="num">Ciclo</th><th>Estado da CU</th><th>Fonte no DBUS</th><th>DBUS</th><th>O que acontece</th><th>Sinais ativos</th></tr>' + rows.join('');
      $('#anat-note').innerHTML = '<b>' + traces.length + ' ciclos.</b> ' + note;
    }
    sel.addEventListener('change', () => run(+sel.value));
    run(0);
  })();

  // ---------------------------------------------------------------- componentes VHDL
  function components(data, fhSel, hostSel) {
    const groups = ['Todos'].concat(Array.from(new Set(data.map(c => c.group))));
    const fh = $(fhSel);
    let current = 'Todos';
    fh.innerHTML = groups.map(g => `<button data-g="${g}" class="${g === 'Todos' ? 'on' : ''}">${g}</button>`).join('') +
      '<span class="muted small" style="align-self:center;margin-left:.5rem">ir para:</span>' +
      data.map(c => `<a class="chip" style="text-decoration:none" href="#comp-${c.id}">${c.id}</a>`).join('');

    function symbol(c) {
      if (!c.ports.length) return '';
      const ins = c.ports.filter(p => p[1] === 'in'), outs = c.ports.filter(p => p[1] === 'out');
      const rows = Math.max(ins.length, outs.length);
      const h = 44 + rows * 20;
      const trunc = s => s.length > 24 ? s.slice(0, 23) + '…' : s;
      const lbl = p => trunc(p[0]) + (p[2] > 1 && !/\//.test(p[0]) && !/,/.test(p[0]) ? '[' + (p[2] - 1) + ':0]' : '');
      let g = `<svg class="comp-sym" viewBox="0 0 440 ${h}" width="440" height="${h}" role="img" aria-label="Símbolo de ${esc(c.name)}">`;
      g += `<rect x="150" y="6" width="140" height="${h - 12}" rx="8" fill="var(--panel2)" stroke="var(--block-stroke)" stroke-width="1.5"/>`;
      g += `<text x="220" y="${h / 2 + 4}" text-anchor="middle" font-size="12" font-weight="800" fill="var(--text)">${esc(c.id.toUpperCase())}</text>`;
      ins.forEach((p, i) => { const y = 32 + i * 20; g += `<line x1="140" y1="${y}" x2="150" y2="${y}" stroke="var(--dst)" stroke-width="2"/><text x="136" y="${y + 4}" text-anchor="end" font-size="11" font-family="monospace" fill="var(--dst)">${esc(lbl(p))}</text>`; });
      outs.forEach((p, i) => { const y = 32 + i * 20; g += `<line x1="290" y1="${y}" x2="300" y2="${y}" stroke="var(--src)" stroke-width="2"/><text x="304" y="${y + 4}" font-size="11" font-family="monospace" fill="var(--src)">${esc(lbl(p))}</text>`; });
      return g + '</svg>';
    }

    const host = $(hostSel);
    host.innerHTML = data.map(c => `
      <article class="card comp" id="comp-${c.id}" data-group="${c.group}">
        <div class="comp-head">
          <div style="flex:1 1 320px">
            <h3>${c.name} <span class="chip ${c.status === 'todo' ? 'todo' : 'ok'}">${c.status === 'todo' ? 'a completar' : 'pronto'}</span> <span class="chip">${c.group}</span></h3>
            <div class="file">${c.file}</div>
            <p>${c.role}</p>
            <p class="muted small">💡 ${c.analogy}</p>
          </div>
          <div style="overflow-x:auto;max-width:100%">${symbol(c)}</div>
        </div>
        <div class="grid c2" style="margin-top:.4rem">
          <div>
            <h4 style="margin-top:.4rem">Como funciona</h4>
            ${c.how}
          </div>
          <div>
            <h4 style="margin-top:.4rem">Trecho do código real</h4>
            <pre><code>${highlight(c.code || '-- (sem código ainda)')}</code></pre>
            <p class="small muted">Teste: <code>${c.test}</code></p>
          </div>
        </div>
        <details><summary>Tabela de portas</summary>
          <div class="tbl-wrap"><table class="ports"><tr><th>Porta</th><th>Dir.</th><th>Bits</th><th>Descrição</th></tr>
          ${c.ports.map(p => `<tr><td>${esc(p[0])}</td><td class="${p[1] === 'in' ? 'dir-in' : 'dir-out'}">${p[1] === 'in' ? 'entrada' : 'saída'}</td><td>${p[2] || '—'}</td><td>${p[3]}</td></tr>`).join('')}</table></div>
        </details>
      </article>`).join('');

    fh.addEventListener('click', e => {
      const b = e.target.closest('button[data-g]');
      if (!b) return;
      current = b.dataset.g;
      $$('button', fh).forEach(x => x.classList.toggle('on', x === b));
      $$('.comp', host).forEach(a => { a.style.display = (current === 'Todos' || a.dataset.group === current) ? '' : 'none'; });
    });
  }

  components(window.COMPONENTS, '#comp-filter', '#components');
  components(window.COMPONENTS_V2, '#comp-filter-v2', '#components-v2');

  // ---------------------------------------------------------------- tabelas da v2 (geradas de v2-data.js)
  (function v2tables() {
    const V = window.V2;
    const flagsTxt = f => f ? f : '<span class="muted">—</span>';
    $('#isa2-table').innerHTML = '<tr><th>Opcode</th><th>Instrução</th><th class="num">Bytes</th><th>Efeito</th><th>Flags</th><th class="num">Ciclos</th></tr>' +
      V.isa.map(([op, m, n, ef, fl, cy]) => `<tr><td><code>${op}</code></td><td><code>${esc(m)}</code></td><td class="num">${n}</td><td>${esc(ef)}</td><td>${flagsTxt(fl)}</td><td class="num">${cy}</td></tr>`).join('');
    const ioHtml = '<tr><th>Endereço</th><th>Registrador</th><th>Leitura</th><th>Escrita</th></tr>' +
      V.io.map(([ad, nm, rd, wr]) => `<tr><td><code>${ad}</code></td><td><code>${nm}</code></td><td>${esc(rd)}</td><td>${esc(wr)}</td></tr>`).join('');
    ['#io2-arch-table', '#io2-table'].forEach(sel => { const t = $(sel); if (t) t.innerHTML = ioHtml; });
  })();

  setVersion(cpuVer);
  window.AC_UTIL = { esc, highlight };
  route();
})();
