#!/usr/bin/env python3
"""Gera uma primeira placa visual do painel After Clock para abrir no PCB Editor/3D Viewer.

A placa é deliberadamente inicial: tem footprints, nets, contorno e modelos 3D, mas ainda
não tem roteamento. O roteamento e o DRC serão feitos depois de conferir a mecânica.
"""
from pathlib import Path
import uuid

OUT = Path(__file__).resolve().parent / 'after_clock_panel.kicad_pcb'

def U(): return str(uuid.uuid4())

def q(s): return '"' + s.replace('"','\\"') + '"'

def prop(name,value,x,y,layer='F.SilkS',hide=False):
    h=' hide' if hide else ''
    return f'''\t\t(property {q(name)} {q(value)}
\t\t\t(at {x:g} {y:g} 0)
\t\t\t(layer {q(layer)}){h}
\t\t\t(effects (font (size 1 1) (thickness 0.15)))
\t\t)'''

def model(path):
    return f'''\t\t(model {q(path)}
\t\t\t(offset (xyz 0 0 0))
\t\t\t(scale (xyz 1 1 1))
\t\t\t(rotate (xyz 0 0 0))
\t\t)'''

def fp_header(ref,value,x,y,descr='',rot=0):
    return f'''(footprint {q(value)}
\t(layer "F.Cu")
\t(at {x:g} {y:g} {rot:g})
\t(uuid "{U()}")
{prop('Reference',ref,0,-4,'F.SilkS')}
{prop('Value',value,0,4,'F.Fab',True)}
'''

def pad(num,x,y,net=0,name=''):
    netpart=f' (net {net} {q(name)})' if net else ''
    shape='rect' if str(num)=='1' else 'circle'
    return f'\t(pad {q(str(num))} thru_hole {shape} (at {x:g} {y:g}) (size 2.2 2.2) (drill 1) (layers "*.Cu" "*.Mask"){netpart})\n'

def connector(ref,cols,rows,x,y,nets,modelname,rot=0):
    value=f'PinSocket_2x{rows}_P2.54mm_Vertical'
    s=fp_header(ref,value,x,y,rot=rot)
    for row in range(rows):
        odd=1+2*row; even=2+2*row
        s+=pad(odd,-1.27,row*2.54,nets.get(odd,(0,''))[0],nets.get(odd,(0,''))[1])
        s+=pad(even,1.27,row*2.54,nets.get(even,(0,''))[0],nets.get(even,(0,''))[1])
    s+=model('${KICAD10_3DMODEL_DIR}/Connector_PinHeader_2.54mm.3dshapes/'+modelname)
    return s+')\n'

def led(ref,netname,x,y,netid):
    s=fp_header(ref,'LED_D5.0mm',x,y)
    s+='\t(fp_circle (center 0 0) (end 2.5 0) (stroke (width 0.3) (type default)) (fill none) (layer "F.SilkS"))\n'
    s+='\t(fp_line (start -1 -1) (end -1 1) (stroke (width 0.3) (type default)) (layer "F.SilkS"))\n'
    s+=pad(1,-1.27,0,1,'GND')
    s+=pad(2,1.27,0,netid,netname)
    s+=model('${KICAD10_3DMODEL_DIR}/LED_THT.3dshapes/LED_D5.0mm.wrl')
    return s+')\n'

def resistor(ref,netname,x,y,netid):
    s=fp_header(ref,'R_Axial_DIN0207',x,y)
    s+='\t(fp_rect (start -3.2 -1.25) (end 3.2 1.25) (stroke (width 0.25) (type default)) (fill none) (layer "F.SilkS"))\n'
    s+=pad(1,-5.08,0,netid,netname)
    s+=pad(2,5.08,0,netid,netname)
    s+=model('${KICAD10_3DMODEL_DIR}/Resistor_THT.3dshapes/R_Axial_DIN0207_L6.3mm_D2.5mm_P10.16mm_Horizontal.wrl')
    return s+')\n'

def switch(ref,value,x,y,netid,netname,modelpath=None):
    s=fp_header(ref,value,x,y)
    s+='\t(fp_rect (start -3 -3) (end 3 3) (stroke (width 0.3) (type default)) (fill none) (layer "F.SilkS"))\n'
    s+=pad(1,-2.54,0,netid,netname)
    s+=pad(2,2.54,0,1,'GND')
    if modelpath: s+=model(modelpath)
    return s+')\n'

def text(txt,x,y,size=1.5):
    return f'''(gr_text {q(txt)} (at {x:g} {y:g}) (layer "F.SilkS")
\t(uuid "{U()}")
\t(effects (font (size {size:g} {size:g}) (thickness 0.25)))
)\n'''

# Nets. LED nets are ordered D7..D0, state3..state0, HALT, then controls.
names=['GND','PANEL_D7','PANEL_D6','PANEL_D5','PANEL_D4','PANEL_D3','PANEL_D2','PANEL_D1','PANEL_D0','PANEL_STATE3','PANEL_STATE2','PANEL_STATE1','PANEL_STATE0','PANEL_HALT','PANEL_STEP_N','PANEL_RESET_N','PANEL_RUN_SW']
net={n:i+1 for i,n in enumerate(names)}
head='''(kicad_pcb (version 20260206) (generator "pcbnew") (generator_version "10.0")
\t(general (thickness 1.6))
\t(paper "A4")
\t(layers
\t\t(0 "F.Cu" signal)
\t\t(31 "B.Cu" signal)
\t\t(36 "B.SilkS" user "b.Silkscreen")
\t\t(37 "F.SilkS" user "f.Silkscreen")
\t\t(44 "Edge.Cuts" user)
\t)
'''
for i,n in enumerate(names,1): head+=f'\t(net {i} {q(n)})\n'
body=''
# Board outline 160 x 100 mm.
for x1,y1,x2,y2 in [(5,5,165,5),(165,5,165,105),(165,105,5,105),(5,105,5,5)]:
 body+=f'''(gr_line (start {x1} {y1}) (end {x2} {y2}) (stroke (width 0.1) (type default)) (layer "Edge.Cuts") (uuid "{U()}"))\n'''
body+=text('AFTER CLOCK',85,10,2.5)+text('PAINEL FRONTAL  -  3V3',85,97,1.2)
body+=text('P1 / P2 - SOQUETES FEMEA 2.54 mm',45,13,1.3)+text('DATA D7..D0',100,15,1.4)+text('STATE / HALT',140,15,1.4)+text('STEP   RESET   RUN/STEP',132,78,1.1)
# Orientação compacta: P1 e P2 verticais, lado a lado.
p1nets={1:(net['GND'],'GND'),2:(net['GND'],'GND'),4:(net['PANEL_HALT'],'PANEL_HALT'),23:(net['PANEL_D7'],'PANEL_D7'),24:(net['PANEL_D6'],'PANEL_D6'),25:(net['PANEL_D5'],'PANEL_D5'),26:(net['PANEL_D4'],'PANEL_D4'),27:(net['PANEL_D3'],'PANEL_D3'),28:(net['PANEL_D2'],'PANEL_D2'),29:(net['PANEL_D1'],'PANEL_D1'),30:(net['PANEL_D0'],'PANEL_D0'),31:(net['PANEL_STATE3'],'PANEL_STATE3'),32:(net['PANEL_STATE2'],'PANEL_STATE2'),33:(net['PANEL_STATE1'],'PANEL_STATE1')}
p2nets={5:(net['GND'],'GND'),6:(net['GND'],'GND'),7:(net['PANEL_STATE0'],'PANEL_STATE0'),8:(net['PANEL_RUN_SW'],'PANEL_RUN_SW'),9:(net['PANEL_RESET_N'],'PANEL_RESET_N'),10:(net['PANEL_STEP_N'],'PANEL_STEP_N')}
body+=connector('J1',2,19,20,30,p1nets,'PinSocket_2x19_P2.54mm_Vertical.wrl',0)
body+=connector('J2',2,22,29,30,p2nets,'PinSocket_2x22_P2.54mm_Vertical.wrl',0)
# LEDs and series resistors in two visual columns.
lednets=['PANEL_D7','PANEL_D6','PANEL_D5','PANEL_D4','PANEL_D3','PANEL_D2','PANEL_D1','PANEL_D0','PANEL_STATE3','PANEL_STATE2','PANEL_STATE1','PANEL_STATE0','PANEL_HALT']
for i,n in enumerate(lednets):
 col=0 if i<8 else 1; row=i if i<8 else i-8
 xled=100 if col==0 else 140; xres=xled-12.7; y=22+row*9
 body+=resistor(f'R{i+1}',n,xres,y,net[n])
 body+=led(f'D{i+1}',n,xled,y,net[n])
# Controls on lower right.
body+=switch('SW1','STEP',125,82,net['PANEL_STEP_N'],'PANEL_STEP_N','${KICAD10_3DMODEL_DIR}/Button_Switch_THT.3dshapes/SW_PUSH_6mm.wrl')
body+=switch('SW2','RESET',142,82,net['PANEL_RESET_N'],'PANEL_RESET_N','${KICAD10_3DMODEL_DIR}/Button_Switch_THT.3dshapes/SW_PUSH_6mm.wrl')
body+=switch('SW3','RUN/STEP',153,92,net['PANEL_RUN_SW'],'PANEL_RUN_SW',None)
OUT.write_text(head+body+')\n',encoding='utf-8')
print('PCB gerado:',OUT)
print('nets:',len(names),'LEDs:',len(lednets),'resistores:',len(lednets),'controles: 3')
