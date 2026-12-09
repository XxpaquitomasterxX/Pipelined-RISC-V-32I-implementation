"""Desensamblador RV32I pequeno, solo para rotular las figuras."""


def _sx(v, bits):
    return v - (1 << bits) if v >> (bits - 1) & 1 else v


def disasm(w, pc=None, short=False):
    if w is None:
        return None
    op = w & 0x7F
    rd = (w >> 7) & 31
    f3 = (w >> 12) & 7
    rs1 = (w >> 15) & 31
    rs2 = (w >> 20) & 31
    f7 = w >> 25
    ii = _sx(w >> 20, 12)
    si = _sx(((w >> 25) << 5) | ((w >> 7) & 31), 12)
    bi = _sx((((w >> 31) & 1) << 12) | (((w >> 7) & 1) << 11) | (((w >> 25) & 0x3F) << 5) | (((w >> 8) & 0xF) << 1), 13)
    ji = _sx((((w >> 31) & 1) << 20) | (((w >> 12) & 0xFF) << 12) | (((w >> 20) & 1) << 11) | (((w >> 21) & 0x3FF) << 1), 21)
    x = lambda r: 'x%d' % r
    m, ops = None, ''
    if w == 0x00000013:
        return 'nop'
    if op == 0x33:
        tbl = {(0, 0): 'add', (0x20, 0): 'sub', (0, 1): 'sll', (0, 2): 'slt', (0, 3): 'sltu', (0, 4): 'xor',
               (0, 5): 'srl', (0x20, 5): 'sra', (0, 6): 'or', (0, 7): 'and'}
        m = tbl.get((f7, f3))
        ops = '%s,%s,%s' % (x(rd), x(rs1), x(rs2))
    elif op == 0x13:
        if f3 == 1:
            m = 'slli' if f7 == 0 else None
            ops = '%s,%s,%d' % (x(rd), x(rs1), rs2)
        elif f3 == 5:
            m = {0: 'srli', 0x20: 'srai'}.get(f7)
            ops = '%s,%s,%d' % (x(rd), x(rs1), rs2)
        else:
            m = {0: 'addi', 2: 'slti', 3: 'sltiu', 4: 'xori', 6: 'ori', 7: 'andi'}[f3]
            ops = '%s,%s,%d' % (x(rd), x(rs1), ii)
    elif op == 0x03:
        m = {0: 'lb', 1: 'lh', 2: 'lw', 4: 'lbu', 5: 'lhu'}.get(f3)
        ops = '%s,%d(%s)' % (x(rd), ii, x(rs1))
    elif op == 0x23:
        m = {0: 'sb', 1: 'sh', 2: 'sw'}.get(f3)
        ops = '%s,%d(%s)' % (x(rs2), si, x(rs1))
    elif op == 0x63:
        m = {0: 'beq', 1: 'bne', 4: 'blt', 5: 'bge', 6: 'bltu', 7: 'bgeu'}.get(f3)
        ops = '%s,%s,%s' % (x(rs1), x(rs2), ('%X' % (pc + bi)) if pc is not None else str(bi))
    elif op == 0x6F:
        m = 'jal'
        ops = '%s,%s' % (x(rd), ('%X' % (pc + ji)) if pc is not None else str(ji))
    elif op == 0x67:
        m = 'jalr' if f3 == 0 else None
        ops = '%s,%d(%s)' % (x(rd), ii, x(rs1))
    elif op == 0x37:
        m = 'lui'
        ops = '%s,0x%X' % (x(rd), w >> 12)
    elif op == 0x17:
        m = 'auipc'
        ops = '%s,0x%X' % (x(rd), w >> 12)
    elif op == 0x0F:
        m = 'fence'
    elif op == 0x73:
        m = 'ecall' if w == 0x73 else ('ebreak' if w == 0x00100073 else 'system')
    if m is None:
        return 'inválida'
    if short or not ops:
        return m
    return m + '\n' + ops
