/*
 * Teste do modelo JS (docs/js/cpu-sim.js). Rode com:  node docs/test/cpu-sim.test.js
 *
 * Os números de ciclo do autoteste foram medidos no VHDL (Questa, tb_cpu_system):
 * com o reset liberado em 50 ns e clock de 10 ns, o ciclo k acontece em 55 + 10*(k-1) ns.
 *   marcador 01 em 925 ns  -> ciclo 88      marcador 04 em 2985 ns -> ciclo 294
 *   marcador 02 em 1705 ns -> ciclo 166     marcador A5 em 4175 ns -> ciclo 413
 *   marcador 03 em 2205 ns -> ciclo 216     início do quadro UART em 3965 ns -> escrita no ciclo 391
 * Se o VHDL mudar (por exemplo, a unidade de controle), estes valores devem ser remedidos.
 */
'use strict';
const assert = require('assert');
const AC = require('../js/cpu-sim.js');
const P = require('../js/programs.js');

let passed = 0;
function test(name, fn) {
  try { fn(); passed++; console.log('  ok  ' + name); }
  catch (e) { console.error('FALHOU: ' + name + '\n' + (e.stack || e)); process.exitCode = 1; }
}

function load(src, gpioIn) {
  const asm = AC.assemble(src);
  assert.deepStrictEqual(asm.errors, [], 'erros de montagem: ' + JSON.stringify(asm.errors));
  const cpu = new AC.Computer({ txCycles: 80 });
  cpu.loadRom(asm.bytes);
  cpu.gpioIn = gpioIn || 0;
  cpu.reset();
  return { cpu, asm };
}

function runUntilHalt(cpu, max) {
  max = max || 20000;
  while (!cpu.halted && cpu.cycle < max) cpu.step();
  assert.ok(cpu.halted, 'a CPU deveria ter parado em HLT');
}

const selftest = P.list.find(p => p.id === 'autoteste');

test('o autoteste do simulador é o mesmo texto que sai da ROM (126 bytes, fail=0x76, pass=0x78)', () => {
  const { asm } = load(P.selftest, 0x25);
  assert.strictEqual(asm.size, 126);
  assert.strictEqual(asm.labels.fail, 0x76);
  assert.strictEqual(asm.labels.pass, 0x78);
  // confere os bytes contra a constante ROM_CONTENT do VHDL
  const fs = require('fs'), path = require('path');
  const vhd = fs.readFileSync(path.join(__dirname, '../../hw/memory/rom_128x8.vhd'), 'utf8');
  const re = /(\d+)\s*=>\s*x"([0-9A-Fa-f]{2})"/g;
  let m, n = 0;
  while ((m = re.exec(vhd))) { assert.strictEqual(asm.bytes[+m[1]], parseInt(m[2], 16), `byte ${m[1]} difere do VHDL`); n++; }
  assert.strictEqual(n, 126);
});

test('autoteste: marcadores e UART nos MESMOS ciclos medidos no VHDL', () => {
  const { cpu } = load(selftest.code, selftest.gpioIn);
  const marks = [];
  let lastLed = 0, txStartCycle = null, prevTx = 0;
  while (!cpu.halted && cpu.cycle < 5000) {
    cpu.step();
    if (cpu.gpioOut !== lastLed) { marks.push([cpu.gpioOut, cpu.cycle]); lastLed = cpu.gpioOut; }
    if (cpu.txCnt > 0 && prevTx === 0 && txStartCycle === null) txStartCycle = cpu.cycle;
    prevTx = cpu.txCnt;
  }
  assert.deepStrictEqual(marks, [[1, 88], [2, 166], [3, 216], [4, 294], [0xA5, 413]]);
  assert.strictEqual(txStartCycle, 391);
  assert.ok(cpu.halted);
  for (let i = 0; i < 200; i++) cpu.step();       // deixa a UART terminar o quadro
  assert.strictEqual(cpu.console, 'J');
});

test('soma simples: RAM[0xC0] = 8', () => {
  const { cpu } = load(P.list.find(p => p.id === 'soma').code);
  runUntilHalt(cpu);
  assert.strictEqual(cpu.ram[0xc0], 8);
  assert.strictEqual(cpu.a, 8);
});

test('contagem regressiva: LEDs 5,4,3,2,1,0', () => {
  const { cpu } = load(P.list.find(p => p.id === 'contagem').code);
  const seen = [];
  let last = -1;
  while (!cpu.halted && cpu.cycle < 5000) { cpu.step(); if (cpu.gpioOut !== last) { seen.push(cpu.gpioOut); last = cpu.gpioOut; } }
  assert.deepStrictEqual(seen.filter((v, i) => i > 0 || v !== 0), [5, 4, 3, 2, 1, 0]);
});

test('chaves → LEDs acompanha GPIO_IN (com sincronizador de 2 estágios)', () => {
  const { cpu } = load(P.list.find(p => p.id === 'eco-chave').code);
  cpu.gpioIn = 0x3c;
  for (let i = 0; i < 200; i++) cpu.step();
  assert.strictEqual(cpu.gpioOut, 0x3c);
  cpu.gpioIn = 0xc3;
  for (let i = 0; i < 200; i++) cpu.step();
  assert.strictEqual(cpu.gpioOut, 0xc3);
});

test('UART: "OLA" é enviado com polling de TX_READY', () => {
  const { cpu } = load(P.list.find(p => p.id === 'ola').code);
  runUntilHalt(cpu, 100000);
  for (let i = 0; i < 400; i++) cpu.step();
  assert.strictEqual(cpu.console, 'OLA');
});

test('UART: eco devolve o caractere recebido', () => {
  const { cpu } = load(P.list.find(p => p.id === 'eco-uart').code);
  for (let i = 0; i < 100; i++) cpu.step();
  assert.strictEqual(cpu.console, '');
  cpu.sendSerialByte('x'.charCodeAt(0));
  for (let i = 0; i < 400; i++) cpu.step();
  assert.strictEqual(cpu.console, 'x');
  cpu.sendSerialByte('y'.charCodeAt(0));
  for (let i = 0; i < 400; i++) cpu.step();
  assert.strictEqual(cpu.console, 'xy');
});

test('ULA: carry de SUB é 1 quando NÃO há borrow (A >= B)', () => {
  const r = (a, b) => AC.aluCompute(a, b, AC.ALU_OP.SUB);
  assert.strictEqual(r(5, 3).c, 1);
  assert.strictEqual(r(5, 5).c, 1);
  assert.strictEqual(r(3, 5).c, 0);
  assert.strictEqual(r(0, 1).c, 0);
  assert.strictEqual(r(0x80, 1).v, 1);
  assert.strictEqual(AC.aluCompute(0xff, 1, AC.ALU_OP.ADD).c, 1);
  assert.strictEqual(AC.aluCompute(0x7f, 1, AC.ALU_OP.ADD).v, 1);
});

test('reset zera a CPU mas preserva as memórias (RAM não tem reset)', () => {
  const { cpu } = load(P.list.find(p => p.id === 'soma').code);
  runUntilHalt(cpu);
  cpu.reset();
  assert.strictEqual(cpu.pc, 0);
  assert.strictEqual(cpu.a, 0);
  assert.strictEqual(cpu.state, AC.S.FETCH_MAR_OP);
  assert.strictEqual(cpu.ram[0xc0], 8);
});

test('fetch leva 6 ciclos e LDI A mais 1: LDI A,5 ocupa 7 ciclos', () => {
  const { cpu } = load('LDI A,5\nHLT\n');
  const t = cpu.stepInstruction();
  assert.strictEqual(t.length, 7);
  assert.strictEqual(cpu.a, 5);
  assert.deepStrictEqual(t.map(x => AC.STATES[x.state]),
    ['FETCH_MAR_OP', 'FETCH_READ_OP', 'FETCH_IR_OP', 'FETCH_MAR_ARG', 'FETCH_READ_ARG', 'FETCH_IR_ARG', 'EXECUTE']);
});

test('montador: erros úteis', () => {
  assert.ok(AC.assemble('FOO 1').errors.length === 1);
  assert.ok(AC.assemble('LDI C,1').errors.length === 1);
  assert.ok(AC.assemble('JMP nada').errors.length === 1);
  assert.ok(AC.assemble('ADD 3').errors.length === 1);
  assert.ok(AC.assemble('x: NOP\nx: NOP').errors.length === 1);
  assert.ok(AC.assemble('NOP\n'.repeat(65)).errors.length === 1);   // 130 bytes > 128
  assert.strictEqual(AC.assemble("LDI A,'K'").bytes[1], 0x4b);
});

// ------------------------------------------------------------------ programas de exemplo
const prog = id => P.list.find(p => p.id === id);
function loadProg(id, opts) {
  const p = prog(id);
  const asm = AC.assemble(p.code);
  assert.deepStrictEqual(asm.errors, [], id + ': ' + JSON.stringify(asm.errors));
  const cpu = new AC.Computer(opts || { txCycles: 300 });
  cpu.loadRom(asm.bytes);
  cpu.gpioIn = p.gpioIn;
  cpu.reset();
  return cpu;
}
// executa e devolve a sequência de valores distintos que apareceram nos LEDs
function ledChanges(cpu, maxCycles) {
  const seq = [];
  let last = cpu.gpioOut;
  while (!cpu.halted && cpu.cycle < maxCycles) {
    cpu.step();
    if (cpu.gpioOut !== last) { seq.push(cpu.gpioOut); last = cpu.gpioOut; }
  }
  return seq;
}
const run = (cpu, n) => { for (let i = 0; i < n; i++) cpu.step(); };

test('todos os programas de exemplo montam e cabem na ROM', () => {
  const ids = new Set();
  P.list.forEach(p => {
    assert.ok(!ids.has(p.id), 'id repetido: ' + p.id); ids.add(p.id);
    assert.ok(p.group && p.title && p.desc, p.id + ': faltam campos');
    const a = AC.assemble(p.code);
    assert.deepStrictEqual(a.errors, [], p.id);
    assert.ok(a.size <= 128, p.id);
  });
  assert.ok(P.list.length >= 18);
});

test('pisca-pisca: LEDs alternam 0xFF e 0x00', () => {
  const seq = ledChanges(loadProg('pisca'), 30000);
  assert.deepStrictEqual(seq.slice(0, 6), [0xff, 0x00, 0xff, 0x00, 0xff, 0x00]);
});

test('corredor: um LED percorre os bits 0..7 e recomeça', () => {
  const seq = ledChanges(loadProg('corredor'), 50000);
  assert.deepStrictEqual(seq.slice(0, 10), [1, 2, 4, 8, 16, 32, 64, 128, 1, 2]);
});

test('contador binário: 1, 2, 3, 4…', () => {
  assert.deepStrictEqual(ledChanges(loadProg('binario'), 30000).slice(0, 5), [1, 2, 3, 4, 5]);
});

test('contador de apertos: conta só as vezes em que a chave 0 é ligada', () => {
  const cpu = loadProg('apertos');
  run(cpu, 300);
  for (let k = 0; k < 3; k++) { cpu.gpioIn = 1; run(cpu, 300); cpu.gpioIn = 0; run(cpu, 300); }
  assert.strictEqual(cpu.gpioOut, 3);
  cpu.gpioIn = 0x02; run(cpu, 300); cpu.gpioIn = 0; run(cpu, 300);   // outra chave: não conta
  assert.strictEqual(cpu.gpioOut, 3);
});

test('roleta: gira com a chave 0 ligada (x ← 5x+1) e congela ao desligar', () => {
  const cpu = loadProg('roleta');
  const seq = ledChanges(cpu, 3000);
  let x = 7, esperado = [];
  for (let i = 0; i < seq.length; i++) { x = (5 * x + 1) & 255; esperado.push(x); }
  assert.ok(seq.length > 5);
  assert.deepStrictEqual(seq, esperado);
  cpu.gpioIn = 0;
  run(cpu, 200);                       // deixa o sincronizador e o laço assentarem
  const v = cpu.gpioOut;
  run(cpu, 2000);
  assert.strictEqual(cpu.gpioOut, v, 'deveria ficar parada');
});

test('multiplicação por somas: 7 × 6 = 42', () => {
  const cpu = loadProg('multiplica');
  run(cpu, 5000);
  assert.ok(cpu.halted);
  assert.strictEqual(cpu.gpioOut, 42);
});

test('Fibonacci: 1 2 3 5 8 13 21 34 55 89 144 233 e depois 0xFF', () => {
  const cpu = loadProg('fibonacci');
  const seq = ledChanges(cpu, 200000);
  assert.deepStrictEqual(seq, [1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 255]);
  assert.ok(cpu.halted);
});

test('quadrados perfeitos: 1, 4, 9 … 225', () => {
  const cpu = loadProg('quadrados');
  const seq = ledChanges(cpu, 200000);
  assert.deepStrictEqual(seq, Array.from({ length: 15 }, (_, i) => (i + 1) * (i + 1)));
  assert.ok(cpu.halted);
});

test('UART: alfabeto A–Z e quebra de linha', () => {
  const cpu = loadProg('alfabeto');
  while (!cpu.halted && cpu.cycle < 100000) cpu.step();
  assert.ok(cpu.halted);
  run(cpu, 1000);
  assert.strictEqual(cpu.console, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ\n');
});

test('UART: eco em maiúsculas converte só a-z', () => {
  const cpu = loadProg('maiusculas');
  for (const ch of 'ola, Mundo {z`a@Z9!') cpu.sendSerialByte(ch.charCodeAt(0));
  run(cpu, 20 * 800);
  assert.strictEqual(cpu.console, 'OLA, MUNDO {Z`A@Z9!');
});

test('UART: vários caracteres digitados de uma vez chegam todos, na ordem', () => {
  const cpu = loadProg('eco-uart');
  for (const ch of 'abcdef') cpu.sendSerialByte(ch.charCodeAt(0));
  run(cpu, 8 * 450);
  assert.strictEqual(cpu.console, 'abcdef');
});

test('UART: contador de teclas', () => {
  const cpu = loadProg('teclas');
  for (const ch of 'hello') cpu.sendSerialByte(ch.charCodeAt(0));
  run(cpu, 6 * 450);
  assert.strictEqual(cpu.gpioOut, 5);
});

test('UART: somador de dígitos (3 e 4 → 7; 9 e 0 → 9)', () => {
  let cpu = loadProg('soma-digitos');
  cpu.sendSerialByte(0x33); cpu.sendSerialByte(0x34);
  run(cpu, 3000);
  assert.strictEqual(cpu.console, '7');
  cpu = loadProg('soma-digitos');
  cpu.sendSerialByte(0x39); cpu.sendSerialByte(0x30);
  run(cpu, 3000);
  assert.strictEqual(cpu.console, '9');
});

test('foguete: LEDs 5,4,3,2,1 e depois 0xFF; UART escreve GO', () => {
  const cpu = loadProg('foguete');
  const seq = ledChanges(cpu, 200000);
  assert.deepStrictEqual(seq, [5, 4, 3, 2, 1, 255]);
  run(cpu, 1500);
  assert.strictEqual(cpu.console, 'GO');
});

test('montador: apóstrofo em comentário não atrapalha e \';\' pode ser literal', () => {
  assert.deepStrictEqual(AC.assemble("NOP ; o x' dele").errors, []);
  assert.strictEqual(AC.assemble("LDI A,';'").bytes[1], 59);
});

console.log(`\n${passed} testes passaram` + (process.exitCode ? ' (HÁ FALHAS)' : ''));
