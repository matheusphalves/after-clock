#!/usr/bin/env python3
"""Montador da CPU v2 do After Clock (8 bits de dados, 16 bits de endereço).

Uso:
    python3 sw/tools/asm.py programa.asm --rom-pkg hw/v2/memory/rom_image_pkg.vhd \
        --hex saida.hex --lst saida.lst

Sintaxe (maiúsculas e minúsculas tanto faz):
    ; comentário               rotulo:   NOME EQU expr
    ORG expr                   DB 1, 'A', "texto", 0x0D        DW expr, expr   (little-endian)
    DS n                       (reserva n bytes zerados)
Instruções (ver notes/isa-v2.md):
    1 byte : NOP HLT RET  INC HL  DEC HL  PUSH A  POP A  MOV B,A  LDA (HL)  STA (HL)  LDB (HL)
             ADD SUB CMP AND OR XOR NOT SHL SHR
    2 bytes: LDI A,imm8   LDI B,imm8
    3 bytes: LDA end  STA end  LDB end  LDI HL,imm16  LDI SP,imm16
             JMP JZ JNZ JC JN end   CALL end
Expressões: números (123, 0x7F, $7F, 0b101, 'A'), rótulos, EQU, e +/-; prefixos < (byte baixo)
e > (byte alto). Operandos de 8 bits aceitam -128..255.
"""
import argparse
import re
import sys

ONE = {
    'NOP': 0x00, 'HLT': 0x01, 'LDA (HL)': 0x02, 'STA (HL)': 0x03, 'LDB (HL)': 0x04,
    'INC HL': 0x05, 'DEC HL': 0x06, 'PUSH A': 0x07, 'POP A': 0x08, 'RET': 0x09, 'MOV B,A': 0x0A,
    'ADD': 0x20, 'SUB': 0x21, 'CMP': 0x22, 'AND': 0x23, 'OR': 0x24, 'XOR': 0x25,
    'NOT': 0x26, 'SHL': 0x27, 'SHR': 0x28,
}
TWO = {'LDI A': 0x40, 'LDI B': 0x41}
THREE = {
    'LDA': 0x80, 'STA': 0x81, 'LDB': 0x82, 'LDI HL': 0x83, 'LDI SP': 0x84,
    'JMP': 0x90, 'JZ': 0x91, 'JNZ': 0x92, 'JC': 0x93, 'JN': 0x94, 'CALL': 0x98,
}
ROM_SIZE = 4096


class AsmError(Exception):
    def __init__(self, line, msg):
        super().__init__(f'linha {line}: {msg}')
        self.line, self.msg = line, msg


def strip_comment(line):
    out, quote = [], None
    for i, ch in enumerate(line):
        if quote:
            out.append(ch)
            if ch == quote:
                quote = None
        elif ch in ('"', "'"):
            # 'x' é literal de caractere; um apóstrofo solto num comentário não chega aqui
            quote = ch
            out.append(ch)
        elif ch == ';':
            break
        else:
            out.append(ch)
    return ''.join(out).strip()


def split_args(text):
    """Separa por vírgula respeitando aspas."""
    args, cur, quote = [], '', None
    for ch in text:
        if quote:
            cur += ch
            if ch == quote:
                quote = None
        elif ch in ('"', "'"):
            quote = ch
            cur += ch
        elif ch == ',':
            args.append(cur.strip())
            cur = ''
        else:
            cur += ch
    if cur.strip() or args:
        args.append(cur.strip())
    return args


def parse_atom(tok, symbols, line):
    tok = tok.strip()
    if len(tok) == 3 and tok[0] == "'" and tok[2] == "'":
        return ord(tok[1])
    if re.fullmatch(r'0[xX][0-9a-fA-F]+', tok):
        return int(tok, 16)
    if re.fullmatch(r'\$[0-9a-fA-F]+', tok):
        return int(tok[1:], 16)
    if re.fullmatch(r'0[bB][01]+', tok):
        return int(tok[2:], 2)
    if re.fullmatch(r'\d+', tok):
        return int(tok)
    if re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]*', tok):
        key = tok.upper()
        if key in symbols:
            return symbols[key]
        raise AsmError(line, f'símbolo não definido: {tok}')
    raise AsmError(line, f'expressão inválida: {tok!r}')


def eval_expr(text, symbols, line):
    text = text.strip()
    if not text:
        raise AsmError(line, 'expressão vazia')
    mode = None
    if text[0] in '<>':
        mode, text = text[0], text[1:].strip()
    # divide em termos mantendo os sinais; aspas simples protegem '+' e '-' em literais
    tokens = re.findall(r"'.'|[+-]|[^+\-\s]+", text)
    total, sign, expect_term = 0, 1, True
    for t in tokens:
        if t in '+-' and len(t) == 1 and not (t == "'"):
            if t == '-' and expect_term:
                sign = -sign
            elif t == '+' and expect_term:
                pass
            else:
                sign = 1 if t == '+' else -1
                expect_term = True
            continue
        total += sign * parse_atom(t, symbols, line)
        sign, expect_term = 1, False
    if mode == '<':
        return total & 0xFF
    if mode == '>':
        return (total >> 8) & 0xFF
    return total


def classify(mnemonic, operands, line):
    """Devolve (chave da tabela, tamanho em bytes, expressão do operando ou None)."""
    m = mnemonic.upper()
    ops = [o.strip() for o in operands]
    flat = ','.join(ops).upper().replace(' ', '')
    if m == 'LDI':
        if len(ops) != 2 or ops[0].upper() not in ('A', 'B', 'HL', 'SP'):
            raise AsmError(line, 'use LDI A,v  LDI B,v  LDI HL,v  LDI SP,v')
        key = 'LDI ' + ops[0].upper()
        return key, (2 if key in TWO else 3), ops[1]
    if m in ('INC', 'DEC') and flat == 'HL':
        return f'{m} HL', 1, None
    if m in ('PUSH', 'POP') and flat == 'A':
        return f'{m} A', 1, None
    if m == 'MOV' and flat == 'B,A':
        return 'MOV B,A', 1, None
    if m in ('LDA', 'STA', 'LDB') and flat == '(HL)':
        return f'{m} (HL)', 1, None
    if m in ONE:
        if ops:
            raise AsmError(line, f'{m} não tem operando')
        return m, 1, None
    if m in THREE:
        if len(ops) != 1 or not ops[0]:
            raise AsmError(line, f'{m} precisa de um endereço')
        return m, 3, ops[0]
    raise AsmError(line, f'instrução desconhecida: {mnemonic} {" ".join(operands)}'.rstrip())


def parse_lines(source):
    items = []
    for n, raw in enumerate(source.splitlines(), 1):
        line = strip_comment(raw)
        if not line:
            continue
        labels = []
        while True:
            m = re.match(r'^([A-Za-z_][A-Za-z0-9_]*)\s*:\s*(.*)$', line)
            if not m:
                break
            labels.append(m.group(1))
            line = m.group(2).strip()
        items.append({'n': n, 'labels': labels, 'text': line, 'raw': raw.rstrip()})
    return items


def assemble(source):
    items = parse_lines(source)
    symbols = {}
    # ---- passo 1: endereços e EQU
    pc = 0
    for it in items:
        n = it['n']
        for lab in it['labels']:
            if lab.upper() in symbols:
                raise AsmError(n, f'símbolo repetido: {lab}')
            symbols[lab.upper()] = pc
        text = it['text']
        it['addr'] = pc
        if not text:
            continue
        m = re.match(r'^([A-Za-z_][A-Za-z0-9_]*)\s+EQU\s+(.*)$', text, re.I)
        if m:
            name = m.group(1).upper()
            if name in symbols:
                raise AsmError(n, f'símbolo repetido: {m.group(1)}')
            symbols[name] = eval_expr(m.group(2), symbols, n)
            it['kind'] = 'equ'
            continue
        head, _, rest = text.partition(' ')
        h = head.upper()
        if h == 'ORG':
            pc = eval_expr(rest, symbols, n)
            if not 0 <= pc <= 0xFFFF:
                raise AsmError(n, 'ORG fora de 0x0000-0xFFFF')
            it['kind'], it['addr'] = 'org', pc
            continue
        if h == 'DB':
            it['kind'] = 'db'
            it['args'] = split_args(rest)
            size = 0
            for a in it['args']:
                size += len(a[1:-1]) if (len(a) >= 2 and a[0] == '"' and a[-1] == '"') else 1
            it['size'] = size
            pc += size
            continue
        if h == 'DW':
            it['kind'] = 'dw'
            it['args'] = split_args(rest)
            it['size'] = 2 * len(it['args'])
            pc += it['size']
            continue
        if h == 'DS':
            it['kind'] = 'ds'
            it['count'] = eval_expr(rest, symbols, n)
            it['size'] = it['count']
            pc += it['count']
            continue
        key, size, expr = classify(head, split_args(rest) if rest.strip() else [], n)
        it.update(kind='ins', key=key, size=size, expr=expr)
        pc += size
        if pc > 0x10000:
            raise AsmError(n, 'programa ultrapassa 0xFFFF')

    # ---- passo 2: bytes
    image = {}

    def put(addr, value, n):
        if addr in image:
            raise AsmError(n, f'sobreposição de código/dados no endereço 0x{addr:04X}')
        if not 0 <= addr <= 0xFFFF:
            raise AsmError(n, 'endereço fora da memória')
        image[addr] = value & 0xFF

    listing = []
    for it in items:
        n, kind = it['n'], it.get('kind')
        emitted = []
        if kind == 'ins':
            key = it['key']
            addr = it['addr']
            if key in ONE:
                emitted = [ONE[key]]
            elif key in TWO:
                v = eval_expr(it['expr'], symbols, n)
                if not -128 <= v <= 255:
                    raise AsmError(n, f'valor {v} não cabe em 8 bits')
                emitted = [TWO[key], v & 0xFF]
            else:
                v = eval_expr(it['expr'], symbols, n)
                if not -32768 <= v <= 0xFFFF:
                    raise AsmError(n, f'valor {v} não cabe em 16 bits')
                emitted = [THREE[key], v & 0xFF, (v >> 8) & 0xFF]
        elif kind == 'db':
            for a in it['args']:
                if len(a) >= 2 and a[0] == '"' and a[-1] == '"':
                    emitted += [ord(c) for c in a[1:-1]]
                else:
                    v = eval_expr(a, symbols, n)
                    if not -128 <= v <= 255:
                        raise AsmError(n, f'valor {v} não cabe em um byte')
                    emitted.append(v & 0xFF)
        elif kind == 'dw':
            for a in it['args']:
                v = eval_expr(a, symbols, n)
                emitted += [v & 0xFF, (v >> 8) & 0xFF]
        elif kind == 'ds':
            emitted = [0] * it['count']
        for i, b in enumerate(emitted):
            put(it['addr'] + i, b, n)
        listing.append((it['addr'], emitted, it['raw'], kind))
    return image, symbols, listing


def rom_package(image, name='rom_image_pkg'):
    rom = {a: b for a, b in image.items() if a < ROM_SIZE}
    lines = []
    for a in sorted(rom):
        lines.append(f'        {a} => x"{rom[a]:02X}"')
    body = ',\n'.join(lines + ['        others => x"00"'])
    return (
        'library ieee;\nuse ieee.std_logic_1164.all;\n\n'
        '-- Imagem inicial da ROM (GERADO por sw/tools/asm.py — não edite à mão).\n'
        f'package {name} is\n'
        f'    type rom_image_t is array (0 to {ROM_SIZE - 1}) of std_logic_vector(7 downto 0);\n'
        '    constant ROM_IMAGE : rom_image_t := (\n'
        f'{body}\n'
        '    );\n'
        f'end package {name};\n'
    )


def intel_hex(image):
    out = []
    addrs = sorted(image)
    i = 0
    while i < len(addrs):
        start = addrs[i]
        chunk = [image[start]]
        j = i + 1
        while j < len(addrs) and addrs[j] == addrs[j - 1] + 1 and len(chunk) < 16:
            chunk.append(image[addrs[j]])
            j += 1
        rec = [len(chunk), (start >> 8) & 0xFF, start & 0xFF, 0] + chunk
        rec.append((-sum(rec)) & 0xFF)
        out.append(':' + ''.join(f'{b:02X}' for b in rec))
        i = j
    out.append(':00000001FF')
    return '\n'.join(out) + '\n'


def listing_text(listing, symbols):
    lines = []
    for addr, bytes_, raw, kind in listing:
        if kind in ('equ', None) and not bytes_:
            lines.append(f'{"":22} {raw}')
            continue
        hexs = ' '.join(f'{b:02X}' for b in bytes_[:6]) + (' ..' if len(bytes_) > 6 else '')
        lines.append(f'{addr:04X}  {hexs:<19} {raw}')
    lines.append('')
    lines.append('Símbolos:')
    for k in sorted(symbols, key=lambda s: (symbols[s], s)):
        lines.append(f'  {k:<20} 0x{symbols[k]:04X}')
    return '\n'.join(lines) + '\n'


def main(argv=None):
    ap = argparse.ArgumentParser(description='Montador da CPU v2 do After Clock')
    ap.add_argument('fonte')
    ap.add_argument('--rom-pkg', help='gera o pacote VHDL da ROM (endereços 0x0000-0x0FFF)')
    ap.add_argument('--hex', help='gera Intel HEX com todos os endereços')
    ap.add_argument('--lst', help='gera a listagem')
    args = ap.parse_args(argv)
    try:
        with open(args.fonte, encoding='utf-8') as f:
            image, symbols, listing = assemble(f.read())
    except AsmError as e:
        print(f'{args.fonte}: {e}', file=sys.stderr)
        return 1
    rom_bytes = sum(1 for a in image if a < ROM_SIZE)
    other = len(image) - rom_bytes
    print(f'{len(image)} bytes montados ({rom_bytes} na ROM 0x0000-0x0FFF, {other} em outros endereços)')
    if args.rom_pkg:
        with open(args.rom_pkg, 'w', encoding='utf-8') as f:
            f.write(rom_package(image))
        print('ROM:', args.rom_pkg)
        if other:
            print(f'aviso: {other} bytes fora da ROM não foram gravados no pacote', file=sys.stderr)
    if args.hex:
        with open(args.hex, 'w', encoding='utf-8') as f:
            f.write(intel_hex(image))
    if args.lst:
        with open(args.lst, 'w', encoding='utf-8') as f:
            f.write(listing_text(listing, symbols))
    return 0


if __name__ == '__main__':
    sys.exit(main())
