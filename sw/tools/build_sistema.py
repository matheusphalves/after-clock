#!/usr/bin/env python3
"""Monta o sistema do After Clock: BIOS + bootloader + aplicativos + imagem do SO numa ROM de 4 KB.

O montador (asm.py) não tem include nem ligador. Este script monta cada aplicativo para
0x4000, empacota os bytes dos aplicativos em APP_DATA na ROM, gera a tabela usada pelo
SO e monta o restante do sistema.

Uso:  build_sistema.py [--rom-pkg arquivo.vhd] [--saida pasta]
"""
import argparse
import os
import re
import subprocess
import sys
import tempfile

RAIZ = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
SIS = os.path.join(RAIZ, 'sw', 'sistema')
ASM = os.path.join(RAIZ, 'sw', 'tools', 'asm.py')
APPS = [
    ('OLA_SO', os.path.join(RAIZ, 'sw', 'examples', 'ola_so.asm')),
    ('CALC', os.path.join(RAIZ, 'sw', 'apps', 'calculadora.asm')),
]


def le(nome):
    return open(os.path.join(SIS, nome), encoding='utf-8').read()


def montar(fonte, **opc):
    """Roda asm.py sobre um texto; devolve memória, símbolos e listagem."""
    with tempfile.TemporaryDirectory() as t:
        src = os.path.join(t, 'x.asm')
        open(src, 'w', encoding='utf-8').write(fonte)
        args = [sys.executable, ASM, src, '--hex', os.path.join(t, 'x.hex'), '--lst', os.path.join(t, 'x.lst')]
        if opc.get('rom_pkg'):
            args += ['--rom-pkg', opc['rom_pkg']]
        r = subprocess.run(args, capture_output=True, text=True)
        if r.returncode != 0:
            sys.exit('erro do montador:\n' + r.stdout + r.stderr)
        mem = {}
        for linha in open(os.path.join(t, 'x.hex'), encoding='ascii'):
            linha = linha.strip()
            if not linha.startswith(':'):
                continue
            b = bytes.fromhex(linha[1:])
            if b[3] == 0:
                endereco = (b[1] << 8) | b[2]
                for i in range(b[0]):
                    mem[endereco + i] = b[4 + i]
        lst = open(os.path.join(t, 'x.lst'), encoding='utf-8').read()
        simbolos = {m.group(1): int(m.group(2), 16) for m in re.finditer(r'^\s+(\w+)\s+0x([0-9A-Fa-f]{4})\s*$', lst, re.M)}
        return mem, simbolos, lst


def preparar_apps(defs, app_data):
    """Monta os aplicativos e devolve definições, bytes empacotados e metadados."""
    infos = []
    cursor = app_data
    for nome, caminho in APPS:
        fonte = open(caminho, encoding='utf-8').read()
        mem, _, _ = montar(fonte)
        if not mem or min(mem) != 0x4000:
            sys.exit(f'aplicativo {nome} deveria começar em ORG 0x4000')
        tamanho = max(mem) - 0x4000 + 1
        dados = [mem.get(0x4000 + i, 0) for i in range(tamanho)]
        infos.append({'name': nome, 'path': caminho, 'src': cursor, 'len': tamanho, 'data': dados})
        cursor += tamanho

    app_defs = [
        '; ---- Aplicativos residentes, gerado por build_sistema.py',
        f'APP_COUNT EQU {len(infos)}',
    ]
    for i, info in enumerate(infos):
        app_defs += [f'APP{i}_SRC EQU 0x{info["src"]:04X}', f'APP{i}_LEN EQU {info["len"]}']

    app_blob = ['; ---- Bytes dos aplicativos residentes (gerado por build_sistema.py)', '        ORG APP_DATA', 'app_data_begin:']
    for info in infos:
        app_blob.append(f'; {info["name"]}: {info["len"]} bytes')
        for i in range(0, info['len'], 16):
            app_blob.append('        DB ' + ', '.join(str(x) for x in info['data'][i:i + 16]))
    app_blob.append('app_data_end:')
    return '\n'.join(app_defs) + '\n', '\n'.join(app_blob) + '\n', infos, cursor


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--rom-pkg', default=os.path.join(RAIZ, 'hw', 'kit', 'rom_sistema_pkg.vhd'))
    ap.add_argument('--saida', default=None, help='pasta para a listagem (padrão: não grava)')
    a = ap.parse_args()

    defs = le('defs.inc')
    ed = {m.group(1): int(m.group(2), 0) for m in re.finditer(r'^(\w+)\s+EQU\s+(0x[0-9A-Fa-f]+|\d+)', defs, re.M)}
    app_defs, app_blob, apps, app_end = preparar_apps(defs, ed['APP_DATA'])
    if app_end > ed['OS_IMG']:
        sys.exit(f'aplicativos ocupam até 0x{app_end:04X}, mas a imagem do SO começa em 0x{ed["OS_IMG"]:04X}')

    # 1. monta o SO já conhecendo a origem e o tamanho dos aplicativos.
    mem_so, _, _ = montar(defs + '\n' + app_defs + '\n' + le('os.asm'))
    os_ram = ed['OS_RAM']
    if min(mem_so) != os_ram:
        sys.exit(f'o SO deveria começar em 0x{os_ram:04X}, mas começa em 0x{min(mem_so):04X}')
    os_len = max(mem_so) - os_ram + 1
    corpo_so = [mem_so.get(os_ram + i, 0) for i in range(os_len)]
    os_sum = sum(corpo_so) & 0xFF
    if os_len > 0x1000 - ed['OS_IMG']:
        sys.exit(f'o SO ({os_len} bytes) não cabe na ROM a partir de 0x{ed["OS_IMG"]:04X}')

    imagem_so = ['; ---- Imagem do SO guardada na ROM (GERADA por build_sistema.py)', '        ORG OS_IMG', 'imagem_so:']
    for i in range(0, os_len, 16):
        imagem_so.append('        DB ' + ', '.join(str(x) for x in corpo_so[i:i + 16]))
    imagem_so.append('imagem_so_fim:')

    # 2. monta a ROM completa.
    rom = '\n'.join([
        defs,
        app_defs,
        f'OS_LEN EQU {os_len}',
        f'OS_SUM EQU {os_sum}',
        le('bios.asm'),
        le('boot.asm'),
        app_blob,
        '\n'.join(imagem_so),
    ]) + '\n'
    mem, sim, lst = montar(rom, rom_pkg=a.rom_pkg)

    def end(nome):
        return sim[nome.upper()]

    # 3. conferências de regiões e imagens.
    def regiao(nome, ini, fim):
        if not (ini <= end(nome) <= fim):
            sys.exit(f'{nome} em 0x{end(nome):04X} está fora de 0x{ini:04X}-0x{fim:04X}')

    regiao('bios_fim', ed['BIOS_CODE'], ed['BOOT_CODE'])
    regiao('boot_fim', ed['BOOT_CODE'], ed['APP_DIR_ROM'])
    regiao('app_data_end', ed['APP_DATA'], ed['OS_IMG'])
    regiao('imagem_so_fim', ed['OS_IMG'], 0x1000)
    if end('imagem_so_fim') - ed['OS_IMG'] != os_len:
        sys.exit('a imagem do SO na ROM tem tamanho diferente do SO')
    for info in apps:
        for i, byte in enumerate(info['data']):
            if mem.get(info['src'] + i) != byte:
                sys.exit(f'byte {i} do aplicativo {info["name"]} difere na ROM')

    # A tabela de chamadas continua compatível com os programas já enviados pela UART.
    for nome, esp in (
        ('SYS_PUTC', 0x10), ('SYS_GETC', 0x13), ('SYS_PUTS', 0x16),
        ('SYS_PRINT_HEX', 0x19), ('SYS_PUTNL', 0x1C), ('SYS_PUTSPACE', 0x1F),
    ):
        real = 'tab_' + nome[4:].lower()
        if end(real) != esp or ed[nome] != esp:
            sys.exit(f'{nome} deveria estar em 0x{esp:04X}')

    bios_b = end('bios_fim') - ed['BIOS_CODE']
    boot_b = end('boot_fim') - ed['BOOT_CODE']
    print(f'BIOS        0x{ed["BIOS_CODE"]:04X}-0x{end("bios_fim") - 1:04X}  {bios_b:5d} bytes')
    print(f'bootloader  0x{ed["BOOT_CODE"]:04X}-0x{end("boot_fim") - 1:04X}  {boot_b:5d} bytes')
    for info in apps:
        print(f'app {info["name"]:8s}  0x{info["src"]:04X}-0x{info["src"] + info["len"] - 1:04X}  {info["len"]:5d} bytes')
    print(f'imagem SO   0x{ed["OS_IMG"]:04X}-0x{end("imagem_so_fim") - 1:04X}  {os_len:5d} bytes  (RAM 0x{os_ram:04X}; soma 0x{os_sum:02X})')
    print(f'ROM preenchida: {len(mem)} de 4096 bytes  ->  {a.rom_pkg}')
    if a.saida:
        os.makedirs(a.saida, exist_ok=True)
        open(os.path.join(a.saida, 'sistema.lst'), 'w', encoding='utf-8').write(lst)
        print('listagem em', os.path.join(a.saida, 'sistema.lst'))


if __name__ == '__main__':
    main()
