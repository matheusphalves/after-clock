#!/usr/bin/env python3
"""Gera o programa de bring-up da CPU no kit (sw/boot/bringup_cpu.asm e bringup_cpu_test.asm).

O programa é o autoteste da CPU (sw/selftest/selftest_v2.asm) adaptado + uma música tocada PELA CPU no buzzer + um
"piano" nas 4 teclas. As notas são geradas por software (laços de espera), então os parâmetros de cada nota são
CALCULADOS aqui a partir da frequência e do custo, em ciclos de clock, de cada instrução.

Uso:  gen_bringup_cpu.py            gera a versão COMPLETA (bringup_cpu.asm) e a de TESTE (bringup_cpu_test.asm)
A versão de teste toca só 5 notas curtas e usa pausas curtas, para dar tempo de simular o hardware completo.
"""
import os, sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
CLK = 50_000_000

# ---- custo em ciclos de clock (medido no VHDL; ver notes/isa-v2.md) do laço de espera "atraso"
CM_CYC = 11617      # uma volta do laço externo: 256 iterações de 45 ciclos + 97 de controle
CK_CYC = 45         # uma iteração do laço interno
A0 = {              # custo fixo de cada meio período, além do atraso (calibrado pela simulação)
    'melodia': 360,
    'piano1': 411, 'piano2': 445, 'piano3': 479, 'piano4': 513,   # inclui o teste do gesto de parada (+22)
    'falha': 360,
}
if os.environ.get('BRINGUP_A0'):                    # permite recalibrar sem editar o arquivo: "melodia=361,piano1=380,..."
    for par in os.environ['BRINGUP_A0'].split(','):
        k, v = par.split('=')
        A0[k] = int(v)

FREQ = {'C3': 130.81, 'C4': 261.63, 'D4': 293.66, 'E4': 329.63, 'F4': 349.23, 'G4': 392.00, 'C5': 523.25}


def half(nota):
    return round(CLK / (2 * FREQ[nota]))


def mk(h, a0):
    """meio período desejado (ciclos) -> (M, K) do laço de espera"""
    d = h - a0
    m = d // CM_CYC
    k = round((d - m * CM_CYC) / CK_CYC)
    while k >= 258:
        m += 1
        k -= 258
    assert 0 <= m <= 255 and 0 <= k <= 255, (h, m, k)
    return m, k


def real(m, k, a0):
    return a0 + CM_CYC * m + CK_CYC * k


def linha(flag, m, k, nt, comentario):
    return f'        DB {flag}, {m}, {k}, {nt & 0xFF}, {(nt >> 8) & 0xFF}      ; {comentario}'


def gerar(teste):
    unidade = 7_500_000                 # colcheia = 150 ms
    gap_cyc = 1_000_000                 # silêncio entre as notas = 20 ms
    if teste:
        gap_m, gap_k, flash_m, flash_rep = 1, 0, 3, 1
    else:
        gap_m, gap_k, flash_m, flash_rep = 86, 12, 255, 5
    a0m = A0['melodia']

    linhas = []
    if teste:
        for nome in ('E4', 'G4', 'D4', 'F4', 'C4'):
            m, k = mk(half(nome), a0m)
            linhas.append(linha(0, m, k, 5, f'{nome}  (versão de teste: 5 meios períodos)'))
    else:
        # refrão de "Jingle Bells" (domínio público), 8 compassos de 8 colcheias
        compassos = [
            [('E4', 2), ('E4', 2), ('E4', 4)],
            [('E4', 2), ('E4', 2), ('E4', 4)],
            [('E4', 2), ('G4', 2), ('C4', 3), ('D4', 1)],
            [('E4', 8)],
            [('F4', 2), ('F4', 2), ('F4', 3), ('F4', 1)],
            [('F4', 2), ('E4', 2), ('E4', 2), ('E4', 1), ('E4', 1)],
            [('E4', 2), ('D4', 2), ('D4', 2), ('E4', 2)],
            [('D4', 4), ('G4', 4)],
        ]
        for i, comp in enumerate(compassos, 1):
            assert sum(d for _, d in comp) == 8, i
            for nome, dur in comp:
                m, k = mk(half(nome), a0m)
                h = real(m, k, a0m)
                nt = max(2, round((dur * unidade - gap_cyc) / h))
                linhas.append(linha(0, m, k, nt, f'compasso {i}: {nome} ({dur} colcheias)'))
        m, k = mk(1_000_000, 140)
        nt = round(1.2 * CLK / real(m, k, 140))
        linhas.append(linha(1, m, k, nt, 'pausa de 1,2 s antes de recomeçar'))
    linhas.append('        DB 2, 0, 0, 0, 0                    ; fim da melodia')
    tabela = '\n'.join(linhas)

    pk = []
    for i, (nome, ch) in enumerate((('C4', 'piano1'), ('E4', 'piano2'), ('G4', 'piano3'), ('C5', 'piano4')), 1):
        m, k = mk(half(nome), A0[ch])
        pk.append((i, nome, m, k))
    fm, fk = mk(half('C3'), A0['falha'])

    eq_piano = '\n'.join(f'PK{i}_M     EQU {m}        ; tecla S{i}: {nome}\nPK{i}_K     EQU {k}' for i, nome, m, k in pk)

    return f'''
; ====================================================================================================================
; PARTE NOVA (gerada por sw/tools/gen_bringup_cpu.py): depois do autoteste, a CPU toca uma música pelo buzzer e vira um piano.
; GPIO_OUT[3:0] = LEDs, GPIO_OUT[7] = buzzer. O som é gerado por SOFTWARE: o bit 7 é invertido a cada meio período da nota.
; Variáveis na RAM (0x4200...). A CPU não lê o HL: a tabela de notas é percorrida com HL + INC HL.
; ====================================================================================================================
LEDS    EQU 0x4200      ; nibble baixo = LEDs que o programa quer acesos
BZ      EQU 0x4201      ; 0x80 = o buzzer soa neste meio período, 0 = mudo
TM      EQU 0x4202      ; atraso = TM voltas externas (cada uma ~11617 ciclos) ...
TK      EQU 0x4203      ; ... + TK iterações internas (45 ciclos cada)
NTL     EQU 0x4204      ; quantos meios períodos tocar (16 bits)
NTH     EQU 0x4205
RESTF   EQU 0x4206      ; 1 = esta linha da melodia é uma pausa
CM      EQU 0x4207
CI      EQU 0x4208
KEYS    EQU 0x4209
IDC     EQU 0x420A
IDL     EQU 0x420B      ; LED que corre quando nenhuma tecla está apertada
REP     EQU 0x420C

GAP_M   EQU {gap_m}          ; silêncio entre as notas
GAP_K   EQU {gap_k}
FLASH_M EQU {flash_m}         ; tempo em que todos os LEDs ficam acesos
FLASH_REP EQU {flash_rep}
{eq_piano}
FAIL_M  EQU {fm}        ; falha: tom grave (C3)
FAIL_K  EQU {fk}
PI_M    EQU 4           ; espera de cada volta ociosa do piano (~0,9 ms)

        ORG 0x0500
success:                ; o autoteste passou: LEDs todos acesos, música, LEDs todos acesos de novo, piano
        LDI A,0x0F
        STA LEDS
        CALL flash
        LDI A,0
        STA LEDS
        LDI HL,notas
        CALL melodia
        LDI A,0x0F
        STA LEDS
        CALL flash
        JMP piano

; fail_handler: algum teste do autoteste falhou. Os LEDs mostram o número do último teste que PASSOU e o buzzer faz um zumbido grave.
fail_handler:
        LDA GPIO_OUT
        LDI B,0x0F
        AND
        STA LEDS
        LDI A,0
        STA RESTF
        STA BZ
fh_loop:
        LDI A,FAIL_M
        STA TM
        LDI A,FAIL_K
        STA TK
        LDI A,0xFF
        STA NTL
        STA NTH
        CALL tone
        JMP fh_loop

; flash: LEDs = LEDS, buzzer mudo, por FLASH_REP * ~(FLASH_M voltas)
flash:  LDI A,0
        STA BZ
        LDA LEDS
        STA GPIO_OUT
        LDI A,FLASH_REP
        STA REP
fl_1:   LDI A,FLASH_M
        STA TM
        LDI A,0
        STA TK
        CALL atraso
        LDA REP
        LDI B,1
        SUB
        STA REP
        JNZ fl_1
        RET

; atraso: espera TM*(256 iterações) + TK iterações do laço interno. Altera A, B, CM, CI.
atraso: LDA TM
        STA CM
at_m:   LDA CM
        LDI B,0
        CMP
        JZ at_k
        LDI A,0
        STA CI
at_i:   LDA CI
        LDI B,1
        SUB
        STA CI
        JNZ at_i
        LDA CM
        LDI B,1
        SUB
        STA CM
        JMP at_m
at_k:   LDA TK
        LDI B,0
        CMP
        JZ at_fim
        STA CI
at_j:   LDA CI
        LDI B,1
        SUB
        STA CI
        JNZ at_j
at_fim: RET

; tone: NT meios períodos de (TM,TK). A cada um inverte o bit do buzzer (se RESTF = 1, fica mudo). Altera A, B.
tone:   LDA RESTF
        LDI B,0
        CMP
        JNZ t_rest
        LDA BZ
        LDI B,0x80
        XOR
        STA BZ
        JMP t_out
t_rest: LDI A,0
        STA BZ
t_out:  LDA BZ
        LDB LEDS
        OR
        STA GPIO_OUT
        CALL atraso
        LDA NTL
        LDI B,1
        SUB
        STA NTL
        JC t_nb
        LDA NTH
        LDI B,1
        SUB
        STA NTH
t_nb:   LDA NTL
        LDB NTH
        OR
        JNZ tone
        RET

; gap: silêncio curto entre as notas
gap:    LDI A,0
        STA BZ
        LDA LEDS
        STA GPIO_OUT
        LDI A,GAP_M
        STA TM
        LDI A,GAP_K
        STA TK
        CALL atraso
        RET

; melodia: HL aponta para a tabela (5 bytes por linha: flag, M, K, NTL, NTH; flag 0 = nota, 1 = pausa, 2 = fim)
melodia:
m_prox: LDA (HL)
        STA RESTF
        LDI B,2
        CMP
        JZ m_fim
        INC HL
        LDA (HL)
        STA TM
        INC HL
        LDA (HL)
        STA TK
        INC HL
        LDA (HL)
        STA NTL
        INC HL
        LDA (HL)
        STA NTH
        INC HL
        LDA RESTF
        LDI B,0
        CMP
        JNZ m_play
        LDA LEDS                ; os LEDs contam as notas em binário
        LDI B,1
        ADD
        LDI B,0x0F
        AND
        STA LEDS
m_play: CALL tone
        LDA RESTF
        LDI B,0
        CMP
        JNZ m_prox
        CALL gap
        JMP m_prox
m_fim:  RET

; piano: S1..S4 tocam C4, E4, G4, C5 enquanto apertadas; os LEDs espelham as teclas; sem tecla, um LED corre devagar.
; S1 + S4 apertadas juntas executam HLT (para a CPU e acende o LED de HALT do painel).
piano:  LDI A,1
        STA IDL
        LDI A,0
        STA IDC
p_ler:  LDA GPIO_IN
        LDI B,0x0F
        AND
        STA KEYS
        LDI B,9                 ; S1 + S4 juntas: PARA a CPU (acende o LED de HALT do painel); o RESET reinicia
        CMP
        JNZ p_nstop
        LDI A,0
        STA GPIO_OUT
        HLT
p_nstop: LDA KEYS
        LDI B,0
        CMP
        JZ p_idle
        LDA KEYS
        STA LEDS
        LDI B,1
        AND
        JNZ p_k1
        LDA KEYS
        LDI B,2
        AND
        JNZ p_k2
        LDA KEYS
        LDI B,4
        AND
        JNZ p_k3
        LDI A,PK4_M
        STA TM
        LDI A,PK4_K
        STA TK
        JMP p_tom
p_k1:   LDI A,PK1_M
        STA TM
        LDI A,PK1_K
        STA TK
        JMP p_tom
p_k2:   LDI A,PK2_M
        STA TM
        LDI A,PK2_K
        STA TK
        JMP p_tom
p_k3:   LDI A,PK3_M
        STA TM
        LDI A,PK3_K
        STA TK
p_tom:  LDA BZ
        LDI B,0x80
        XOR
        STA BZ
        LDB LEDS
        OR
        STA GPIO_OUT
        CALL atraso
        JMP p_ler
p_idle: LDI A,0
        STA BZ
        LDA IDL
        STA GPIO_OUT
        LDI A,PI_M
        STA TM
        LDI A,0
        STA TK
        CALL atraso
        LDA IDC
        LDI B,1
        ADD
        STA IDC
        JNZ p_ler
        LDA IDL
        SHL
        STA IDL
        LDI B,0x10
        AND
        JZ p_ler
        LDI A,1
        STA IDL
        JMP p_ler

; tabela da melodia
notas:
{tabela}
'''


def transformar(fonte):
    s = fonte
    def troca(a, b):
        nonlocal s
        assert s.count(a) == 1, a[:60]
        s = s.replace(a, b)
    troca('        LDA GPIO_IN\n        LDI B,0x25\n        CMP\n        JNZ fail\n',
          '        ; (a checagem de GPIO_IN = 0x25 foi retirada: a placa só tem 4 teclas)\n')
    troca("""; ---- fim: envia 'J' pela UART (espera TX_READY) e sinaliza sucesso
wait_tx: LDA UART_STAT
        LDI B,2
        AND
        JZ wait_tx
        LDI A,'J'
        STA UART_DATA
        LDI A,0xA5
        STA GPIO_OUT
        HLT
fail:   HLT
""", """; ---- fim do autoteste: tudo passou -> música e piano; qualquer falha cai em fail_handler
        JMP success
fail:   JMP fail_handler
""")
    cab = ('; Bring-up da CPU no kit RZ-EasyFPGA A2.2: AUTOTESTE (adaptado de sw/selftest/selftest_v2.asm) + MÚSICA + PIANO.\n'
           '; GERADO por sw/tools/gen_bringup_cpu.py. NÃO edite à mão: mude o gerador.\n'
           '; Montar: python3 sw/tools/asm.py sw/boot/bringup_cpu.asm --rom-pkg hw/kit/rom_image_pkg.vhd\n;\n')
    return cab + s


if __name__ == '__main__':
    fonte = open(os.path.join(ROOT, 'sw', 'selftest', 'selftest_v2.asm'), encoding='utf-8').read()
    base = transformar(fonte)
    for teste, nome in ((False, 'bringup_cpu.asm'), (True, 'bringup_cpu_test.asm')):
        txt = base + gerar(teste)
        if teste:
            txt = txt.replace('GERADO por sw/tools/gen_bringup_cpu.py.', 'VERSÃO DE TESTE (notas curtas, para simular). GERADO por sw/tools/gen_bringup_cpu.py.', 1)
        dest = os.path.join(ROOT, 'sw', 'boot', nome)
        open(dest, 'w', encoding='utf-8').write(txt)
        print('gerado', os.path.relpath(dest, ROOT))
