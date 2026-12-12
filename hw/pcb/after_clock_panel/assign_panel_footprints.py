#!/usr/bin/env python3
from pathlib import Path
import re

P=Path(__file__).resolve().parent/'after_clock_panel.kicad_sch'

def block_at(s,start):
 d=0;q=False;e=False
 for i,c in enumerate(s[start:],start):
  if q:
   if e:e=False
   elif c=='\\':e=True
   elif c=='"':q=False
  elif c=='"':q=True
  elif c=='(':d+=1
  elif c==')':
   d-=1
   if d==0:return s[start:i+1]
 raise ValueError('block')

def top(s):
 out=[]
 for m in re.finditer(r'\n\t\((symbol|wire|label|junction|text|text_box|sheet_instances)\b',s):
  st=m.start()+1;out.append((st,block_at(s,st)))
 return out

foot={
 'J1':'Connector_PinHeader_2.54mm:PinHeader_2x19_P2.54mm_Vertical',
 'J2':'Connector_PinHeader_2.54mm:PinHeader_2x22_P2.54mm_Vertical',
 'SW1':'Button_Switch_THT:SW_PUSH_6mm',
 'SW2':'Button_Switch_THT:SW_PUSH_6mm',
 'SW3':'Button_Switch_THT:SW_SPST_THT',
}
for i in range(1,14):
 foot[f'D{i}']='LED_THT:LED_D5.0mm'
 foot[f'R{i}']='Resistor_THT:R_Axial_DIN0207_L6.3mm_D2.5mm_P10.16mm_Horizontal'

s=P.read_text()
changes=0
for st,b in sorted(top(s),reverse=True):
 m=re.search(r'\(property "Reference" "([^"]+)"',b)
 if not m or m.group(1) not in foot: continue
 f=foot[m.group(1)]
 nb=re.sub(r'(\(property "Footprint" ")[^"]*(")',rf'\g<1>{f}\2',b,count=1)
 if nb!=b:
  s=s[:st]+nb+s[st+len(b):]; changes+=1
P.write_text(s)
print('footprints atribuídos:',changes)
