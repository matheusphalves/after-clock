#!/usr/bin/env python3
"""Testes do montador. Rode com:  python3 -m unittest sw/tools/test_asm.py"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import asm  # noqa: E402


def code(src):
    image, symbols, _ = asm.assemble(src)
    return image, symbols


class TestAsm(unittest.TestCase):
    def test_todas_as_instrucoes(self):
        src = """
        NOP
        HLT
        LDA (HL)
        STA (HL)
        LDB (HL)
        INC HL
        DEC HL
        PUSH A
        POP A
        RET
        MOV B,A
        ADD
        SUB
        CMP
        AND
        OR
        XOR
        NOT
        SHL
        SHR
        LDI A,5
        LDI B,0xFF
        LDA 0x4000
        STA 0x4001
        LDB 0x4002
        LDI HL,0x8000
        LDI SP,0x6000
        JMP 0x0123
        JZ 0x0123
        JNZ 0x0123
        JC 0x0123
        JN 0x0123
        CALL 0x0123
        """
        image, _ = code(src)
        expected = [0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0A,
                    0x20, 0x21, 0x22, 0x23, 0x24, 0x25, 0x26, 0x27, 0x28,
                    0x40, 5, 0x41, 0xFF,
                    0x80, 0x00, 0x40, 0x81, 0x01, 0x40, 0x82, 0x02, 0x40,
                    0x83, 0x00, 0x80, 0x84, 0x00, 0x60,
                    0x90, 0x23, 0x01, 0x91, 0x23, 0x01, 0x92, 0x23, 0x01,
                    0x93, 0x23, 0x01, 0x94, 0x23, 0x01, 0x98, 0x23, 0x01]
        got = [image[a] for a in range(len(expected))]
        self.assertEqual(got, expected)
        self.assertEqual(len(image), len(expected))

    def test_comprimento_pelo_opcode(self):
        # opcode[7:6] = 00 -> 1 byte, 01 -> 2 bytes, 10 -> 3 bytes (regra usada pela CU)
        for key, op in asm.ONE.items():
            self.assertEqual(op >> 6, 0, key)
        for key, op in asm.TWO.items():
            self.assertEqual(op >> 6, 1, key)
        for key, op in asm.THREE.items():
            self.assertEqual(op >> 6, 2, key)

    def test_rotulos_org_e_equ(self):
        src = """
        UART EQU 0xF000
                ORG 0x0100
        inicio: LDI A,'K'
                STA UART
                JMP fim
                ORG 0x0300
        fim:    HLT
        """
        image, sym = code(src)
        self.assertEqual(sym['INICIO'], 0x0100)
        self.assertEqual(sym['FIM'], 0x0300)
        self.assertEqual([image[0x100], image[0x101]], [0x40, ord('K')])
        self.assertEqual([image[0x102], image[0x103], image[0x104]], [0x81, 0x00, 0xF0])
        self.assertEqual([image[0x105], image[0x106], image[0x107]], [0x90, 0x00, 0x03])
        self.assertEqual(image[0x300], 0x01)

    def test_dados_e_expressoes(self):
        src = """
        BASE EQU 0x4000
                DB 1, 'A', "oi", 0x0D
                DW BASE+2, 0x1234
                DS 3
                LDI A,<BASE+0x1FF
                LDI B,>BASE+0x1FF
                LDI A,-1
        """
        image, _ = code(src)
        self.assertEqual([image[a] for a in range(5)], [1, 65, ord('o'), ord('i'), 0x0D])
        self.assertEqual([image[5], image[6], image[7], image[8]], [0x02, 0x40, 0x34, 0x12])
        self.assertEqual([image[a] for a in (9, 10, 11)], [0, 0, 0])
        self.assertEqual(image[13], (0x41FF) & 0xFF)
        self.assertEqual(image[15], 0x41)
        self.assertEqual(image[17], 0xFF)

    def test_comentarios_e_apostrofo(self):
        image, _ = code("LDI A,';' ; comentario com ' apostrofo\nNOP ; fim")
        self.assertEqual([image[0], image[1], image[2]], [0x40, ord(';'), 0x00])

    def test_rotulo_na_mesma_linha_e_sozinho(self):
        image, sym = code("a:\nb: NOP\nJMP a")
        self.assertEqual(sym['A'], 0)
        self.assertEqual(sym['B'], 0)
        self.assertEqual([image[1], image[2], image[3]], [0x90, 0x00, 0x00])

    def test_erros(self):
        for bad in ["FOO", "LDI C,1", "LDI A", "ADD 3", "JMP", "JMP nada", "LDI A,300",
                    "x: NOP\nx: NOP", "ORG 0x10\nNOP\nORG 0x10\nNOP", "PUSH B", "LDA (BC)"]:
            with self.assertRaises(asm.AsmError, msg=bad):
                asm.assemble(bad)

    def test_pacote_rom_e_hex(self):
        image, _ = code("NOP\nHLT\nORG 0x4000\nDB 0xAA")
        pkg = asm.rom_package(image)
        self.assertIn('0 => x"00"', pkg)
        self.assertIn('1 => x"01"', pkg)
        self.assertIn('others => x"00"', pkg)
        self.assertNotIn('16384', pkg)          # 0x4000 não é ROM
        hx = asm.intel_hex(image)
        self.assertTrue(hx.strip().endswith(':00000001FF'))
        lines = hx.strip().splitlines()
        for ln in lines:                        # soma de verificação de cada registro
            raw = bytes.fromhex(ln[1:])
            self.assertEqual(sum(raw) & 0xFF, 0, ln)


if __name__ == '__main__':
    unittest.main()
