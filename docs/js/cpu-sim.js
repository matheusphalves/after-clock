/*
 * Modelo em JavaScript do computador After Clock.
 *
 * Reproduz, ciclo a ciclo, o comportamento do VHDL em hw/ (control_unit, program_counter,
 * memory_address_register, instruction_register, register_a/b, alu, bus_mux, address_decoder,
 * rom_128x8, ram_256x8 e io_peripherals). Serve para estudar o funcionamento no navegador.
 * O teste docs/test/cpu-sim.test.js confere este modelo contra o VHDL.
 */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.AfterClock = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  // ---------------------------------------------------------------- constantes
  const BUS = { NONE: 0, PC: 1, A: 2, ALU: 3, ROM: 4, RAM: 5, IO: 6, OPERAND: 7 };
  const BUS_NAMES = ['NONE', 'PC', 'A', 'ALU', 'ROM', 'RAM', 'IO', 'OPERAND'];
  const ALU_OP = { ADD: 0, SUB: 1, AND: 2, OR: 3, XOR: 4, NOTA: 5 };
  const ALU_NAMES = ['ADD', 'SUB / CMP', 'AND', 'OR', 'XOR', 'NOT A', 'PASS A', 'ZERO'];

  const STATES = [
    'FETCH_MAR_OP', 'FETCH_READ_OP', 'FETCH_IR_OP',
    'FETCH_MAR_ARG', 'FETCH_READ_ARG', 'FETCH_IR_ARG',
    'EXECUTE', 'MEM_READ', 'MEM_LOAD', 'MEM_STORE', 'HALTED'
  ];
  const S = {};
  STATES.forEach((n, i) => { S[n] = i; });

  // Tabela da ISA (notes/isa-e-mapa-memoria.md). operand: 'imm' | 'addr' | 'target' | null
  const INSTRUCTIONS = [
    { op: 0x00, name: 'NOP',   operand: null,     text: 'não faz nada' },
    { op: 0x01, name: 'HLT',   operand: null,     text: 'para a CPU até o reset' },
    { op: 0x10, name: 'LDI A', operand: 'imm',    text: 'A ← valor imediato' },
    { op: 0x11, name: 'LDI B', operand: 'imm',    text: 'B ← valor imediato' },
    { op: 0x12, name: 'LDA',   operand: 'addr',   text: 'A ← memória[endereço]' },
    { op: 0x13, name: 'STA',   operand: 'addr',   text: 'memória[endereço] ← A' },
    { op: 0x14, name: 'LDB',   operand: 'addr',   text: 'B ← memória[endereço]' },
    { op: 0x20, name: 'ADD',   operand: null,     text: 'A ← A + B (atualiza Z C N V)' },
    { op: 0x21, name: 'SUB',   operand: null,     text: 'A ← A − B (atualiza Z C N V)' },
    { op: 0x22, name: 'CMP',   operand: null,     text: 'calcula A − B só para as flags' },
    { op: 0x23, name: 'AND',   operand: null,     text: 'A ← A AND B' },
    { op: 0x24, name: 'OR',    operand: null,     text: 'A ← A OR B' },
    { op: 0x25, name: 'XOR',   operand: null,     text: 'A ← A XOR B' },
    { op: 0x26, name: 'NOTA',  operand: null,     text: 'A ← NOT A' },
    { op: 0x30, name: 'JMP',   operand: 'target', text: 'PC ← destino' },
    { op: 0x31, name: 'JZ',    operand: 'target', text: 'salta se Z = 1' },
    { op: 0x32, name: 'JNZ',   operand: 'target', text: 'salta se Z = 0' },
    { op: 0x33, name: 'JC',    operand: 'target', text: 'salta se C = 1' },
    { op: 0x34, name: 'JN',    operand: 'target', text: 'salta se N = 1' }
  ];
  const BY_OP = {};
  const BY_NAME = {};
  INSTRUCTIONS.forEach(i => { BY_OP[i.op] = i; BY_NAME[i.name] = i; });

  const hex2 = v => '0x' + (v & 0xff).toString(16).toUpperCase().padStart(2, '0');

  function disassemble(op, operand) {
    const i = BY_OP[op];
    if (!i) return `??? (${hex2(op)})`;
    if (!i.operand) return i.name;
    if (i.name.startsWith('LDI')) return `${i.name}, ${hex2(operand)}`;
    return `${i.name} ${hex2(operand)}`;
  }

  // ---------------------------------------------------------------- ULA (alu.vhd)
  function aluCompute(a, b, op) {
    let res = 0, c = 0, v = 0;
    if (op === ALU_OP.ADD) {
      const t = a + b;
      res = t & 0xff; c = (t >> 8) & 1;
      v = (!((a ^ b) & 0x80) && ((a ^ res) & 0x80)) ? 1 : 0;
    } else if (op === ALU_OP.SUB) {
      const t = a + ((~b) & 0xff) + 1;           // inverte só os 8 bits de B
      res = t & 0xff; c = (t >> 8) & 1;          // C = 1 significa "sem borrow" (A >= B)
      v = (((a ^ b) & 0x80) && ((a ^ res) & 0x80)) ? 1 : 0;
    } else if (op === ALU_OP.AND) res = a & b;
    else if (op === ALU_OP.OR) res = a | b;
    else if (op === ALU_OP.XOR) res = a ^ b;
    else if (op === ALU_OP.NOTA) res = (~a) & 0xff;
    else if (op === 6) res = a;
    return { res, z: res === 0 ? 1 : 0, c, n: (res >> 7) & 1, v };
  }

  // ---------------------------------------------------------------- unidade de controle (saídas de Moore)
  function controlOutputs(s) {
    const o = {
      pc_enable: 0, pc_increment: 0, pc_load: 0, pc_out_enable: 0,
      mar_load: 0, load_opcode: 0, load_operand: 0,
      load_a: 0, a_out_enable: 0, load_b: 0,
      alu_op: ALU_OP.ADD, flags_write: 0, alu_out_enable: 0,
      mem_read: 0, mem_write: 0, bus_sel: BUS.NONE
    };
    const op = s.opcode;
    switch (s.state) {
      case S.FETCH_MAR_OP: case S.FETCH_MAR_ARG:
        o.bus_sel = BUS.PC; o.pc_out_enable = 1; o.mar_load = 1; break;
      case S.FETCH_READ_OP: case S.FETCH_READ_ARG:
        o.mem_read = 1; o.pc_enable = 1; o.pc_increment = 1; break;
      case S.FETCH_IR_OP:
        o.bus_sel = s.memSrc; o.load_opcode = 1; break;
      case S.FETCH_IR_ARG:
        o.bus_sel = s.memSrc; o.load_operand = 1; break;
      case S.EXECUTE: {
        let jump = false;
        switch (op) {
          case 0x10: o.bus_sel = BUS.OPERAND; o.load_a = 1; break;
          case 0x11: o.bus_sel = BUS.OPERAND; o.load_b = 1; break;
          case 0x12: case 0x14: case 0x13: o.bus_sel = BUS.OPERAND; o.mar_load = 1; break;
          case 0x20: case 0x21: case 0x22: case 0x23: case 0x24: case 0x25: case 0x26:
            o.flags_write = 1;
            o.alu_op = { 0x20: ALU_OP.ADD, 0x21: ALU_OP.SUB, 0x22: ALU_OP.SUB, 0x23: ALU_OP.AND,
                         0x24: ALU_OP.OR, 0x25: ALU_OP.XOR, 0x26: ALU_OP.NOTA }[op];
            if (op !== 0x22) { o.alu_out_enable = 1; o.bus_sel = BUS.ALU; o.load_a = 1; }
            break;
          case 0x30: jump = true; break;
          case 0x31: jump = s.z === 1; break;
          case 0x32: jump = s.z === 0; break;
          case 0x33: jump = s.c === 1; break;
          case 0x34: jump = s.n === 1; break;
          default: break;                        // NOP, HLT e opcodes indefinidos
        }
        if (jump) { o.bus_sel = BUS.OPERAND; o.pc_enable = 1; o.pc_load = 1; }
        break;
      }
      case S.MEM_READ: o.mem_read = 1; break;
      case S.MEM_LOAD:
        o.bus_sel = s.memSrc;
        if (op === 0x12) o.load_a = 1; else o.load_b = 1;
        break;
      case S.MEM_STORE:
        o.bus_sel = BUS.A; o.a_out_enable = 1; o.mem_write = 1; break;
      default: break;
    }
    return o;
  }

  // ---------------------------------------------------------------- computador
  class Computer {
    constructor(opts) {
      opts = opts || {};
      this.txCycles = opts.txCycles || 80;       // ciclos por caractere na UART simulada
      this.rxGap = opts.rxGap || 2 * this.txCycles; // intervalo entre caracteres vindos do terminal (digitar é mais lento que o baud)
      this.rom = new Uint8Array(128);
      this.ram = new Uint8Array(256);
      this.romData = 0;                          // saída registrada da ROM
      this.ramData = 0;                          // saída registrada da RAM
      this.gpioIn = 0;
      this.gpioS1 = 0; this.gpioS2 = 0;
      this.console = '';
      this.rxQueue = [];
      this.reset();
    }

    loadRom(bytes) {
      this.rom.fill(0);
      for (let i = 0; i < Math.min(128, bytes.length); i++) this.rom[i] = bytes[i];
    }

    // Reset síncrono: zera os registradores da CPU e da E/S. As memórias NÃO são apagadas.
    reset() {
      this.pc = 0; this.mar = 0; this.opcode = 0; this.operand = 0;
      this.a = 0; this.b = 0;
      this.z = 0; this.c = 0; this.n = 0; this.v = 0;
      this.state = S.FETCH_MAR_OP; this.memSrc = BUS.NONE;
      this.ioRdata = 0; this.rxByte = 0; this.rxValid = 0; this.frameError = 0;
      this.gpioOut = 0; this.txCnt = 0; this.txChar = 0;
      this.rxQueue = []; this.rxCnt = 0;
      this.cycle = 0; this.instrCount = 0;
      this.lastTrace = null;
    }

    get halted() { return this.state === S.HALTED; }
    get txBusy() { return this.txCnt > 0; }
    get status() { return (this.frameError << 2) | ((this.txBusy ? 0 : 1) << 1) | this.rxValid; }

    sendSerialByte(ch) { this.rxQueue.push(ch & 0xff); }

    // Avança UM ciclo de clock. Devolve um "trace" descrevendo o que aconteceu.
    step() {
      const s = this;
      const o = controlOutputs(s);
      const rd = o.mem_read, wr = o.mem_write, req = rd | wr;
      const addr = s.mar;

      // decodificador de endereços (address_decoder.vhd)
      const dec = {
        rom_ce: (addr <= 0x7f && rd) ? 1 : 0,
        ram_ce: (addr >= 0x80 && addr <= 0xdf && req) ? 1 : 0,
        io_sel: (addr >= 0xe0 && addr <= 0xe3 && req) ? 1 : 0
      };
      const target = dec.rom_ce ? 'ROM' : dec.ram_ce ? 'RAM' : dec.io_sel ? 'E/S' : null;

      // ULA e BUS_MUX (bus_mux.vhd)
      const alu = aluCompute(s.a, s.b, o.alu_op);
      const sources = [
        0,
        o.pc_out_enable ? s.pc : 0,
        o.a_out_enable ? s.a : 0,
        o.alu_out_enable ? alu.res : 0,
        s.romData, s.ramData, s.ioRdata, s.operand
      ];
      const dbus = sources[o.bus_sel];

      // ---- valores do próximo ciclo (tudo calculado com os valores ANTES da borda de clock)
      const n = {
        pc: s.pc, mar: s.mar, opcode: s.opcode, operand: s.operand, a: s.a, b: s.b,
        z: s.z, c: s.c, nf: s.n, v: s.v, state: s.state, memSrc: s.memSrc,
        romData: s.romData, ramData: s.ramData, ioRdata: s.ioRdata,
        rxByte: s.rxByte, rxValid: s.rxValid, frameError: s.frameError, gpioOut: s.gpioOut,
        txCnt: s.txCnt, txChar: s.txChar
      };
      const events = [];
      const dest = [];

      if (o.pc_enable) {
        if (o.pc_load) { n.pc = dbus; events.push(`PC ← ${hex2(dbus)} (salto)`); dest.push('pc'); }
        else if (o.pc_increment) { n.pc = (s.pc + 1) & 0xff; events.push(`PC ← PC + 1 = ${hex2(n.pc)}`); dest.push('pc'); }
      }
      if (o.mar_load) { n.mar = dbus; events.push(`MAR ← ${hex2(dbus)}`); dest.push('mar'); }
      if (o.load_opcode) { n.opcode = dbus; events.push(`IR.opcode ← ${hex2(dbus)} (${disassemble(dbus, 0).split(' ')[0]})`); dest.push('ir'); }
      if (o.load_operand) { n.operand = dbus; events.push(`IR.operando ← ${hex2(dbus)}`); dest.push('ir'); }
      if (o.load_a) { n.a = dbus; events.push(`A ← ${hex2(dbus)}`); dest.push('a'); }
      if (o.load_b) { n.b = dbus; events.push(`B ← ${hex2(dbus)}`); dest.push('b'); }
      if (o.flags_write) {
        n.z = alu.z; n.c = alu.c; n.nf = alu.n; n.v = alu.v;
        events.push(`Flags ← Z=${alu.z} C=${alu.c} N=${alu.n} V=${alu.v}`);
        dest.push('alu');
      }

      // memórias (leitura registrada: o dado só aparece no ciclo seguinte)
      if (dec.rom_ce) { n.romData = s.rom[addr & 0x7f]; events.push(`ROM[${hex2(addr & 0x7f)}] lida → ${hex2(n.romData)} (disponível no próximo ciclo)`); }
      let ramWrite = null;
      if (dec.ram_ce) {
        if (wr) { ramWrite = { addr, value: dbus }; events.push(`RAM[${hex2(addr)}] ← ${hex2(dbus)}`); dest.push('ram'); }
        else { n.ramData = s.ram[addr]; events.push(`RAM[${hex2(addr)}] lida → ${hex2(n.ramData)} (disponível no próximo ciclo)`); }
      }

      // E/S (io_peripherals.vhd)
      const readEn = dec.io_sel && rd, writeEn = dec.io_sel && wr, ioAddr = addr & 3;
      let txStart = false;
      if (writeEn && ioAddr === 0 && !s.txBusy) txStart = true;
      if (readEn && ioAddr === 0) { n.rxValid = 0; n.frameError = 0; }
      // chegada de caracteres: um por vez, com o intervalo de um quadro entre eles (como numa serial real)
      if (s.rxCnt > 0) s.rxCnt--;
      let rxDone = false;
      if (s.rxQueue.length && s.rxCnt === 0) {
        rxDone = true; n.rxByte = s.rxQueue.shift(); n.rxValid = 1; s.rxCnt = s.rxGap;
        events.push(`UART RX recebeu ${hex2(n.rxByte)}`);
      }
      if (writeEn && ioAddr === 3) { n.gpioOut = dbus; events.push(`GPIO_OUT ← ${hex2(dbus)} (LEDs)`); dest.push('io'); }
      if (txStart) { n.txCnt = s.txCycles; n.txChar = dbus; events.push(`UART TX: inicia envio de ${hex2(dbus)}`); dest.push('io'); }
      else if (s.txCnt > 0) {
        n.txCnt = s.txCnt - 1;
        if (n.txCnt === 0) { s.console += String.fromCharCode(s.txChar); events.push(`UART TX: caractere ${hex2(s.txChar)} enviado`); }
      }
      if (writeEn && (ioAddr === 1 || ioAddr === 2)) events.push('escrita em registrador somente leitura: ignorada');
      if (readEn) {
        n.ioRdata = ioAddr === 0 ? s.rxByte : ioAddr === 1 ? s.status : ioAddr === 2 ? s.gpioS2 : s.gpioOut;
        events.push(`E/S[${hex2(0xe0 + ioAddr)}] lida → ${hex2(n.ioRdata)} (disponível no próximo ciclo)`);
      }
      void rxDone;

      // memória de origem da leitura (mem_src) e próximo estado da FSM
      if (rd) {
        n.memSrc = dec.rom_ce ? BUS.ROM : dec.ram_ce ? BUS.RAM : dec.io_sel ? BUS.IO : BUS.NONE;
      }
      switch (s.state) {
        case S.FETCH_MAR_OP: n.state = S.FETCH_READ_OP; break;
        case S.FETCH_READ_OP: n.state = S.FETCH_IR_OP; break;
        case S.FETCH_IR_OP: n.state = S.FETCH_MAR_ARG; break;
        case S.FETCH_MAR_ARG: n.state = S.FETCH_READ_ARG; break;
        case S.FETCH_READ_ARG: n.state = S.FETCH_IR_ARG; break;
        case S.FETCH_IR_ARG: n.state = S.EXECUTE; break;
        case S.EXECUTE:
          if (s.opcode === 0x01) n.state = S.HALTED;
          else if (s.opcode === 0x12 || s.opcode === 0x14) n.state = S.MEM_READ;
          else if (s.opcode === 0x13) n.state = S.MEM_STORE;
          else n.state = S.FETCH_MAR_OP;
          break;
        case S.MEM_READ: n.state = S.MEM_LOAD; break;
        case S.MEM_LOAD: case S.MEM_STORE: n.state = S.FETCH_MAR_OP; break;
        default: break;
      }

      const trace = {
        cycle: s.cycle + 1, state: s.state, nextState: n.state, outputs: o, decoder: dec, target,
        dbus, busSel: o.bus_sel, sources, alu, events, dest, pcBefore: s.pc, marBefore: s.mar,
        opcodeBefore: s.opcode, operandBefore: s.operand,
        memAccess: (rd || wr) ? { addr, kind: wr ? 'write' : 'read', target } : null
      };

      // ---- borda de clock: aplica tudo de uma vez
      s.pc = n.pc; s.mar = n.mar; s.opcode = n.opcode; s.operand = n.operand;
      s.a = n.a; s.b = n.b; s.z = n.z; s.c = n.c; s.n = n.nf; s.v = n.v;
      s.state = n.state; s.memSrc = n.memSrc;
      s.romData = n.romData; s.ramData = n.ramData; s.ioRdata = n.ioRdata;
      s.rxByte = n.rxByte; s.rxValid = n.rxValid; s.frameError = n.frameError;
      s.gpioOut = n.gpioOut; s.txCnt = n.txCnt; s.txChar = n.txChar;
      if (ramWrite) s.ram[ramWrite.addr] = ramWrite.value;
      s.gpioS2 = s.gpioS1; s.gpioS1 = s.gpioIn;
      s.cycle++;
      if (trace.state === S.EXECUTE) s.instrCount++;
      s.lastTrace = trace;
      return trace;
    }

    // Executa até começar a próxima instrução (ou parar em HLT).
    stepInstruction(limit) {
      limit = limit || 2000;
      const traces = [];
      for (let i = 0; i < limit; i++) {
        traces.push(this.step());
        if (this.state === S.FETCH_MAR_OP || this.halted) break;
      }
      return traces;
    }
  }

  // ---------------------------------------------------------------- montador
  function parseNumber(tok) {
    tok = tok.trim();
    if (/^'.'$/.test(tok)) return tok.charCodeAt(1);
    if (/^0x[0-9a-f]+$/i.test(tok)) return parseInt(tok, 16);
    if (/^0b[01]+$/i.test(tok)) return parseInt(tok.slice(2), 2);
    if (/^\d+$/.test(tok)) return parseInt(tok, 10);
    return NaN;
  }

  // Remove o comentário (de ';' até o fim), respeitando literais de caractere como ';' em 'x'.
  function stripComment(line) {
    for (let i = 0; i < line.length; i++) {
      if (line[i] === "'" && line[i + 2] === "'") { i += 2; continue; }   // literal 'x'
      if (line[i] === ';') return line.slice(0, i);
    }
    return line;
  }

  function assemble(source) {
    const errors = [];
    const items = [];
    source.split(/\r?\n/).forEach((raw, idx) => {
      const lineNo = idx + 1;
      let line = stripComment(raw).trim();
      if (!line) return;
      let label = null;
      const m = line.match(/^([A-Za-z_][A-Za-z0-9_]*)\s*:\s*(.*)$/);
      if (m) { label = m[1]; line = m[2].trim(); }
      items.push({ label, text: line, lineNo });
    });

    const labels = {};
    let addr = 0;
    items.forEach(it => {
      if (it.label) {
        if (it.label in labels) errors.push({ line: it.lineNo, msg: `rótulo repetido: ${it.label}` });
        labels[it.label] = addr;
      }
      if (it.text) { it.addr = addr; addr += 2; }
    });
    if (addr > 128) errors.push({ line: 0, msg: `o programa tem ${addr} bytes e a ROM só tem 128` });

    const bytes = new Uint8Array(128);
    const listing = [];
    items.forEach(it => {
      if (!it.text) return;
      const mm = it.text.match(/^([A-Za-z]+)\s*(.*)$/);
      if (!mm) { errors.push({ line: it.lineNo, msg: `não entendi: ${it.text}` }); return; }
      let mnem = mm[1].toUpperCase();
      let arg = mm[2].trim();
      let key = mnem;
      let operandTok = arg;
      if (mnem === 'LDI') {
        const parts = arg.split(',');
        const reg = (parts[0] || '').trim().toUpperCase();
        if (parts.length !== 2 || (reg !== 'A' && reg !== 'B')) {
          errors.push({ line: it.lineNo, msg: 'use LDI A,valor ou LDI B,valor' }); return;
        }
        key = 'LDI ' + reg; operandTok = parts[1].trim();
      }
      const info = BY_NAME[key];
      if (!info) { errors.push({ line: it.lineNo, msg: `instrução desconhecida: ${mnem}` }); return; }
      let operand = 0;
      if (info.operand) {
        if (!operandTok) { errors.push({ line: it.lineNo, msg: `${key} precisa de um operando` }); return; }
        operand = operandTok in labels ? labels[operandTok] : parseNumber(operandTok);
        if (Number.isNaN(operand) || operand < 0 || operand > 255) {
          errors.push({ line: it.lineNo, msg: `operando inválido: ${operandTok}` }); return;
        }
      } else if (arg) {
        errors.push({ line: it.lineNo, msg: `${key} não tem operando` }); return;
      }
      if (it.addr < 128) { bytes[it.addr] = info.op; bytes[it.addr + 1] = operand; }
      listing.push({ addr: it.addr, op: info.op, operand, text: it.text, label: it.label, line: it.lineNo });
    });
    return { bytes, listing, labels, size: addr, errors };
  }

  return {
    BUS, BUS_NAMES, ALU_OP, ALU_NAMES, STATES, S, INSTRUCTIONS, BY_OP, BY_NAME,
    Computer, assemble, disassemble, aluCompute, controlOutputs, hex2
  };
});
