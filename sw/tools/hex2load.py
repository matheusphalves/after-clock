#!/usr/bin/env python3
"""Converte um arquivo Intel HEX (gerado por asm.py --hex) no texto que o comando L do monitor espera.

Uso:  hex2load.py programa.hex [--base 0x4000] [--linha 16]
Saída (para colar no terminal depois de "L <endereço>"):  linhas de bytes em hexa e a linha ".CC"
onde CC é a soma dos bytes módulo 256. O endereço da primeira linha vem do arquivo (ou de --base).
Só os bytes a partir de --base são enviados (padrão: o menor endereço do arquivo).
"""
import argparse, sys


def ler_hex(caminho):
    mem = {}
    for n, linha in enumerate(open(caminho, encoding='ascii'), 1):
        linha = linha.strip()
        if not linha:
            continue
        if not linha.startswith(':'):
            sys.exit(f'{caminho}:{n}: linha sem ":"')
        b = bytes.fromhex(linha[1:])
        if sum(b) & 0xFF:
            sys.exit(f'{caminho}:{n}: soma de verificação do Intel HEX incorreta')
        tam, end, tipo = b[0], (b[1] << 8) | b[2], b[3]
        if tipo == 1:
            break
        if tipo != 0:
            sys.exit(f'{caminho}:{n}: tipo de registro {tipo} não suportado')
        for i in range(tam):
            mem[end + i] = b[4 + i]
    return mem


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('hex')
    ap.add_argument('--base', type=lambda s: int(s, 0), help='endereço inicial a enviar (padrão: o menor do arquivo)')
    ap.add_argument('--linha', type=int, default=16, help='bytes por linha (padrão 16)')
    a = ap.parse_args()
    mem = ler_hex(a.hex)
    if not mem:
        sys.exit('arquivo sem dados')
    base = a.base if a.base is not None else min(mem)
    fim = max(mem)
    dados = [mem.get(e, 0) for e in range(base, fim + 1)]
    print(f'; L {base:04X}   ({len(dados)} bytes)', file=sys.stderr)
    for i in range(0, len(dados), a.linha):
        print(' '.join(f'{x:02X}' for x in dados[i:i + a.linha]))
    print(f'.{sum(dados) & 0xFF:02X}')


if __name__ == '__main__':
    main()
