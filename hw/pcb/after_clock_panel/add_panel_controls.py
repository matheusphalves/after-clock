#!/usr/bin/env python3
"""Adiciona os controles passivos ao esquemático já preenchido do painel."""
from pathlib import Path
import re
import uuid

P = Path(__file__).resolve().parent / 'after_clock_panel.kicad_sch'

def uid(): return str(uuid.uuid4())

def block_at(text, start):
    depth = 0; quoted = False; esc = False
    for i in range(start, len(text)):
        c = text[i]
        if quoted:
            if esc: esc = False
            elif c == '\\': esc = True
            elif c == '"': quoted = False
            continue
        if c == '"': quoted = True
        elif c == '(': depth += 1
        elif c == ')':
            depth -= 1
            if depth == 0: return text[start:i+1]
    raise ValueError('bloco sem fechamento')

def top_blocks(text):
    out=[]
    for m in re.finditer(r'\n\t\((symbol|wire|label|junction|text|text_box|sheet_instances)\b',text):
        st=m.start()+1; out.append((st,block_at(text,st)))
    return out

def clone_shift(block,dx,dy,ref):
    def sh(m):
        kind,x,y,tail=m.groups()
        def f(v):
            z=f'{float(v):.4f}'.rstrip('0').rstrip('.'); return z or '0'
        return f'({kind} {f(float(x)+dx)} {f(float(y)+dy)}{tail})'
    block=re.sub(r'\((at|xy) (-?\d+(?:\.\d+)?) (-?\d+(?:\.\d+)?)([^)]*)\)',sh,block)
    block=re.sub(r'\(uuid "[^"]+"\)',lambda _:f'(uuid "{uid()}")',block)
    block=re.sub(r'(\(property "Reference" ")[^"]+(")',rf'\g<1>{ref}\2',block,count=1)
    block=re.sub(r'(\(reference ")[^"]+(")',rf'\g<1>{ref}\2',block,count=1)
    return block

def label(name,x,y):
    return f'''\t(label "{name}"
\t\t(at {x:g} {y:g} 0)
\t\t(effects
\t\t\t(font (size 1.27 1.27))
\t\t\t(justify left bottom)
\t\t)
\t\t(uuid "{uid()}")
\t)'''

def wire(x1,y1,x2,y2):
    return f'''\t(wire
\t\t(pts (xy {x1:g} {y1:g}) (xy {x2:g} {y2:g}))
\t\t(stroke (width 0) (type default))
\t\t(uuid "{uid()}")
\t)'''

def custom_lib():
    return '''\t\t(symbol "Switch:SW_Push"
\t\t\t(pin_names (offset 1.016))
\t\t\t(exclude_from_sim no) (in_bom yes) (on_board yes) (in_pos_files yes)
\t\t\t(property "Reference" "SW" (at 0 3.81 0) (show_name yes) (effects (font (size 1.27 1.27))))
\t\t\t(property "Value" "SW_Push" (at 0 -3.81 0) (show_name yes) (effects (font (size 1.27 1.27))))
\t\t\t(property "Footprint" "Button_Switch_THT:SW_PUSH_6mm" (at 0 0 0) (show_name no) (hide yes) (effects (font (size 1.27 1.27))))
\t\t\t(property "Datasheet" "" (at 0 0 0) (show_name no) (hide yes) (effects (font (size 1.27 1.27))))
\t\t\t(symbol "SW_Push_0_1"
\t\t\t\t(circle (center 0 0) (radius 1.27) (stroke (width 0.254) (type default)) (fill (type none)))
\t\t\t\t(line (start -1.27 0) (end 1.27 0) (stroke (width 0.254) (type default)))
\t\t\t)
\t\t\t(symbol "SW_Push_1_1"
\t\t\t\t(pin passive line (at -2.54 0 0) (length 1.27) (name "1" (effects (font (size 1.27 1.27)))) (number "1" (effects (font (size 1.27 1.27)))))
\t\t\t\t(pin passive line (at 2.54 0 180) (length 1.27) (name "2" (effects (font (size 1.27 1.27)))) (number "2" (effects (font (size 1.27 1.27)))))
\t\t\t)
\t\t)
\t\t(symbol "Switch:SW_SPST"
\t\t\t(pin_names (offset 1.016))
\t\t\t(exclude_from_sim no) (in_bom yes) (on_board yes) (in_pos_files yes)
\t\t\t(property "Reference" "SW" (at 0 3.81 0) (show_name yes) (effects (font (size 1.27 1.27))))
\t\t\t(property "Value" "SW_SPST" (at 0 -3.81 0) (show_name yes) (effects (font (size 1.27 1.27))))
\t\t\t(property "Footprint" "Button_Switch_THT:SW_SPST_THT" (at 0 0 0) (show_name no) (hide yes) (effects (font (size 1.27 1.27))))
\t\t\t(property "Datasheet" "" (at 0 0 0) (show_name no) (hide yes) (effects (font (size 1.27 1.27))))
\t\t\t(symbol "SW_SPST_0_1"
\t\t\t\t(line (start -1.27 0) (end 0.8 1.27) (stroke (width 0.254) (type default)))
\t\t\t\t(circle (center -1.27 0) (radius 0.3) (stroke (width 0.254) (type default)) (fill (type none)))
\t\t\t\t(circle (center 1.27 0) (radius 0.3) (stroke (width 0.254) (type default)) (fill (type none)))
\t\t\t)
\t\t\t(symbol "SW_SPST_1_1"
\t\t\t\t(pin passive line (at -2.54 0 0) (length 1.27) (name "1" (effects (font (size 1.27 1.27)))) (number "1" (effects (font (size 1.27 1.27)))))
\t\t\t\t(pin passive line (at 2.54 0 180) (length 1.27) (name "2" (effects (font (size 1.27 1.27)))) (number "2" (effects (font (size 1.27 1.27)))))
\t\t\t)
\t\t)
'''

def switch_instance(lib,ref,value,footprint,x,y):
    return f'''\t(symbol
\t\t(lib_id "{lib}")
\t\t(at {x:g} {y:g} 0)
\t\t(unit 1) (body_style 1) (exclude_from_sim no) (in_bom yes) (on_board yes) (in_pos_files yes) (dnp no)
\t\t(fields_autoplaced yes)
\t\t(uuid "{uid()}")
\t\t(property "Reference" "{ref}" (at {x:g} {y-5:g} 0) (show_name yes) (effects (font (size 1.27 1.27))))
\t\t(property "Value" "{value}" (at {x:g} {y+5:g} 0) (show_name yes) (effects (font (size 1.27 1.27))))
\t\t(property "Footprint" "{footprint}" (at {x:g} {y:g} 0) (show_name no) (hide yes) (effects (font (size 1.27 1.27))))
\t\t(property "Datasheet" "" (at {x:g} {y:g} 0) (show_name no) (hide yes) (effects (font (size 1.27 1.27))))
\t\t(pin "1" (uuid "{uid()}"))
\t\t(pin "2" (uuid "{uid()}"))
\t\t(instances (project "after_clock_panel" (path "/68102965-fefe-4f63-9839-719ba4fa0789" (reference "{ref}") (unit 1))))
\t)'''

def main():
    s=P.read_text(encoding='utf-8')
    if 'lib_id "Switch:SW_Push"' in s:
        print('controles já presentes; nada feito'); return
    blocks=top_blocks(s)
    gnd=next(b for _,b in blocks if '\n\t\t(lib_id "power:GND")' in b)
    # Add the custom library definitions before the library's embedded_fonts marker.
    marker='\n\t\t\t(embedded_fonts no)'
    pos=s.find(marker)
    if pos<0: raise RuntimeError('marcador da biblioteca não encontrado')
    s=s[:pos]+ '\n'+custom_lib()+s[pos:]
    # Recompute instance insertion point after library change.
    pos=s.find('\n\t(sheet_instances')
    controls=[]
    specs=[('Switch:SW_Push','SW1','STEP','Button_Switch_THT:SW_PUSH_6mm','PANEL_STEP_N',145,155,'#PWR14'),
           ('Switch:SW_Push','SW2','RESET','Button_Switch_THT:SW_PUSH_6mm','PANEL_RESET_N',145,175,'#PWR15'),
           ('Switch:SW_SPST','SW3','RUN/STEP','Button_Switch_THT:SW_SPST_THT','PANEL_RUN_SW',145,195,'#PWR16')]
    for lib,ref,val,fp,net,x,y,pwr in specs:
        controls.append(switch_instance(lib,ref,val,fp,x,y))
        controls.append(label(net,x-2.54,y))
        controls.append(clone_shift(gnd, (x+2.54)-111.76, (y+5.08)-36.83, pwr))
        controls.append(wire(x+2.54,y,x+2.54,y+5.08))
    s=s[:pos]+'\n'+'\n'.join(controls)+s[pos:]
    P.write_text(s,encoding='utf-8')
    print('controles adicionados: STEP, RESET, RUN/STEP')

if __name__=='__main__': main()
