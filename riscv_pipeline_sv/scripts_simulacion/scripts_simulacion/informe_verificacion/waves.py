"""Dibujo de formas de onda a partir de un VCD (matplotlib).

Senales de 1 bit: linea alto/bajo. Buses: cajas hexagonales con su valor.
X (desconocido) en rojo; Z (alta impedancia) como linea media discontinua.
"""
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon, Rectangle
from vcd import to_int

C_IN = '#3d3d3d'      # estimulo del testbench
C_OUT = '#1f4e8c'     # salida del modulo bajo prueba
C_INT = '#2e7d6b'     # senal interna del DUT
C_X = '#c0392b'
C_GRID = '#c8c8c8'
C_MARK = '#d68910'
FONT = 'DejaVu Sans'
plt.rcParams['font.family'] = FONT


class Sig:
    def __init__(self, name, label=None, fmt='hex', role='out', w=None, h=1.0):
        self.name, self.label, self.fmt, self.role, self.w = name, label or name.split('.')[-1], fmt, role, w
        self.h = h


class Derived:
    """Fila calculada a partir de varias senales: fn(dict nombre->int|None) -> str|None."""
    def __init__(self, label, inputs, fn, role='int', h=1.0):
        self.label, self.inputs, self.fn, self.role, self.h = label, inputs, fn, role, h
        self.fmt = 'str'


def fmt_value(v, fmt, width):
    if v is None:
        return None
    if isinstance(v, str) and fmt == 'str':
        return v
    if any(c in 'xz' for c in v):
        if all(c == 'z' for c in v):
            return 'Z'
        return 'X'
    n = int(v, 2)
    if callable(fmt):
        return fmt(n)
    if fmt == 'hex':
        return format(n, 'X')
    if fmt == 'hex8':
        return format(n, '08X')
    if fmt == 'dec':
        return str(n)
    if fmt == 'sdec':
        return str(n - (1 << width) if n >> (width - 1) else n)
    if fmt == 'bin':
        return format(n, '0%db' % width)
    return str(n)


def _combined(vcd, d, t0, t1):
    times = set([t0])
    for n in d.inputs:
        times.update(t for t, _ in vcd.window(n, t0, t1))
    out = []
    for t in sorted(times):
        vals = {n: to_int(vcd.value_at(n, t)) for n in d.inputs}
        s = d.fn(vals)
        if not out or out[-1][1] != s:
            out.append((t, s))
    return out


def plot(vcd, rows, t0_ns, t1_ns, out, clk='clk', marks=None, xunit='ns',
         cycle_origin_ns=None, period_ns=10, row_h=0.30, width_in=7.0, label_in=1.55,
         fontsize=6.6, title=None, edges=True):
    """rows: lista de Sig / Derived / None (separador).
    marks: lista de (t_ns, etiqueta) -> lineas verticales de comprobacion."""
    t0, t1 = int(t0_ns * 1000), int(t1_ns * 1000)
    ys, n = [], 0.0
    for r in rows:
        ys.append(n)
        n += (r.h if r is not None else 0.5)
    top_pad = 0.30 if marks else 0.12
    h = n * row_h + top_pad + 0.38
    fig = plt.figure(figsize=(width_in, h), dpi=170)
    ax = fig.add_axes([label_in / width_in, 0.38 / h, 1 - (label_in + 0.08) / width_in, (n * row_h) / h])
    ax.set_xlim(t0_ns, t1_ns)
    ax.set_ylim(0, n)
    ax.invert_yaxis()
    for s in ax.spines.values():
        s.set_visible(False)
    ax.set_yticks([])
    pt_per_ns = (width_in - label_in - 0.08) * 72 / (t1_ns - t0_ns)

    # flancos de subida del reloj
    if edges and clk:
        for e in vcd.rising_edges(clk, t0, t1):
            ax.axvline(e / 1000, color=C_GRID, lw=0.5, zorder=0)
    # marcas de comprobacion
    if marks:
        last_x = -1e9
        for k, (tm, lab) in enumerate(marks):
            if not (t0_ns <= tm <= t1_ns):
                continue
            ax.axvline(tm, color=C_MARK, lw=0.6, ls=(0, (2, 2)), zorder=1)
            x_pt = tm * pt_per_ns
            if x_pt - last_x >= fontsize * 0.62 * len(lab) + 2:
                ax.text(tm, -0.12, lab, ha='center', va='bottom', fontsize=fontsize - 1,
                        color=C_MARK, fontweight='bold', clip_on=False)
                last_x = x_pt

    for i, r in enumerate(rows):
        if r is None:
            continue
        y = ys[i]
        rh = r.h
        color = {'in': C_IN, 'out': C_OUT, 'int': C_INT}[r.role]
        ax.text(t0_ns - (t1_ns - t0_ns) * 0.012, y + rh / 2, r.label, ha='right', va='center',
                fontsize=fontsize, color=color, clip_on=False)
        ax.axhline(y + rh, color='#eeeeee', lw=0.4, zorder=0)
        if isinstance(r, Derived):
            ch, w = _combined(vcd, r, t0, t1), 0
        else:
            ch = vcd.window(r.name, t0, t1)
            w = r.w or vcd.width(r.name)
        segs = [(ch[k][0] / 1000, (ch[k + 1][0] if k + 1 < len(ch) else t1) / 1000, ch[k][1])
                for k in range(len(ch))]
        lo, hi = y + rh - 0.22, y + 0.22
        mid = y + rh / 2
        if w == 1 and r.fmt not in ('str',) and not callable(r.fmt):
            prev_y = None
            for a, b, v in segs:
                if v in ('x',):
                    ax.add_patch(Rectangle((a, hi), b - a, lo - hi, color=C_X, alpha=0.35, lw=0))
                    prev_y = None
                    continue
                if v == 'z':
                    ax.plot([a, b], [mid] * 2, color=color, lw=0.9, ls='--')
                    prev_y = mid
                    continue
                yy = hi if v == '1' else lo
                if prev_y is not None and prev_y != yy:
                    ax.plot([a, a], [prev_y, yy], color=color, lw=0.9)
                ax.plot([a, b], [yy, yy], color=color, lw=0.9)
                prev_y = yy
        else:
            for a, b, v in segs:
                txt = fmt_value(v, r.fmt, w) if not isinstance(r, Derived) else v
                if txt is None:
                    ax.plot([a, b], [mid] * 2, color='#9a9a9a', lw=0.7)
                    continue
                if txt == 'Z':
                    ax.plot([a, b], [mid] * 2, color=color, lw=0.9, ls='--')
                    ax.text((a + b) / 2, mid - 0.08, 'Z', ha='center', va='bottom', fontsize=fontsize - 1, color=color)
                    continue
                d = min((b - a) * 0.25, 0.35 * (t1_ns - t0_ns) / 100)
                poly = [(a, mid), (a + d, hi), (b - d, hi), (b, mid), (b - d, lo), (a + d, lo)]
                fc = '#f6d5d1' if txt == 'X' else '#ffffff'
                ax.add_patch(Polygon(poly, closed=True, fc=fc, ec=color, lw=0.8))
                box_pt = (b - a) * pt_per_ns
                fs = fontsize
                L = max(len(t) for t in txt.split('\n'))
                need = L * fs * 0.60
                if need > box_pt - 2:
                    fs = max(4.4, (box_pt - 2) / (L * 0.60))
                    need = L * fs * 0.60
                if need <= box_pt - 1:
                    ax.text((a + b) / 2, mid, txt, ha='center', va='center', fontsize=fs, linespacing=0.95,
                            color=C_X if txt == 'X' else '#111111')
    # eje x
    if xunit == 'cycle':
        org = cycle_origin_ns
        ks = range(int((t0_ns - org) // period_ns), int((t1_ns - org) // period_ns) + 1)
        ticks, labels = [], []
        for k in ks:
            c = org + k * period_ns + period_ns / 2
            if t0_ns <= c <= t1_ns:
                ticks.append(c)
                labels.append(str(k + 1))
        ax.set_xticks(ticks)
        ax.set_xticklabels(labels, fontsize=fontsize - 0.6)
        ax.set_xlabel('ciclo (1 = primer ciclo tras liberar el reset)', fontsize=fontsize, labelpad=2)
    else:
        ax.tick_params(axis='x', labelsize=fontsize - 0.6, length=2, pad=1)
        ax.set_xlabel('tiempo (ns)', fontsize=fontsize, labelpad=1)
    ax.tick_params(axis='x', length=2, pad=1, colors='#444444')
    fig.savefig(out, dpi=170)
    plt.close(fig)
    return h
