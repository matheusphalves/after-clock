#!/usr/bin/env python3
"""Carrega e executa um programa no After Clock pela UART real.

O monitor tem uma UART de recepção de um byte. Por isso este programa envia cada
caractere com uma pequena pausa e espera o prompt do monitor antes da próxima linha.

Exemplos:
  python3 sw/tools/send_uart.py sw/examples/ola_so.asm --run
  python3 sw/tools/send_uart.py sw/examples/snake.asm --run --interactive

No modo interativo, o teclado do terminal é encaminhado para a FPGA. Use W/A/S/D
para o Snake, Q para sair do jogo e Ctrl-C para encerrar o encaminhamento.
"""
import argparse
import os
import select
import subprocess
import sys
import tempfile
import termios
import time
import tty

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
ASM = os.path.join(ROOT, "sw", "tools", "asm.py")


def ler_intel_hex(path):
    mem = {}
    for numero, texto in enumerate(open(path, encoding="ascii"), 1):
        texto = texto.strip()
        if not texto:
            continue
        if not texto.startswith(":"):
            raise RuntimeError(f"{path}:{numero}: linha sem ':'")
        b = bytes.fromhex(texto[1:])
        if sum(b) & 0xFF:
            raise RuntimeError(f"{path}:{numero}: checksum Intel HEX inválido")
        tamanho = b[0]
        endereco = (b[1] << 8) | b[2]
        tipo = b[3]
        if tipo == 1:
            break
        if tipo != 0:
            raise RuntimeError(f"{path}:{numero}: tipo Intel HEX {tipo} não suportado")
        for i in range(tamanho):
            mem[endereco + i] = b[4 + i]
    if not mem:
        raise RuntimeError("o arquivo não contém dados")
    return mem


def preparar_programa(source):
    with tempfile.TemporaryDirectory() as tmp:
        hex_path = os.path.join(tmp, "programa.hex")
        r = subprocess.run(
            [sys.executable, ASM, source, "--hex", hex_path],
            cwd=ROOT,
            text=True,
            capture_output=True,
        )
        if r.returncode:
            raise RuntimeError("erro ao montar:\n" + r.stdout + r.stderr)
        mem = ler_intel_hex(hex_path)
    base = min(mem)
    fim = max(mem)
    dados = [mem.get(endereco, 0) for endereco in range(base, fim + 1)]
    linhas = [
        " ".join(f"{b:02X}" for b in dados[i : i + 16])
        for i in range(0, len(dados), 16)
    ]
    checksum = sum(dados) & 0xFF
    return base, len(dados), linhas, checksum


def configurar(fd, baud):
    tty.setraw(fd)
    attrs = termios.tcgetattr(fd)
    velocidade = getattr(termios, f"B{baud}")
    attrs[4] = velocidade
    attrs[5] = velocidade
    attrs[2] |= termios.CLOCAL | termios.CREAD
    attrs[6][termios.VMIN] = 0
    attrs[6][termios.VTIME] = 1
    termios.tcsetattr(fd, termios.TCSANOW, attrs)


def mostrar(data, log):
    if not data:
        return
    sys.stdout.buffer.write(data)
    sys.stdout.buffer.flush()
    if log:
        log.write(data)
        log.flush()


def enviar(fd, data, pausa):
    for byte in data:
        os.write(fd, bytes((byte,)))
        time.sleep(pausa)


def enviar_linha(fd, texto, pausa):
    enviar(fd, texto.encode("ascii"), pausa)
    enviar(fd, b"\r", pausa)


def esperar(fd, token, timeout, log):
    acumulado = bytearray()
    limite = time.monotonic() + timeout
    while time.monotonic() < limite:
        disponivel, _, _ = select.select([fd], [], [], 0.1)
        if not disponivel:
            continue
        data = os.read(fd, 4096)
        acumulado += data
        mostrar(data, log)
        if token in acumulado:
            return bytes(acumulado)
    trecho = bytes(acumulado[-300:]).decode("ascii", "replace")
    raise RuntimeError(f"timeout esperando {token!r}; saída recente:\n{trecho}")


def interativo(fd, log, pausa):
    """Encaminha a saída serial e as teclas do terminal até o monitor voltar ao prompt."""
    entrada = sys.stdin.fileno()
    antigo = termios.tcgetattr(entrada)
    tty.setraw(entrada)
    final = bytearray()
    try:
        while True:
            prontos, _, _ = select.select([fd, entrada], [], [], 0.1)
            if fd in prontos:
                data = os.read(fd, 4096)
                mostrar(data, log)
                final = (final + data)[-8:]
                if b"> " in final:
                    break
            if entrada in prontos:
                data = os.read(entrada, 32)
                if b"\x03" in data:
                    break
                enviar(fd, data, pausa)
    finally:
        termios.tcsetattr(entrada, termios.TCSANOW, antigo)


def reproduzir_chaves(fd, log, chaves, inicio, intervalo, timeout, pausa):
    """Envia uma sequência de teclas enquanto mostra a tela do programa."""
    indice = 0
    proxima = time.monotonic() + inicio
    limite = time.monotonic() + timeout
    final = bytearray()
    while time.monotonic() < limite:
        agora = time.monotonic()
        prontos, _, _ = select.select([fd], [], [], 0.02)
        if fd in prontos:
            data = os.read(fd, 4096)
            mostrar(data, log)
            final = (final + data)[-16:]
            if indice >= len(chaves) and b"> " in final:
                return
        if indice < len(chaves) and agora >= proxima:
            tecla = chaves[indice]
            indice += 1
            if tecla != ".":
                enviar(fd, tecla.encode("ascii"), pausa)
            proxima = agora + intervalo
    raise RuntimeError("timeout aguardando o fim do programa ou o prompt do monitor")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("source", help="programa Assembly, normalmente ORG 0x4000")
    parser.add_argument("--port", default="/dev/ttyUSB0")
    parser.add_argument("--baud", type=int, default=9600)
    parser.add_argument("--run", action="store_true", help="enviar G depois da carga")
    parser.add_argument("--interactive", action="store_true", help="encaminhar teclado e tela depois de G")
    parser.add_argument("--keys", help="sequência automática; '.' significa não enviar tecla")
    parser.add_argument("--key-start", type=float, default=1.0, help="segundos antes da primeira tecla (padrão: 1)")
    parser.add_argument("--key-gap", type=float, default=0.25, help="segundos entre teclas automáticas (padrão: 0,25)")
    parser.add_argument("--char-delay", type=float, default=0.005, help="pausa entre bytes (padrão: 5 ms)")
    parser.add_argument("--timeout", type=float, default=15.0)
    parser.add_argument("--log", help="salvar a saída UART neste arquivo")
    args = parser.parse_args()
    if args.interactive and args.keys:
        parser.error("use --interactive ou --keys, não os dois")
    if (args.interactive or args.keys) and not args.run:
        parser.error("--interactive/--keys exige --run")

    source = os.path.abspath(args.source)
    base, tamanho, linhas, checksum = preparar_programa(source)
    print(f"Montado: {source}", file=sys.stderr)
    print(f"Carga:  {tamanho} bytes em 0x{base:04X}; checksum .{checksum:02X}", file=sys.stderr)

    log = open(args.log, "wb") if args.log else None
    fd = os.open(args.port, os.O_RDWR | os.O_NOCTTY)
    try:
        configurar(fd, args.baud)
        # CR sincroniza tanto com um prompt já existente quanto com um SO recém-resetado.
        enviar(fd, b"\r", args.char_delay)
        esperar(fd, b"> ", args.timeout, log)

        enviar_linha(fd, f"L {base:04X}", args.char_delay)
        esperar(fd, b": ", args.timeout, log)
        for linha in linhas:
            enviar_linha(fd, linha, args.char_delay)
            esperar(fd, b": ", args.timeout, log)
        enviar_linha(fd, f".{checksum:02X}", args.char_delay)
        esperar(fd, b"> ", args.timeout, log)

        if args.run:
            enviar_linha(fd, f"G {base:04X}", args.char_delay)
            if args.interactive:
                interativo(fd, log, args.char_delay)
            elif args.keys:
                reproduzir_chaves(
                    fd, log, args.keys, args.key_start, args.key_gap,
                    max(args.timeout, args.key_start + len(args.keys) * args.key_gap + 5),
                    args.char_delay,
                )
            else:
                esperar(fd, b"> ", args.timeout, log)
    finally:
        os.close(fd)
        if log:
            log.close()


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError) as e:
        print(f"ERRO: {e}", file=sys.stderr)
        sys.exit(1)
