#!/usr/bin/env python3
"""Corrige nets nos pads J1/J2 sem destruir as posições manuais ajustadas no PCB Editor."""
from pathlib import Path
import re
P=Path(__file__).resolve().parent/'after_clock_panel.kicad_pcb'
NET={'GND':1,'PANEL_D7':2,'PANEL_D6':3,'PANEL_D5':4,'PANEL_D4':5,'PANEL_D3':6,'PANEL_D2':7,'PANEL_D1':8,'PANEL_D0':9,'PANEL_STATE3':10,'PANEL_STATE2':11,'PANEL_STATE1':12,'PANEL_STATE0':13,'PANEL_HALT':14,'PANEL_STEP_N':15,'PANEL_RESET_N':16,'PANEL_RUN_SW':17}
J1={1:'GND',2:'GND',4:'PANEL_HALT',23:'PANEL_D7',24:'PANEL_D6',25:'PANEL_D5',26:'PANEL_D4',27:'PANEL_D3',28:'PANEL_D2',29:'PANEL_D1',30:'PANEL_D0',31:'PANEL_STATE3',32:'PANEL_STATE2',33:'PANEL_STATE1'}
J2={5:'GND',6:'GND',7:'PANEL_STATE0',8:'PANEL_RUN_SW',9:'PANEL_RESET_N',10:'PANEL_STEP_N'}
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
def footprints(s):
 out=[]
 for m in re.finditer(r'\n\t\(footprint ',s):
  st=m.start()+1;out.append((st,block_at(s,st)))
 return out
def update_fp(block,mapping):
 positions=[]
 for m in re.finditer(r'\n\t\(pad ',block):
  st=m.start()+1;positions.append((st,block_at(block,st)))
 for st,pad in sorted(positions,reverse=True):
  m=re.match(r'\(pad "(\d+)"',pad); n=int(m.group(1))
  if n not in mapping: continue
  name=mapping[n]; repl=f'(net {NET[name]} "{name}")'
  if re.search(r'\(net \d+ "[^"]+"\)',pad):
   np=re.sub(r'\(net \d+ "[^"]+"\)',repl,pad,count=1)
  else:
   np=pad[:-1]+' '+repl+')'
  block=block[:st]+np+block[st+len(pad):]
 return block
s=P.read_text()
for st,b in sorted(footprints(s),reverse=True):
 m=re.search(r'\(property "Reference" "([^"]+)"',b)
 if not m: continue
 mapping=J1 if m.group(1)=='J1' else J2 if m.group(1)=='J2' else None
 if mapping:
  nb=update_fp(b,mapping);s=s[:st]+nb+s[st+len(b):]
P.write_text(s)
print('nets J1/J2 corrigidos; posições manuais preservadas')
