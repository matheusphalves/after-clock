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

console.log(`\n${passed} testes passaram` + (process.exitCode ? ' (HÁ FALHAS)' : ''));
