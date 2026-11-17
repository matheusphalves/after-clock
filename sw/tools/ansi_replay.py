#!/usr/bin/env python3
"""Reproduz, numa tela virtual de terminal, o que a CPU enviou pela UART.

Entrada: o log gerado por  run_asm.sh -x arquivo.log  (uma linha "ciclo byte-em-hexa" por byte).
Interpreta o necessário de ANSI: ESC[2J (limpa), ESC[l;cH (move o cursor), ESC[?25l/h (ignorados),
CR, LF, BS e caracteres imprimíveis. Um "quadro" é a tela depois de uma pausa na saída (a CPU ficou
sem enviar bytes por --pausa ciclos de clock).

Uso:  ansi_replay.py saida.log                 anima no terminal (--atraso segundos entre quadros)
      ansi_replay.py saida.log --texto         imprime todos os quadros em texto, numerados
      ansi_replay.py saida.log --desde-limpar  ignora tudo antes do primeiro ESC[2J (começa no jogo)
"""
import argparse, sys, time

LIN, COL = 24, 80


class Tela:
    def __init__(self):
        self.g = [[' '] * COL for _ in range(LIN)]
        self.r = self.c = 0
        self.estado = 0          # 0 normal, 1 viu ESC, 2 dentro de CSI
        self.par = ''
        self.limpou = 0          # quantas vezes ESC[2J apareceu

    def byte(self, b):
        if self.estado == 1:
            self.estado = 2 if b == 0x5B else 0
            self.par = ''
            return
        if self.estado == 2:
            ch = chr(b)
            if ch.isdigit() or ch in ';?':
                self.par += ch
                return
            self.csi(ch)
            self.estado = 0
            return
        if b == 0x1B:
            self.estado = 1
        elif b == 13:
            self.c = 0
        elif b == 10:
            self.r += 1
            if self.r >= LIN:
                self.g.pop(0); self.g.append([' '] * COL); self.r = LIN - 1
        elif b == 8:
            self.c = max(0, self.c - 1)
        elif 32 <= b < 127:
            if self.c >= COL:
                self.c = 0; self.r = min(LIN - 1, self.r + 1)
            self.g[self.r][self.c] = chr(b)
            self.c += 1

    def csi(self, f):
        if f == 'J' and self.par in ('2', ''):
            self.g = [[' '] * COL for _ in range(LIN)]
            self.limpou += 1
        elif f == 'H':
            p = [x for x in self.par.split(';')] + ['', '']
            lin = int(p[0]) if p[0].isdigit() else 1
            col = int(p[1]) if p[1].isdigit() else 1
            self.r = min(LIN - 1, max(0, lin - 1)); self.c = min(COL - 1, max(0, col - 1))
        # 'l', 'h', 'm' e outros: ignorados

    def texto(self):
        linhas = [''.join(l).rstrip() for l in self.g]
        while linhas and not linhas[-1]:
            linhas.pop()
        return '\n'.join(linhas)


def quadros(caminho, pausa, desde_limpar):
    t = Tela()
    out, ultimo, sujo = [], None, False
    for n, linha in enumerate(open(caminho, encoding='ascii'), 1):
        partes = linha.split()
        if len(partes) != 2:
            continue
        ciclo = int(partes[0])
        try:
            b = int(partes[1], 16)
        except ValueError:          # byte indefinido na simulação (XX): mostra como '?'
            b = 0x3F
        if ultimo is not None and ciclo - ultimo >= pausa and sujo:
            out.append((ultimo, t.limpou, t.texto())); sujo = False
        t.byte(b); ultimo = ciclo; sujo = True
    if sujo:
        out.append((ultimo, t.limpou, t.texto()))
    if desde_limpar:
        out = [q for q in out if q[1] >= 1]
    # tira quadros repetidos em sequência
    res = []
    for q in out:
        if not res or res[-1][2] != q[2]:
            res.append(q)
    return res


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('log')
    ap.add_argument('--pausa', type=int, default=3000, help='ciclos sem saída que encerram um quadro (padrão 3000)')
    ap.add_argument('--atraso', type=float, default=0.25, help='segundos entre quadros na animação (padrão 0.25)')
    ap.add_argument('--texto', action='store_true', help='imprime todos os quadros em texto, sem animar')
    ap.add_argument('--desde-limpar', action='store_true', help='começa no primeiro ESC[2J (descarta o monitor antes do jogo)')
    ap.add_argument('--quadro', type=int, action='append', help='com --texto: mostra só estes quadros (1, 2, ...)')
    a = ap.parse_args()
    qs = quadros(a.log, a.pausa, a.desde_limpar)
    if not qs:
        sys.exit('nenhum quadro no log')
    if a.texto:
        for i, (ciclo, _, tx) in enumerate(qs, 1):
            if a.quadro and i not in a.quadro:
                continue
            print(f'===== quadro {i}/{len(qs)}  (ciclo {ciclo}) =====')
            print(tx)
        return
    try:
        for i, (ciclo, _, tx) in enumerate(qs, 1):
            sys.stdout.write('\x1b[H\x1b[2J' + tx + f'\n\n[quadro {i}/{len(qs)}  ciclo {ciclo}]\n')
            sys.stdout.flush()
            time.sleep(a.atraso)
    except KeyboardInterrupt:
        pass


if __name__ == '__main__':
    main()
