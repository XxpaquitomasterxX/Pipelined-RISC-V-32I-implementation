"""Figuras del nucleo riscv_mcu_top: ventanas por escenario y filas del pipeline."""
from vcd import to_int
from waves import Sig, Derived, plot
from disasm import disasm

TB = 'riscv_mcu_top_tb'
D = TB + '.dut_riscv_mcu_top'

# Orden de llamadas a run_prog() en riscv_mcu_top_tb (run_id = 1, 2, ...)
RUNS = ['HZ-01', 'HZ-02', 'HZ-03', 'HZ-04', 'HZ-05', 'HZ-06', 'HZ-07', 'HZ-08', 'HZ-09', 'HZ-10',
        'HZ-11', 'HZ-12', 'FW-01', 'FW-02', 'FW-03', 'FW-04', 'FW-05', 'FW-06', 'FW-07', 'FW-08',
        'FW-09', 'BP-01', 'BP-02', 'BP-03', 'BP-04', 'BP-05', 'BP-07J', 'MIXED']


def run_info(v):
    """Para cada escenario: liberacion del reset (ns), ciclo del halt en EXE, mapa pc->instr."""
    info = {}
    ids = v.series(TB + '.run_id')
    for t, val in ids:
        k = to_int(val)
        if not k or k > len(RUNS):
            continue
        fall = [x for x in v.times_where(TB + '.rst_n', lambda s: s == '0', t) if x > t][0]
        rel = [x for x in v.times_where(TB + '.rst_n', lambda s: s == '1', fall) if x > fall][0]
        # reset se libera en un flanco de bajada; el ciclo 1 empieza en el flanco de subida anterior
        org = rel / 1000 - 5
        halt_pc = to_int(v.value_at(TB + '.halt_pc', rel))
        t_halt = None
        for te, ve in v.window(D + '.u_exe.o_exe_redirect', rel, rel + 20000 * 1000):
            if ve == '1' and to_int(v.value_at(D + '.u_id_ex.o_pc', te)) == halt_pc:
                t_halt = te / 1000
                break
        cyc_halt = int((t_halt - org) // 10) + 1
        pcmap = {}
        t_end = t_halt * 1000 + 50000
        for tt, _ in v.window(D + '.pc_if', rel - 10000, t_end) + v.window(D + '.instr_if', rel - 10000, t_end):
            p = to_int(v.value_at(D + '.pc_if', tt))
            w = to_int(v.value_at(D + '.instr_if', tt))
            if p is not None and w is not None:
                pcmap[p] = w
        info[RUNS[k - 1]] = dict(org=org, rel=rel / 1000, halt_pc=halt_pc, cyc_halt=cyc_halt, pcmap=pcmap)
    return info


def rows_for(ri):
    pcmap = ri['pcmap']

    def ins_at(vals, key_pc):
        p = vals[key_pc]
        if p is None:
            return 'X'
        return disasm(pcmap.get(p, 0x13), p)

    def f_if(vals):
        return disasm(vals[D + '.instr_if'], vals[D + '.pc_if'])

    def f_id(vals):
        if vals[D + '.instr_id'] == 0x13 and vals[D + '.pc_id'] == 0:
            return 'nop\n(vaciado)'
        return disasm(vals[D + '.instr_id'], vals[D + '.pc_id'])

    def f_ex(vals):
        if vals[D + '.pc_ex'] == 0 and not vals[D + '.reg_write_ex'] and not vals[D + '.mem_write_ex'] \
                and not vals[D + '.jal_ex'] and not vals[D + '.jalr_ex']:
            return 'burbuja'
        if vals[D + '.pc_ex'] == 0 and vals[D + '.rd_ex'] == 0 and vals[D + '.reg_write_ex'] \
                and not vals[D + '.jal_ex'] and not vals[D + '.jalr_ex']:
            return 'nop'
        return ins_at(vals, D + '.pc_ex')

    def f_wb(vals):
        if vals[D + '.reg_write_wb'] and vals[D + '.rd_wb']:
            return 'x%d←%X' % (vals[D + '.rd_wb'], vals[D + '.wb_data'])
        return None

    def f_mw(vals):
        if vals[D + '.mem_write_mem']:
            return '[%X]←%X' % (vals[D + '.alu_result_mem'] & 0xFFF, vals[D + '.store_data_mem'])
        return None

    def f_pred(vals):
        if vals[D + '.pred_taken_if']:
            return '→%X' % vals[D + '.pred_target_if']
        return None

    return [
        Sig(D + '.i_clk', 'clk', role='in'),
        Sig(D + '.pc_if', 'PC (IF)', fmt='hex'),
        Derived('predicción BPU', [D + '.pred_taken_if', D + '.pred_target_if'], f_pred),
        Derived('IF', [D + '.instr_if', D + '.pc_if'], f_if, h=1.5),
        Derived('ID', [D + '.instr_id', D + '.pc_id'], f_id, h=1.5),
        Derived('EXE', [D + '.pc_ex', D + '.rd_ex', D + '.reg_write_ex', D + '.mem_write_ex', D + '.jal_ex', D + '.jalr_ex'], f_ex, h=1.5),
        Derived('MEM: escritura', [D + '.mem_write_mem', D + '.alu_result_mem', D + '.store_data_mem'], f_mw),
        Derived('WB: escritura', [D + '.reg_write_wb', D + '.rd_wb', D + '.wb_data'], f_wb),
        Sig(D + '.stall', 'stall (HDU)', role='int'),
        Sig(D + '.if_id_clr', 'if_id_clr', role='int'),
        Sig(D + '.id_ex_clr', 'id_ex_clr', role='int'),
        Sig(D + '.fwd_a', 'fwd_a', fmt='bin', role='int'),
        Sig(D + '.fwd_b', 'fwd_b', fmt='bin', role='int'),
        Sig(D + '.fwd_br_a', 'fwd_br_a', role='int'),
        Sig(D + '.fwd_br_b', 'fwd_br_b', role='int'),
        Sig(D + '.id_redirect', 'id_redirect', role='int'),
        Sig(D + '.exe_redirect', 'exe_redirect', role='int'),
        Sig(D + '.bp_update', 'bp_update', role='int'),
    ]


def core_fig(v, ri, c0, c1, out):
    """Dibuja los ciclos c0..c1 (inclusive) del escenario."""
    org = ri['org']
    t0 = org + (c0 - 1) * 10
    t1 = org + c1 * 10
    return plot(v, rows_for(ri), t0, t1, out, clk=D + '.i_clk', xunit='cycle', cycle_origin_ns=org,
                row_h=0.215, fontsize=6.0)
