#!/usr/bin/env python3
"""Corrige o deslocamento real dos sinais no P1 e adiciona os GNDs do header."""
from pathlib import Path
import re, uuid

ROOT=Path(__file__).resolve().parent
SCH=ROOT/'after_clock_panel.kicad_sch'

def uid(): return str(uuid.uuid4())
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
 raise ValueError('bloco')
def top(s):
 out=[]
 for m in re.finditer(r'\n\t\((symbol|wire|label|junction|text|text_box|sheet_instances)\b',s):
  st=m.start()+1;out.append((st,block_at(s,st)))
 return out
def shift(block,dx,dy,ref):
 def sh(m):
  k,x,y,t=m.groups(); z=lambda v:f'{float(v):.4f}'.rstrip('0').rstrip('.') or '0'
  return f'({k} {z(float(x)+dx)} {z(float(y)+dy)}{t})'
 block=re.sub(r'\((at|xy) (-?\d+(?:\.\d+)?) (-?\d+(?:\.\d+)?)([^)]*)\)',sh,block)
 block=re.sub(r'\(uuid "[^"]+"\)',lambda _:f'(uuid "{uid()}")',block)
 block=re.sub(r'(\(property "Reference" ")[^"]+(")',rf'\g<1>{ref}\2',block,count=1)
 block=re.sub(r'(\(reference ")[^"]+(")',rf'\g<1>{ref}\2',block,count=1)
 return block
def label(name,x,y):
 return f'''\t(label "{name}"
\t\t(at {x:g} {y:g} 0)
\t\t(effects (font (size 1.27 1.27)) (justify left bottom))
\t\t(uuid "{uid()}")
\t)'''

def main():
 s=SCH.read_text()
 # Remove only labels attached to the old P1 contacts, not the labels on LED circuits.
 spans=[]
 for st,b in top(s):
  if not b.startswith('\t(label "PANEL_'): continue
  m=re.search(r'\(at ([^ ]+) ([^ ]+) ',b)
  if not m: continue
  x=float(m.group(1))
  if abs(x-26.67)<.01 or abs(x-39.37)<.01: spans.append((st,st+len(b)))
 for a,b in sorted(spans,reverse=True): s=s[:a]+s[b:]
 # Existing GND template.
 blocks=top(s); gnd=next(b for _,b in blocks if '\n\t\t(lib_id "power:GND")' in b)
 # Correct P1 mapping: pins 1/2 are GND; panel signals start at 4 and 23.
 p1={23:'PANEL_D7',24:'PANEL_D6',25:'PANEL_D5',26:'PANEL_D4',27:'PANEL_D3',28:'PANEL_D2',29:'PANEL_D1',30:'PANEL_D0',31:'PANEL_STATE3',32:'PANEL_STATE2',33:'PANEL_STATE1',4:'PANEL_HALT'}
 def xy(pin):
  row=(pin-1)//2; return (26.67 if pin%2 else 39.37, 57.15+22.86-row*2.54)
 add=[]
 for pin,name in p1.items():
  x,y=xy(pin); add.append(label(name,x,y))
 for n,pin in enumerate((1,2),17):
  x,y=xy(pin); add.append(shift(gnd,x-111.76,y-36.83,f'#PWR{n:02d}'))
 pos=s.find('\n\t(sheet_instances')
 if pos<0: raise RuntimeError('sheet_instances')
 s=s[:pos]+'\n'+'\n'.join(add)+s[pos:]
 SCH.write_text(s)
 print('P1 corrigido; GND nos contatos 1 e 2')
if __name__=='__main__': main()
