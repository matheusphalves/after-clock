#!/usr/bin/env python3
"""Gera a página "Arquitetura v2" do diagrama draw.io e a insere em
notes/C1AOP - Desenho arquitetural - revisado.drawio (como primeira página).

Valida a geometria antes de gravar: nenhuma conexão pode passar sobre blocos, painéis ou
títulos, nem cruzar outra conexão de rede diferente. Uso:  python3 sw/tools/gen_drawio_v2.py
"""
import os
import re
import sys
from xml.sax.saxutils import escape

from PIL import ImageFont

FD = '/usr/share/fonts/liberation-sans-fonts/LiberationSans-'
_fc = {}


def font(style, size):
    if (style, size) not in _fc:
        _fc[(style, size)] = ImageFont.truetype(FD + style + '.ttf', size)
    return _fc[(style, size)]


def tw(text, size=12, style='Regular'):
    return font(style, size).getlength(text)


LD = lambda a, b: f'light-dark({a},{b})'
FG, STROKE, FILL = LD('#1f2328', '#F0F3F6'), LD('#24292f', '#E6EDF3'), LD('#ffffff', '#111315')
PANEL_FILL, PANEL_STROKE = LD('#eef4fb', '#202832'), LD('#1f6feb', '#70B7FF')
BLUE, GREEN, PURPLE = LD('#1f6feb', '#70B7FF'), LD('#1a7f37', '#56D364'), LD('#8250df', '#D2A8FF')
YELLOW, ORANGE, NEUTRAL = LD('#9a6700', '#FFD166'), LD('#bc4c00', '#FFA657'), LD('#24292f', '#E6EDF3')
GROUP_STROKE, BG, BUS_FILL = LD('#57606a', '#8B949E'), LD('#ffffff', '#101214'), LD('#dbeafe', '#16324f')
NET = {'src': BLUE, 'dst': GREEN, 'addr': PURPLE, 'ctl': YELLOW, 'loc': NEUTRAL}
LINE_H, PAD = 15.6, 10

blocks, groups, edges = {}, {}, []


def lines_html(lines):
    out = []
    for kind, t in lines:
        t = escape(t)
        if kind in ('title', 'h'):
            out.append(f'<b>{t}</b>')
        elif kind in ('file', 'note'):
            out.append(f'<i>{t}</i>')
        elif kind == 'ctl':
            out.append(f'<span style="color:{YELLOW}">{t}</span>')
        else:
            out.append(t)
    return '<br>'.join(out)


def wrap_count(text, width, size, style):
    n, cur = 1, ''
    for w in text.split(' '):
        trial = (cur + ' ' + w).strip()
        if tw(trial, size, style) <= width or not cur:
            cur = trial
        else:
            n, cur = n + 1, w
    return n


def min_height(lines, w, pad, size):
    n = 0
    for kind, t in lines:
        st = 'Bold' if kind in ('title', 'h') else ('Italic' if kind in ('file', 'note') else 'Regular')
        n += wrap_count(t, w - 2 * pad - 4, size, st)
    return n * LINE_H + 2 * pad


def add(bid, x, y, w, h, lines, kind='block', size=12):
    pad = 9 if kind in ('panel', 'header') else (2 if kind == 'tag' else PAD)
    need = min_height(lines, w, pad, size) if lines else 0
    assert h >= need, f'{bid}: altura {h} < mínima {need:.0f}'
    blocks[bid] = dict(x=x, y=y, w=w, h=h, lines=lines, kind=kind, size=size)


def pt(bid, side, f=0.5):
    b = blocks[bid]
    return {'top': (b['x'] + f * b['w'], b['y']), 'bottom': (b['x'] + f * b['w'], b['y'] + b['h']),
            'left': (b['x'], b['y'] + f * b['h']), 'right': (b['x'] + b['w'], b['y'] + f * b['h'])}[side]


def edge(eid, src, dst, p0, p1, via=(), net='loc', label=None, side=None, off=(0, 0), net_id=None):
    edges.append(dict(id=eid, src=src, dst=dst, pts=[p0, *via, p1], net=net, label=label, side=side,
                      off=off, net_id=net_id or eid))


# ============================================================================ layout
X0, XR, W_PAGE = 60, 1850, 1900
add('hdr', X0, 20, XR - X0, 60, [
    ('title', 'AFTER CLOCK — ARQUITETURA v2 (dados de 8 bits, endereços de 16 bits)'),
    ('p', 'Barramento de dados único (BUS_MUX → DBUS) e caminho de endereços de 16 bits (ADDR_MUX → MAR). '
          'Ligações secundárias e sinais de controle são feitos por nome (etiquetas). Arquivos em hw/v2/.')], 'header', 13)
add('legend', X0, 92, XR - X0, 54, [
    ('p', 'Legenda:  azul = fonte → BUS_MUX  ·  verde = DBUS → destino  ·  roxo = endereço  ·  amarelo = controle/seleção (etiquetas com o mesmo nome estão ligadas)  ·  '
          'cinza = valores locais.  Todos os blocos já existem em VHDL e têm testbench (CPU v1 de 8 bits permanece como plano B).')], 'panel')

Y_TOP = 170
Y_RAIL = 225
ROW1_BOT = 580
BUS_Y, BUS_H = 670, 60
BUS_BOT = BUS_Y + BUS_H
ROW2_Y, H2 = BUS_BOT + 90, 170
ROW2_BOT = ROW2_Y + H2

# ---- ENDEREÇAMENTO
add('immtag', 40, 200, 200, 36, [('ctl', 'IMM16[15:0]  ← vem do IR')], 'tag')
add('sp', 40, 260, 200, 92, [
    ('title', 'SP — 16 BITS'), ('file', 'stack_pointer.vhd'), ('p', 'load16 ← IMM16 · inc · dec'), ('note', 'reset = 0x6000 (topo da RAM)')])
add('hl', 40, 370, 200, 92, [
    ('title', 'HL — 16 BITS'), ('file', 'register_hl.vhd'), ('p', 'load16 ← IMM16 · inc · dec'), ('note', 'ponteiro: LDA/STA (HL)')])
add('pc', 40, 480, 200, 100, [
    ('title', 'PC — 16 BITS'), ('file', 'program_counter16.vhd'), ('p', 'inc · load16 ← IMM16'), ('p', 'load_lo/hi ← DBUS (RET)')])
add('amux', 290, 200, 100, 380, [
    ('title', 'ADDR_MUX'), ('file', 'addr_mux.vhd'), ('ctl', 'ADDR_SEL'), ('p', 'PC · HL · SP · IMM16')])
add('mar', 460, 330, 210, 100, [
    ('title', 'MAR — 16 BITS'), ('file', 'memory_address_register16.vhd')])
# ---- MEMÓRIA E E/S
MEM_Y, MEM_H = 430, 150
add('rom', 720, MEM_Y, 190, MEM_H, [
    ('title', 'ROM 4 KB'), ('file', 'rom_4kx8.vhd'), ('p', '0x0000–0x0FFF'), ('p', 'bootloader e monitor'), ('note', 'leitura síncrona')])
add('ram', 940, MEM_Y, 190, MEM_H, [
    ('title', 'RAM 8 KB'), ('file', 'ram_8kx8.vhd'), ('p', '0x4000–0x5FFF'), ('p', 'programas, dados e pilha'), ('note', 'sem reset')])
add('vram', 1160, MEM_Y, 190, MEM_H, [
    ('title', 'VRAM 2 KB'), ('file', 'vram_2kx8.vhd'), ('p', '0x8000–0x87FF'), ('p', 'texto 40×30'), ('note', 'porta B → vídeo (VRAM_B_*)')])
add('io', 1380, MEM_Y, 230, MEM_H, [
    ('title', 'E/S — 0xF000–0xF007'), ('file', 'io_peripherals_v2.vhd (+ uart_tx/rx, ps2_rx)'),
    ('p', 'UART · GPIO · PS/2'), ('p', 'ÁUDIO (DAC 8 bits) · VIDEO_CTRL')])
add('dec', 1640, MEM_Y, 190, MEM_H, [
    ('title', 'DECODIFICADOR'), ('file', 'address_decoder_v2.vhd'), ('p', 'olha o MAR[15:0] e escolhe'), ('ctl', 'ROM_CE · RAM_CE'), ('ctl', 'VRAM_CE · IO_SEL')])
for k, (bid, name) in enumerate((('rom', 'ROM_CE'), ('ram', 'RAM_CE'), ('vram', 'VRAM_CE'), ('io', 'IO_SEL'))):
    b = blocks[bid]
    add('tag_' + bid, b['x'] + b['w'] / 2 + 10, MEM_Y - 36, 78, 26, [('ctl', name)], 'tag', 11)

# ---- barramento
blocks['bus'] = dict(x=40, y=BUS_Y, w=XR - 40, h=BUS_H, kind='bus', size=12, lines=[
    ('title', 'BUS_MUX → DBUS[7:0]  (bus_mux_v2.vhd)'),
    ('p', 'BUS_SEL[3:0] escolhe uma fonte por vez; sem tri-state interno')])

# ---- linha 2
add('ir', 60, ROW2_Y, 270, H2, [
    ('title', 'IR — INSTRUÇÃO DE 1 A 3 BYTES'), ('file', 'instruction_register3.vhd'),
    ('h', 'Entradas'), ('p', 'instruction_data ← DBUS'), ('ctl', 'IR_CTRL: opcode · imm_lo · imm_hi'),
    ('h', 'Saídas'), ('p', 'IR_OPCODE → CU · IMM_LO → BUS_MUX'), ('p', 'IMM16 → PC, HL, SP, ADDR_MUX')])
add('rega', 400, ROW2_Y, 200, H2, [
    ('title', 'REGISTRADOR A'), ('file', 'register_a.vhd (da v1)'), ('h', 'Entradas'), ('p', 'a_in ← DBUS'), ('ctl', 'REG_CTRL'),
    ('h', 'Saídas'), ('p', 'A_VALUE → ULA e BUS_MUX')])
add('alu', 670, ROW2_Y, 230, H2, [
    ('title', 'ULA — 8 BITS'), ('file', 'alu_v2.vhd'), ('h', 'Entradas'), ('p', 'A_VALUE · B_VALUE'), ('ctl', 'ALU_CTRL (8 operações)'),
    ('h', 'Saídas'), ('p', 'ALU_RES → BUS_MUX'), ('p', 'ALU_FLAGS = {Z,C,N,V} → CU'), ('note', 'novas: SHL e SHR')])
add('regb', 970, ROW2_Y, 200, H2, [
    ('title', 'REGISTRADOR B'), ('file', 'register_b.vhd (da v1)'), ('h', 'Entradas'), ('p', 'b_in ← DBUS'), ('ctl', 'REG_CTRL'),
    ('h', 'Saída'), ('p', 'B_VALUE → ULA')])
add('video', 1260, ROW2_Y, 300, H2, [
    ('title', 'VÍDEO VGA DE TEXTO'), ('file', 'video_text.vhd · font_rom_8x8.vhd'),
    ('p', 'lê a porta B da VRAM (VRAM_B_ADDR, VRAM_B_DATA)'), ('p', '640×480 a 60 Hz · 40×30 caracteres'),
    ('p', 'saídas: vga_hsync · vga_vsync · vga_rgb[2:0]'), ('note', 'vblank → VIDEO_CTRL (bit 7)')])
add('panel', 1620, ROW2_Y, 230, H2, [
    ('title', 'PAINEL FRONTAL'), ('file', 'step_control.vhd'),
    ('p', 'run_sw · instr_sw · step_btn → CE para a CU (passo a passo)'),
    ('p', 'LEDs: MAR[15:0] · DBUS · estado · HALT')])

# ---- CU e painéis
CU_Y, CU_H = ROW2_BOT + 80, 210
add('cu', 60, CU_Y, 500, CU_H, [
    ('title', 'UNIDADE DE CONTROLE (FSM)'), ('file', 'control_unit_v2.vhd'),
    ('h', 'Entradas'), ('p', 'IR_OPCODE[7:0] · ALU_FLAGS[3:0] · CLK · RESET'), ('ctl', 'ROM_CE · RAM_CE · VRAM_CE · IO_SEL · CE'),
    ('h', 'Saídas (grupos de controle)'), ('ctl', 'PC_CTRL · MAR_CTRL · IR_CTRL · REG_CTRL · ALU_CTRL'),
    ('ctl', 'HL_CTRL · SP_CTRL · MEM_CTRL · BUS_SEL[3:0]'),
    ('note', 'busca de 1 a 3 bytes: S_MAR → S_RD → S_LD → S_DEC; depois S_EXEC e S_X1..S_X6; S_HALT')])
CU_BOT = CU_Y + CU_H
add('pins', 860, CU_Y, XR - 860, CU_H, [
    ('title', 'PINOS EXTERNOS (por nome, em after_clock_hw_top.vhd)'),
    ('p', 'clk (50 MHz) · reset_n · uart_rx / uart_tx (RS232 via SP3232) · key_n[3:0] + dip[3:0] → GPIO_IN'),
    ('p', 'led[3:0] + gpio_hi[3:0] ← GPIO_OUT · ps2_clk / ps2_data · audio[7:0] (DAC R-2R na placa de expansão)'),
    ('p', 'vga_hs · vga_vs · vga_r · vga_g · vga_b · run_sw · instr_sw · step_btn_n'),
    ('p', 'led_addr[15:0] · led_data[7:0] · led_state[3:0] · led_halt (painel frontal)'),
    ('note', 'A atribuição física de pinos (.qsf) ainda depende do pinout da placa.')], 'panel')
CP_Y = CU_BOT + 80
add('ctrlp', 60, CP_Y, 1000, 158, [
    ('title', 'GRUPOS DE CONTROLE (saídas da CU; mesmo nome na entrada de cada módulo)'),
    ('p', 'PC_CTRL = {pc_inc, pc_load16, pc_load_lo, pc_load_hi} · MAR_CTRL = {mar_load, addr_sel[1:0]} · IR_CTRL = {load_opcode, load_imm_lo, load_imm_hi}'),
    ('p', 'REG_CTRL = {load_a, load_b} · ALU_CTRL = {alu_op[2:0], flags_write} · HL_CTRL = {hl_load16, hl_inc, hl_dec} · SP_CTRL = {sp_load16, sp_inc, sp_dec}'),
    ('p', 'MEM_CTRL = {mem_read, mem_write} · ADDR_SEL = 0 PC · 1 HL · 2 SP · 3 IMM16'),
    ('p', 'BUS_SEL[3:0] = 0 nenhuma · 1 PC_LO · 2 PC_HI · 3 A · 4 ULA · 5 ROM · 6 RAM · 7 VRAM · 8 E/S · 9 IMM_LO')], 'panel')
add('status', 1100, CP_Y, XR - 1100, 158, [
    ('title', 'ESTADO (simulação e síntese)'),
    ('p', '16 testbenches VHDL (v1 + v2) passam; autoteste de 415 bytes roda no computador completo; '
          '15 mutações da CU detectadas; montador em Python (sw/tools/asm.py).'),
    ('p', 'Síntese EP4CE6E22C8: 868 LEs (14%), 394 registradores, 147 Kbit de memória (53%), Fmax ≈ 65 MHz.')], 'panel')

# ---- molduras
groups['g_addr'] = dict(x=20, y=Y_TOP, w=660, h=ROW1_BOT + 30 - Y_TOP, title='ENDEREÇAMENTO (16 BITS)', pos='top')
groups['g_mem'] = dict(x=690, y=Y_TOP, w=XR - 690 + 20, h=ROW1_BOT + 30 - Y_TOP, title='MEMÓRIA E E/S', pos='top')

# ============================================================================ conexões
# endereçamento
edge('e_imm', 'immtag', 'amux', pt('immtag', 'right'), (290, 218), net='ctl')
edge('e_sp', 'sp', 'amux', pt('sp', 'right'), (290, 306), net='addr')
edge('e_hl', 'hl', 'amux', pt('hl', 'right'), (290, 416), net='addr')
edge('e_pc', 'pc', 'amux', pt('pc', 'right'), (290, 530), net='addr')
edge('e_amar', 'amux', 'mar', (390, 380), pt('mar', 'left'), net='addr', label='MAR_IN', off=(0, -12))
mar_t = pt('mar', 'top')
for eid, tgt, lab in (('e_ad_rom', 'rom', 'MAR_ADDR[15:0]'), ('e_ad_ram', 'ram', None), ('e_ad_vram', 'vram', None),
                      ('e_ad_io', 'io', None), ('e_ad_dec', 'dec', None)):
    tp = pt(tgt, 'top')
    edge(eid, 'mar', tgt, mar_t, tp, via=[(mar_t[0], Y_RAIL), (tp[0], Y_RAIL)], net='addr', label=lab,
         net_id='addr', off=(40, 0) if lab else (0, 0))

# DBUS: fontes e destinos
def bus_top(x): return (x, BUS_Y)
def bus_bot(x): return (x, BUS_BOT)

def up_src(bid, f, label, eid):
    p = pt(bid, 'bottom', f); edge(eid, bid, 'bus', p, bus_top(p[0]), net='src', label=label)
def up_dst(bid, f, label, eid):
    p = pt(bid, 'bottom', f); edge(eid, 'bus', bid, bus_top(p[0]), p, net='dst', label=label)
def dn_src(bid, f, label, eid):
    p = pt(bid, 'top', f); edge(eid, bid, 'bus', p, bus_bot(p[0]), net='src', label=label)
def dn_dst(bid, f, label, eid):
    p = pt(bid, 'top', f); edge(eid, 'bus', bid, bus_bot(p[0]), p, net='dst', label=label)

up_src('pc', .25, 'PC_LO / PC_HI', 'b_pc_s'); up_dst('pc', .75, 'DBUS → load_byte', 'b_pc_d')
up_src('rom', .25, 'ROM_DATA', 'b_rom_s')
up_src('ram', .25, 'RAM_DATA', 'b_ram_s'); up_dst('ram', .75, 'DBUS → data_in', 'b_ram_d')
up_src('vram', .25, 'VRAM_DATA', 'b_vram_s'); up_dst('vram', .75, 'DBUS → data_in', 'b_vram_d')
up_src('io', .25, 'IO_RDATA', 'b_io_s'); up_dst('io', .75, 'DBUS → io_wdata', 'b_io_d')
dn_src('ir', .25, 'IMM_LO', 'b_ir_s'); dn_dst('ir', .75, 'DBUS → instruction_data', 'b_ir_d')
dn_src('rega', .25, 'A_VALUE', 'b_a_s'); dn_dst('rega', .75, 'DBUS → a_in', 'b_a_d')
dn_src('alu', .5, 'ALU_RES', 'b_alu_s'); dn_dst('regb', .5, 'DBUS → b_in', 'b_b_d')

edge('e_a_alu', 'rega', 'alu', pt('rega', 'right'), pt('alu', 'left'), net='loc', label='A_VALUE', off=(0, -12))
edge('e_b_alu', 'regb', 'alu', pt('regb', 'left'), pt('alu', 'right'), net='loc', label='B_VALUE', off=(0, -12))
edge('e_ir_cu', 'ir', 'cu', pt('ir', 'bottom'), (pt('ir', 'bottom')[0], CU_Y), net='loc', label='IR_OPCODE', side='right')
alu_b = pt('alu', 'bottom')
y_flag = CU_Y + 100
edge('e_flags', 'alu', 'cu', alu_b, (560, y_flag), via=[(alu_b[0], y_flag)], net='loc', label='ALU_FLAGS[3:0]', off=(0, -12))
cu_b = pt('cu', 'bottom')
edge('e_cu_ctrl', 'cu', 'ctrlp', cu_b, (cu_b[0], CP_Y), net='ctl', label='grupos de controle (por nome)', side='right')


# ============================================================================ validação
def label_rect(e):
    if not e['label']:
        return None
    pts = e['pts']
    segs = list(zip(pts, pts[1:]))
    lens = [abs(b[0] - a[0]) + abs(b[1] - a[1]) for a, b in segs]
    half, acc = sum(lens) / 2, 0
    cx, cy = pts[0]
    for (a, b), L in zip(segs, lens):
        if acc + L >= half:
            t = (half - acc) / L if L else 0
            cx, cy = a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])
            break
        acc += L
    w, h = tw(e['label'], 11, 'Regular') + 8, 17
    ox, oy = e['off']
    if e['side'] == 'right':
        ox = w / 2 + 8
    return (cx + ox - w / 2, cy + oy - h / 2, w, h), (ox, oy)


def hits(p, q, r, shrink=1.0):
    rx, ry, rw, rh = r[0] + shrink, r[1] + shrink, r[2] - 2 * shrink, r[3] - 2 * shrink
    minx, maxx = sorted((p[0], q[0])); miny, maxy = sorted((p[1], q[1]))
    return not (maxx <= rx or minx >= rx + rw or maxy <= ry or miny >= ry + rh)


def overlap(a, b, s=0):
    return not (a[0] + a[2] <= b[0] + s or b[0] + b[2] <= a[0] + s or a[1] + a[3] <= b[1] + s or b[1] + b[3] <= a[1] + s)


def seg_seg(a, b):
    (ax1, ay1), (ax2, ay2) = a; (bx1, by1), (bx2, by2) = b
    return not (max(ax1, ax2) < min(bx1, bx2) or max(bx1, bx2) < min(ax1, ax2) or
                max(ay1, ay2) < min(by1, by2) or max(by1, by2) < min(ay1, ay2))


def title_rect(g):
    w = tw(g['title'], 13, 'Bold') + 6
    return (g['x'] + 12, g['y'] + 6, w, 18)


def validate():
    errs = []
    obs = {k: (b['x'], b['y'], b['w'], b['h']) for k, b in blocks.items()}
    ks = list(obs)
    for i, a in enumerate(ks):
        for b in ks[i + 1:]:
            if overlap(obs[a], obs[b]):
                errs.append(f'sobreposição: {a} x {b}')
    for k, r in obs.items():
        if r[0] < 0 or r[0] + r[2] > W_PAGE:
            errs.append(f'{k} fora da página')
    for e in edges:
        for a, b in zip(e['pts'], e['pts'][1:]):
            if a[0] != b[0] and a[1] != b[1]:
                errs.append(f'{e["id"]}: diagonal {a}->{b}')
            for k, r in obs.items():
                if k in (e['src'], e['dst']):
                    # só pode tocar o próprio terminal na borda; segmentos não podem entrar no interior
                    if hits(a, b, r, shrink=1.0):
                        errs.append(f'{e["id"]}: segmento {a}->{b} entra no interior de {k}')
                elif hits(a, b, r):
                    errs.append(f'{e["id"]}: segmento {a}->{b} passa sobre {k}')
        for key, p in (('src', e['pts'][0]), ('dst', e['pts'][-1])):
            r = obs[e[key]]
            on = (abs(p[0] - r[0]) < .01 or abs(p[0] - r[0] - r[2]) < .01 or abs(p[1] - r[1]) < .01 or abs(p[1] - r[1] - r[3]) < .01)
            inside = r[0] - .01 <= p[0] <= r[0] + r[2] + .01 and r[1] - .01 <= p[1] <= r[1] + r[3] + .01
            if not (on and inside):
                errs.append(f'{e["id"]}: terminal {key} fora da borda de {e[key]}: {p}')
    for i, e1 in enumerate(edges):
        for e2 in edges[i + 1:]:
            if e1['net_id'] == e2['net_id']:
                continue
            for a in zip(e1['pts'], e1['pts'][1:]):
                for b in zip(e2['pts'], e2['pts'][1:]):
                    if seg_seg(a, b):
                        errs.append(f'cruzamento: {e1["id"]} x {e2["id"]} em {a} / {b}')
    lrs = [(e['id'], e['net_id'], label_rect(e)[0]) for e in edges if e['label']]
    for eid, nid, r in lrs:
        for k, o in obs.items():
            if overlap(r, o, 1):
                errs.append(f'rótulo de {eid} sobre {k}')
        for e in edges:
            if e['id'] == eid or e['net_id'] == nid:
                continue
            for a in zip(e['pts'], e['pts'][1:]):
                if hits(a[0], a[1], r, shrink=0):
                    errs.append(f'rótulo de {eid} sobre linha de {e["id"]}')
        for g in groups.values():
            if overlap(r, title_rect(g)):
                errs.append(f'rótulo de {eid} sobre título de grupo')
    for i, (a, _, ra) in enumerate(lrs):
        for b, _, rb in lrs[i + 1:]:
            if overlap(ra, rb):
                errs.append(f'rótulos sobrepostos: {a} x {b}')
    for g in groups.values():
        tr = title_rect(g)
        for k, o in obs.items():
            if overlap(tr, o):
                errs.append(f'título {g["title"]} sobre {k}')
        for e in edges:
            for a in zip(e['pts'], e['pts'][1:]):
                if hits(a[0], a[1], tr, shrink=0):
                    errs.append(f'título {g["title"]} cruzado por {e["id"]}')
    gl = list(groups.items())
    for gid, g in gl:
        gr = (g['x'], g['y'], g['w'], g['h'])
        for k, o in obs.items():
            if overlap(gr, o) and k != 'bus':
                inside = o[0] >= gr[0] and o[1] >= gr[1] and o[0] + o[2] <= gr[0] + gr[2] and o[1] + o[3] <= gr[1] + gr[3]
                if not inside:
                    errs.append(f'grupo {gid} corta {k}')
    for i, (a, ga) in enumerate(gl):
        for b, gb in gl[i + 1:]:
            if overlap((ga['x'], ga['y'], ga['w'], ga['h']), (gb['x'], gb['y'], gb['w'], gb['h'])):
                errs.append(f'grupos sobrepostos {a} x {b}')
    return errs


# ============================================================================ XML
def attr(v): return escape(v, {'"': '&quot;'})
def frac(v, o, d): return round((v - o) / d, 4)


def block_style(b):
    k = b['kind']
    if k == 'bus':
        return (f'rounded=0;whiteSpace=wrap;html=1;fillColor={BUS_FILL};strokeColor={BLUE};strokeWidth=2;'
                f'fontColor={FG};align=center;verticalAlign=middle;fontSize=12;spacing=6;')
    if k in ('panel', 'header'):
        return (f'rounded=0;whiteSpace=wrap;html=1;fillColor={PANEL_FILL};strokeColor={PANEL_STROKE};fontColor={FG};'
                f'align=left;verticalAlign=middle;fontSize={b["size"]};spacing=9;')
    if k == 'tag':
        return (f'shape=mxgraph.flowchart.display;whiteSpace=wrap;html=1;fillColor={PANEL_FILL};strokeColor={YELLOW};'
                f'fontColor={FG};align=center;verticalAlign=middle;fontSize={b["size"]};spacing=2;')
    return (f'rounded=0;whiteSpace=wrap;html=1;fillColor={FILL};strokeColor={STROKE};fontColor={FG};'
            f'align=left;verticalAlign=top;fontSize=12;spacing={PAD};')


def vertex_xml(bid, b):
    return (f'<mxCell id="v2_{bid}" value="{attr(lines_html(b["lines"]))}" style="{block_style(b)}" vertex="1" parent="1">'
            f'<mxGeometry x="{b["x"]:g}" y="{b["y"]:g}" width="{b["w"]:g}" height="{b["h"]:g}" as="geometry" /></mxCell>')


def edge_xml(e):
    sb, db = blocks[e['src']], blocks[e['dst']]
    p0, p1 = e['pts'][0], e['pts'][-1]
    st = (f'endArrow=classic;endFill=1;html=1;rounded=0;strokeWidth=2;strokeColor={NET[e["net"]]};fontColor={NET[e["net"]]};'
          f'fontSize=11;fontStyle=1;labelBackgroundColor={BG};'
          f'exitX={frac(p0[0], sb["x"], sb["w"])};exitY={frac(p0[1], sb["y"], sb["h"])};exitDx=0;exitDy=0;'
          f'entryX={frac(p1[0], db["x"], db["w"])};entryY={frac(p1[1], db["y"], db["h"])};entryDx=0;entryDy=0;')
    geo = '<mxGeometry relative="1" as="geometry">'
    via = e['pts'][1:-1]
    if via:
        geo += '<Array as="points">' + ''.join(f'<mxPoint x="{x:g}" y="{y:g}" />' for x, y in via) + '</Array>'
    lr = label_rect(e)
    if lr and (lr[1][0] or lr[1][1]):
        geo += f'<mxPoint x="{lr[1][0]:g}" y="{lr[1][1]:g}" as="offset" />'
    geo += '</mxGeometry>'
    return (f'<mxCell id="v2_{e["id"]}" value="{attr(e["label"] or "")}" style="{st}" edge="1" parent="1" '
            f'source="v2_{e["src"]}" target="v2_{e["dst"]}">{geo}</mxCell>')


def group_xml(gid, g):
    va = 'top' if g['pos'] == 'top' else 'bottom'
    st = (f'rounded=1;arcSize=1;whiteSpace=wrap;html=1;fillColor=none;strokeColor={GROUP_STROKE};fontColor={FG};'
          f'align=left;verticalAlign={va};fontSize=13;fontStyle=1;spacingLeft=12;spacingTop=6;spacingBottom=6;')
    return (f'<mxCell id="v2_{gid}" value="{attr(g["title"])}" style="{st}" vertex="1" parent="1">'
            f'<mxGeometry x="{g["x"]:g}" y="{g["y"]:g}" width="{g["w"]:g}" height="{g["h"]:g}" as="geometry" /></mxCell>')


def build():
    parts = [group_xml(g, v) for g, v in groups.items()]
    parts += [vertex_xml(k, b) for k, b in blocks.items() if k not in ('hdr', 'legend')]
    parts += [vertex_xml('hdr', blocks['hdr']), vertex_xml('legend', blocks['legend'])]
    parts += [edge_xml(e) for e in edges]
    page_h = CP_Y + 158 + 40
    model = (f'<mxGraphModel dx="{W_PAGE}" dy="{page_h}" grid="1" page="1" gridSize="10" guides="1" tooltips="1" connect="1" '
             f'arrows="1" fold="1" pageScale="1" pageWidth="{W_PAGE}" pageHeight="{page_h}" math="0" shadow="0" '
             f'background="{BG}" adaptiveColors="auto"><root><mxCell id="0" /><mxCell id="1" parent="0" />'
             + ''.join(parts) + '</root></mxGraphModel>')
    return '<diagram name="Arquitetura v2 (16 bits)" id="after-clock-v2">' + model + '</diagram>'


def main():
    errs = validate()
    print(f'{len(blocks)} blocos, {len(edges)} conexões, {len(groups)} molduras')
    if errs:
        print('ERROS DE GEOMETRIA:')
        for x in errs:
            print('  -', x)
        return 1
    print('geometria OK: nenhuma conexão passa sobre bloco/painel/título e não há cruzamentos entre redes distintas')
    path = os.path.join(os.path.dirname(__file__), '..', '..', 'notes', 'C1AOP - Desenho arquitetural - revisado.drawio')
    path = os.path.normpath(path)
    src = open(path, encoding='utf-8').read()
    new = build()
    if 'id="after-clock-v2"' in src:
        src = re.sub(r'<diagram name="Arquitetura v2[^"]*" id="after-clock-v2">.*?</diagram>', lambda m: new, src, count=1, flags=re.S)
    else:
        src = src.replace('<mxfile host="app.diagrams.net">\n  ', '<mxfile host="app.diagrams.net">\n  ' + new + '\n  ', 1) \
            if '<mxfile host="app.diagrams.net">\n  ' in src else re.sub(r'(<mxfile[^>]*>)', lambda m: m.group(1) + '\n  ' + new, src, count=1)
        src = src.replace('<diagram name="Arquitetura organizada"', '<diagram name="Arquitetura v1 — 8 bits (plano B)"', 1)
        src = re.sub(r'pages="(\d+)"', lambda m: f'pages="{int(m.group(1)) + 1}"', src, count=1)
    open(path, 'w', encoding='utf-8').write(src)
    import xml.etree.ElementTree as ET
    root = ET.parse(path).getroot()
    print('páginas:', [d.get('name') for d in root.findall('diagram')])
    return 0


if __name__ == '__main__':
    sys.exit(main())
