#!/usr/bin/env python3
"""Completa o esquemático do painel After Clock a partir dos componentes que o aluno iniciou.

Preserva J1/J2 e substitui somente os dois circuitos LED manuais pelos 13 circuitos
com os rótulos e contatos do kit já conferidos no esquemático da placa.
"""
from pathlib import Path
import re
import uuid

HERE = Path(__file__).resolve().parent
SCH = HERE / 'after_clock_panel.kicad_sch'
BACKUP = SCH.with_suffix('.kicad_sch.before-auto.bak')


def block_at(text, start):
    depth = 0
    quoted = False
    escaped = False
    for i in range(start, len(text)):
        c = text[i]
        if quoted:
            if escaped:
                escaped = False
            elif c == '\\':
                escaped = True
            elif c == '"':
                quoted = False
            continue
        if c == '"':
            quoted = True
        elif c == '(':
            depth += 1
        elif c == ')':
            depth -= 1
            if depth == 0:
                return text[start:i + 1]
    raise ValueError('bloco S-expression sem fechamento')


def top_blocks(text):
    """Localiza blocos de instância do nível superior, não símbolos da biblioteca."""
    out = []
    for m in re.finditer(r'\n\t\((symbol|wire|label|junction|text|text_box|sheet_instances)\b', text):
        start = m.start() + 1
        out.append((start, block_at(text, start)))
    return out


def new_uuid():
    return str(uuid.uuid4())


def shift_coords(block, dx, dy):
    def repl(m):
        kind, sx, sy, tail = m.groups()
        x = float(sx) + dx
        y = float(sy) + dy
        def f(v):
            s = f'{v:.4f}'.rstrip('0').rstrip('.')
            return s if s else '0'
        return f'({kind} {f(x)} {f(y)}{tail})'
    return re.sub(r'\((at|xy) (-?\d+(?:\.\d+)?) (-?\d+(?:\.\d+)?)([^)]*)\)', repl, block)


def clone_symbol(template, dx, dy, reference):
    block = shift_coords(template, dx, dy)
    block = re.sub(r'\(uuid "[^"]+"\)', lambda _m: f'(uuid "{new_uuid()}")', block)
    block = re.sub(r'(\(property "Reference" ")[^"]+(")', rf'\g<1>{reference}\2', block, count=1)
    block = re.sub(r'(\(reference ")[^"]+(")', rf'\g<1>{reference}\2', block, count=1)
    # UUIDs of pins and the instance path are all regenerated; the project path is not.
    return block


def wire(x1, y1, x2, y2):
    return f'''\t(wire
\t\t(pts
\t\t\t(xy {x1:g} {y1:g}) (xy {x2:g} {y2:g})
\t\t)
\t\t(stroke
\t\t\t(width 0)
\t\t\t(type default)
\t\t)
\t\t(uuid "{new_uuid()}")
\t)'''


def label(name, x, y, angle=0):
    return f'''\t(label "{name}"
\t\t(at {x:g} {y:g} {angle})
\t\t(effects
\t\t\t(font
\t\t\t\t(size 1.27 1.27)
\t\t\t)
\t\t\t(justify left bottom)
\t\t)
\t\t(uuid "{new_uuid()}")
\t)'''


def j1_xy(pin):
    # J1 instance is at (31.75,57.15). The library's pin 1 is the top row.
    row = (pin - 1) // 2
    x = 26.67 if pin % 2 else 39.37
    y = 57.15 + 22.86 - row * 2.54
    return x, y


def j2_xy(pin):
    # J2 instance is at (54.61,59.69); 22 rows, pin 1 at local y=25.4.
    row = (pin - 1) // 2
    x = 49.53 if pin % 2 else 62.23
    y = 59.69 + 25.4 - row * 2.54
    return x, y


def main():
    text = SCH.read_text(encoding='utf-8')
    if not BACKUP.exists():
        BACKUP.write_text(text, encoding='utf-8')

    blocks = top_blocks(text)
    led = next(b for _, b in blocks if '\n\t\t(lib_id "Device:LED")' in b)
    resistor = next(b for _, b in blocks if '\n\t\t(lib_id "Device:R")' in b)
    gnd = next(b for _, b in blocks if '\n\t\t(lib_id "power:GND")' in b)

    remove = []
    for start, b in blocks:
        if (b.startswith('\t(symbol') and any(x in b for x in ('lib_id "Device:LED"', 'lib_id "Device:R"', 'lib_id "power:GND"'))):
            remove.append((start, start + len(b)))
        elif b.startswith('\t(wire') or b.startswith('\t(label "PANEL_'):
            # These are only the manually started LED circuits and their labels.
            remove.append((start, start + len(b)))
    for a, b in sorted(remove, reverse=True):
        text = text[:a] + text[b:]

    generated = []
    # Eight data LEDs in the first column and four FSM/HALT LEDs in the second.
    nets = [f'PANEL_D{i}' for i in range(7, -1, -1)]
    nets += ['PANEL_STATE3', 'PANEL_STATE2', 'PANEL_STATE1', 'PANEL_STATE0', 'PANEL_HALT']
    for index, net in enumerate(nets):
        col = 0 if index < 8 else 1
        row = index if index < 8 else index - 8
        dx = 0 if col == 0 else 50.8
        y = 34.29 + row * 15.24
        generated += [
            clone_symbol(resistor, dx, y - 34.29, f'R{index + 1}'),
            clone_symbol(led, dx, y - 34.29, f'D{index + 1}'),
            clone_symbol(gnd, dx, y - 34.29, f'#PWR{index + 1:02d}'),
            wire(93.98 + dx, y, 104.14 + dx, y),
            wire(111.76 + dx, y, 111.76 + dx, y + 2.54),
            label(net, 86.36 + dx, y, 90),
        ]

    # P1: data, FSM state and HALT. These are FPGA pin numbers translated to
    # the physical P1 contact numbers from the board schematic.
    p1 = {
        23: 'PANEL_D7', 24: 'PANEL_D6', 25: 'PANEL_D5', 26: 'PANEL_D4',
        27: 'PANEL_D3', 28: 'PANEL_D2', 29: 'PANEL_D1', 30: 'PANEL_D0',
        31: 'PANEL_STATE3', 32: 'PANEL_STATE2', 33: 'PANEL_STATE1',
        4: 'PANEL_HALT',
    }
    for pin, net in p1.items():
        x, y = j1_xy(pin)
        generated.append(label(net, x, y))

    # P2: state bit 0, run/step selector, external reset and step button.
    p2 = {7: 'PANEL_STATE0', 8: 'PANEL_RUN_SW', 9: 'PANEL_RESET_N', 10: 'PANEL_STEP_N'}
    for pin, net in p2.items():
        x, y = j2_xy(pin)
        generated.append(label(net, x, y))

    insert = text.find('\n\t(sheet_instances')
    if insert < 0:
        raise ValueError('sheet_instances não encontrado')
    text = text[:insert] + '\n' + '\n'.join(generated) + text[insert:]
    SCH.write_text(text, encoding='utf-8')
    print(f'gerados {len(nets)} LEDs, {len(nets)} resistores, {len(nets)} GNDs')
    print('rótulos P1:', ', '.join(f'{p}={n}' for p, n in p1.items()))
    print('rótulos P2:', ', '.join(f'{p}={n}' for p, n in p2.items()))


if __name__ == '__main__':
    main()
