#!/usr/bin/env python3
"""Gera o modelo visual (conceitual) da PCB de expansão do After Clock.

Uso:  gen_pcb_mockup.py [classico|nes|snes|megadrive|todos]     (padrão: todos)
Saída: hw/pcb/modelo-visual[-tema].svg, em milímetros.

NÃO é um layout de roteamento: posições, dimensões e o conector J1 são ilustrativos até o
pinout da placa ser conhecido. Os temas só mudam o que uma PCB real pode mudar: cor da máscara
de solda, cor da serigrafia, acabamento dos pads, contorno e componentes (cores de LEDs e botões).
O script mede os textos com a mesma fonte e recusa qualquer sobreposição entre elementos.
"""
import os, sys
from PIL import ImageFont

FONT_R = '/usr/share/fonts/liberation-sans-fonts/LiberationSans-Regular.ttf'
FONT_B = '/usr/share/fonts/liberation-sans-fonts/LiberationSans-Bold.ttf'
W, H = 140, 112

THEMES = {
    'classico': dict(nome='Clássico (máscara verde)', mask='#1f5f3a', edge='#0e3a22', silk='#f4f4f4', silk2='#cfe8d6',
                     pad='#c9a227', padedge='#7a6212', hole='#0b2415', res='#d9bf8f', body='#2b2b2b', cap='#cfd8dc',
                     box='#243b2e', title='AFTER CLOCK · PLACA DE EXPANSÃO', outline='round', deco='none'),
    'nes': dict(nome='Estilo NES (máscara branca, botões vermelhos)', mask='#e6e6e6', edge='#8d8d8d', silk='#161616', silk2='#4a4a4a',
                pad='#b9b9b9', padedge='#6f6f6f', hole='#ffffff', res='#d9bf8f', body='#303030', cap='#d32f2f',
                box='#d4d4d4', title='AFTER CLOCK · 8-BIT', outline='round', deco='stripes'),
    'snes': dict(nome='Estilo SNES (máscara roxa, serigrafia branca)', mask='#5a3d8f', edge='#2e1d52', silk='#f5f0ff', silk2='#d9ccf2',
                 pad='#c9a227', padedge='#7a6212', hole='#1a1030', res='#d9bf8f', body='#262626', cap='#b8a6e0',
                 box='#4a3279', title='AFTER CLOCK', outline='soft', deco='pills'),
    'megadrive': dict(nome='Estilo Mega Drive (máscara preta, pads dourados)', mask='#121212', edge='#000000', silk='#ececec', silk2='#bdbdbd',
                      pad='#e2b93b', padedge='#8a6d12', hole='#000000', res='#d9bf8f', body='#2a2a2a', cap='#37474f',
                      box='#1d1d1d', title='A F T E R   C L O C K', outline='chamfer', deco='rules'),
}
RED, GREEN, YEL = '#e53935', '#43a047', '#fdd835'


def build(tema):
    T = THEMES[tema]
    out, boxes = [], []
    f_r = ImageFont.truetype(FONT_R, 100)
    f_b = ImageFont.truetype(FONT_B, 100)

    def tw(t, size, bold=False):
        return (f_b if bold else f_r).getlength(t) * size / 100.0

    def esc(t):
        return t.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')

    def text(name, x, y, t, size=2.0, bold=False, anchor='middle', fill=None, check=True):
        fill = fill or T['silk']
        w = tw(t, size, bold)
        x0 = x - w / 2 if anchor == 'middle' else (x if anchor == 'start' else x - w)
        if check:
            boxes.append((name, x0, y - size * 0.85, x0 + w, y + size * 0.25))
        out.append(f'<text x="{x:.2f}" y="{y:.2f}" font-size="{size}" text-anchor="{anchor}" '
                   f'font-weight="{"700" if bold else "400"}" fill="{fill}">{esc(t)}</text>')

    def rect(name, x, y, w, h, fill, stroke='none', sw=0.3, rx=0.4, check=True):
        if check:
            boxes.append((name, x, y, x + w, y + h))
        out.append(f'<rect x="{x:.2f}" y="{y:.2f}" width="{w:.2f}" height="{h:.2f}" rx="{rx}" '
                   f'fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')

    def circle(name, cx, cy, r, fill, stroke='none', sw=0.3, check=True):
        if check:
            boxes.append((name, cx - r, cy - r, cx + r, cy + r))
        out.append(f'<circle cx="{cx:.2f}" cy="{cy:.2f}" r="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')

    def line(x0, y0, x1, y1, color=None, sw=0.35, dash=None):
        d = f' stroke-dasharray="{dash}"' if dash else ''
        out.append(f'<line x1="{x0:.2f}" y1="{y0:.2f}" x2="{x1:.2f}" y2="{y1:.2f}" stroke="{color or T["silk"]}" stroke-width="{sw}"{d}/>')

    # ---------------------------------------------------------------- contorno
    if T['outline'] == 'chamfer':
        c = 5
        out.append(f'<path d="M{c} 0 L{W - c} 0 L{W} {c} L{W} {H - c} L{W - c} {H} L{c} {H} L0 {H - c} L0 {c} Z" '
                   f'fill="{T["mask"]}" stroke="{T["edge"]}" stroke-width="0.6"/>')
        out.append(f'<path d="M{c + 1.2} 1.2 L{W - c - 1.2} 1.2 L{W - 1.2} {c + 1.2} L{W - 1.2} {H - c - 1.2} L{W - c - 1.2} {H - 1.2} '
                   f'L{c + 1.2} {H - 1.2} L1.2 {H - c - 1.2} L1.2 {c + 1.2} Z" fill="none" stroke="{T["pad"]}" stroke-width="0.35"/>')
    else:
        rx = 8 if T['outline'] == 'soft' else 3
        out.append(f'<rect x="0" y="0" width="{W}" height="{H}" rx="{rx}" fill="{T["mask"]}" stroke="{T["edge"]}" stroke-width="0.6"/>')
    for (hx, hy) in ((5, 5), (W - 5, 5), (5, H - 5), (W - 5, H - 5)):
        circle(f'furo{hx}{hy}', hx, hy, 2.8, T['pad'], T['padedge'])
        out.append(f'<circle cx="{hx}" cy="{hy}" r="1.6" fill="{T["hole"]}"/>')
    text('titulo', W / 2, 6.3, T['title'], 3.0, True)
    AUTOR = 'Matheus Phelipe Alves Pinto'
    text('autor', W / 2, 9.5, AUTOR, 1.8, False)
    wn = tw(AUTOR, 1.8)
    xl, xr = W / 2 - wn / 2 - 3, W / 2 + wn / 2 + 3   # decoração nos dois lados do nome
    if T['deco'] == 'stripes':
        for k, (yy, hh) in enumerate(((8.4, 0.9), (9.55, 0.45))):
            rect(f'faixaE{k}', 14, yy, xl - 14, hh, T['silk'], 'none', 0, 0.1)
            rect(f'faixaD{k}', xr, yy, 126 - xr, hh, T['silk'], 'none', 0, 0.1)
    elif T['deco'] == 'rules':
        rect('regraE', 14, 9.2, xl - 14, 0.35, T['pad'], 'none', 0, 0.1)
        rect('regraD', xr, 9.2, 126 - xr, 0.35, T['pad'], 'none', 0, 0.1)

    # ---------------------------------------------------------------- LEDs
    def led_group(prefix, labels, xs, y, color, ry):
        for lab, x in zip(labels, xs):
            circle(f'led_{prefix}{lab}', x, y, 2.5, color, '#222', 0.3)
            out.append(f'<circle cx="{x:.2f}" cy="{y}" r="1.2" fill="#ffffff" fill-opacity="0.35"/>')
            line(x, y + 2.5, x, ry, T['silk2'], 0.3)
            rect(f'res_{prefix}{lab}', x - 1.2, ry, 2.4, 6.3, T['res'], '#7a5c1e', 0.25)
            text(f'lab_{prefix}{lab}', x, ry + 6.3 + 3.2, lab, 1.8)

    ax = [17 + i * 6 + (i // 4) * 3 for i in range(16)]
    text('g_end', 14, 13, 'ENDEREÇO (MAR)  A15 … A0', 2.2, True, 'start')
    led_group('A', [f'A{15 - i}' for i in range(16)], ax, 22, RED, 27)
    dx = [17 + i * 6 + (i // 4) * 3 for i in range(8)]
    text('g_dad', 14, 45, 'DADOS (DBUS)  D7 … D0', 2.2, True, 'start')
    led_group('D', [f'D{7 - i}' for i in range(8)], dx, 54, GREEN, 59)
    sx = [83 + i * 6 for i in range(4)]
    text('g_est', 80, 45, 'ESTADO (FSM)', 2.2, True, 'start')
    led_group('S', [f'S{3 - i}' for i in range(4)], sx, 54, YEL, 59)
    text('g_halt', 116, 45, 'HALT', 2.2, True)
    led_group('H', ['HLT'], [116], 54, RED, 59)

    line(10, 74, 130, 74, T['silk2'], 0.3, '1.2 0.8')

    # ---------------------------------------------------------------- controles
    text('g_ctl', 14, 79.3, 'CONTROLES', 2.2, True, 'start')
    for name, x, lab in (('sw_run', 14, 'RUN'), ('sw_ins', 32, 'INSTR')):
        if T['deco'] == 'pills':   # contorno em pílula na serigrafia, como os botões Start/Select
            out.append(f'<rect x="{x - 1.5}" y="80.9" width="15" height="7.2" rx="3.6" fill="none" stroke="{T["silk"]}" stroke-width="0.35"/>')
            boxes.append((name + '_pill', x - 1.5, 80.9, x + 13.5, 88.1))
        rect(name, x, 82, 12, 5, T['body'], '#bdbdbd', 0.3, 0.8, check=(T['deco'] != 'pills'))
        rect(name + '_knob', x + 1.2, 82.9, 4.5, 3.2, '#e0e0e0', '#9e9e9e', 0.2, 0.5, check=False)
        text('l_' + name, x + 6, 91.2, lab, 2.0)
    for name, x, lab in (('btn_step', 51, 'STEP'), ('btn_rst', 63, 'RESET')):
        rect(name, x, 81.5, 7, 7, T['body'], '#bdbdbd', 0.3, 0.8)
        circle(name + '_cap', x + 3.5, 85, 2.1, T['cap'], '#78909c', 0.3, check=False)
        text('l_' + name, x + 3.5, 91.2, lab, 2.0)
    text('n_pull', 14, 96, 'pull-ups de 10 kΩ nas entradas', 1.7, False, 'start', T['silk2'])

    # ---------------------------------------------------------------- áudio
    text('g_aud', 78, 79.3, 'ÁUDIO', 2.2, True, 'start')
    rect('dac', 78, 82, 18, 10, T['box'], T['silk2'], 0.3, 0.8)
    text('t_dac1', 87, 86.2, 'DAC R-2R', 2.0, True)
    text('t_dac2', 87, 89.6, '8 bits', 1.8)
    rect('amp', 102, 82, 16, 10, T['box'], T['silk2'], 0.3, 0.8)
    text('t_amp1', 110, 86.2, 'PAM8403', 2.0, True)
    text('t_amp2', 110, 89.6, 'c/ volume', 1.8)
    circle('spk', 127, 87, 4.5, T['body'], T['silk2'], 0.4)
    circle('spk_in', 127, 87, 1.6, '#666', check=False)
    text('t_spk', 127, 95, 'Alto-falante', 1.8)
    for (x0, x1) in ((96, 102), (118, 122.5)):
        line(x0, 87, x1, 87, T['silk'], 0.4)
        out.append(f'<path d="M{x1 - 1.1:.2f} 86 L{x1:.2f} 87 L{x1 - 1.1:.2f} 88 Z" fill="{T["silk"]}"/>')

    # ---------------------------------------------------------------- decoração SNES: losango de 4 círculos (só serigrafia)
    if T['deco'] == 'pills':
        for (cx, cy) in ((128, 20.5), (128, 31.5), (122.5, 26), (133.5, 26)):
            circle(f'rosa{cx}{cy}', cx, cy, 2.2, 'none', T['silk'], 0.35)
    # ---------------------------------------------------------------- J1
    jx, jy = 38.25, 100.0
    rect('j1', jx, jy, 63.5, 5.08, '#151515', '#bdbdbd', 0.3, 0.3)
    for i in range(25):
        for r in range(2):
            cx, cy = jx + 1.27 + i * 2.54, jy + 1.27 + r * 2.54
            if i == 0 and r == 0:
                out.append(f'<rect x="{cx - 0.8:.2f}" y="{cy - 0.8:.2f}" width="1.6" height="1.6" fill="{T["pad"]}"/>')
            else:
                out.append(f'<circle cx="{cx:.2f}" cy="{cy:.2f}" r="0.8" fill="{T["pad"]}"/>')
    text('t_j1', 70, 98.2, 'J1 · ligação ao kit (2×25)', 1.9, True)
    text('t_j1b', 70, 109.0, '41 sinais + GND ×4 + 3V3 + 5V', 1.8, False, 'middle', T['silk2'])

    # ---------------------------------------------------------------- validações
    errs = []
    for i, a in enumerate(boxes):
        for b in boxes[i + 1:]:
            if not (a[3] <= b[1] or b[3] <= a[1] or a[4] <= b[2] or b[4] <= a[2]):
                def inside(i_, o):
                    return o[1] + 0.8 <= i_[1] and i_[3] <= o[3] - 0.8 and o[2] + 0.5 <= i_[2] and i_[4] <= o[4] - 0.5
                if a[0] in ('dac', 'amp') and b[0].startswith('t_') and inside(b, a):
                    continue
                if b[0] in ('dac', 'amp') and a[0].startswith('t_') and inside(a, b):
                    continue
                errs.append((a[0], b[0]))
        if (a[1] < 0.8 or a[3] > W - 0.8 or a[2] < 0.8 or a[4] > H - 0.8) and not a[0].startswith('furo'):
            errs.append(('fora da placa', a[0]))
    if errs:
        print(f'[{tema}] ERROS de geometria:', errs)
        sys.exit(1)

    # ---------------------------------------------------------------- legenda
    leg = [
        (f'Modelo conceitual da PCB, tema: {T["nome"]}. Não é o layout final.', True),
        ('Dimensões (140 × 112 mm), posições e o conector J1 são ilustrativos;', False),
        ('o layout real será feito no KiCad depois do pinout do kit.', False),
        ('Cada LED: pino da FPGA → resistor de 330 Ω → LED → GND (acende em nível 1).', False),
        ('29 LEDs = 16 endereço + 8 dados + 4 estado + 1 HALT.', False),
        ('J1: 29 LEDs + 8 de áudio + 3 do painel (run_sw, instr_sw, step_btn_n) + 1 reset_n = 41 sinais.', False),
        ('Numa PCB real só existem a cor da máscara, a serigrafia (uma cor) e o acabamento dos pads;', False),
        ('as demais cores vêm dos componentes (LEDs, tampas dos botões). O 5 V do amplificador é a confirmar.', False),
    ]
    ls, y = [], H + 7
    for t, b in leg:
        if tw(t, 2.5, b) > W:
            print(f'[{tema}] legenda larga demais:', t, tw(t, 2.5, b))
            sys.exit(1)
        ls.append(f'<text x="0" y="{y:.2f}" font-size="2.5" font-weight="{"700" if b else "400"}" fill="#222">{esc(t)}</text>')
        y += 4.4
    th = y - 1
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-4 -4 {W + 8} {th + 8:.1f}" width="1120" '
           f'height="{(th + 8) * 1120 / (W + 8):.0f}" font-family="Liberation Sans, Arial, sans-serif" role="img" '
           f'aria-label="Modelo visual da PCB de expansão do After Clock ({T["nome"]})">\n'
           f'<rect x="-4" y="-4" width="{W + 8}" height="{th + 8:.1f}" fill="#ffffff"/>\n' + '\n'.join(out) + '\n' + '\n'.join(ls) + '\n</svg>\n')
    base = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'hw', 'pcb'))
    os.makedirs(base, exist_ok=True)
    dest = os.path.join(base, 'modelo-visual.svg' if tema == 'classico' else f'modelo-visual-{tema}.svg')
    open(dest, 'w', encoding='utf-8').write(svg)
    print(f'OK [{tema}] {dest} ({len(boxes)} elementos verificados, sem sobreposição)')


if __name__ == '__main__':
    arg = sys.argv[1] if len(sys.argv) > 1 else 'todos'
    for t in (THEMES if arg == 'todos' else [arg]):
        build(t)
