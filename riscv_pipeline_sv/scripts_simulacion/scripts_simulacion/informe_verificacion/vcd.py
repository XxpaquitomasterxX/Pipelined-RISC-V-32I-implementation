"""Lector minimo de archivos VCD (Icarus Verilog).

VCD = cabecera con $var (codigo -> nombre jerarquico) + lista de tiempos (#t)
con los valores que cambiaron. Aqui se guarda, para cada senal, la lista de
cambios [(t_ps, 'bits')] y su ancho.
"""
import bisect


class VCD:
    def __init__(self, path):
        self.timescale_ps = 1
        self.signals = {}   # nombre completo -> dict(width, code)
        self.changes = {}   # code -> [(t, val)]
        self._parse(path)

    def _parse(self, path):
        scope = []
        code_w = {}
        with open(path) as f:
            it = iter(f)
            for line in it:
                tok = line.split()
                if not tok:
                    continue
                if tok[0] == '$timescale':
                    ts = ' '.join(tok[1:]).replace('$end', '').strip()
                    if not ts:
                        ts = next(it).strip()
                    unit = {'s': 10**12, 'ms': 10**9, 'us': 10**6, 'ns': 1000, 'ps': 1, 'fs': 1e-3}
                    num = ''.join(c for c in ts if c.isdigit()) or '1'
                    u = ts[len(num):].strip()
                    self.timescale_ps = int(num) * unit[u]
                elif tok[0] == '$scope':
                    scope.append(tok[2])
                elif tok[0] == '$upscope':
                    scope.pop()
                elif tok[0] == '$var':
                    w, code, name = int(tok[2]), tok[3], tok[4]
                    full = '.'.join(scope + [name])
                    self.signals[full] = {'width': w, 'code': code}
                    code_w[code] = w
                    self.changes.setdefault(code, [])
                elif tok[0] == '$enddefinitions':
                    break
            t = 0
            for line in it:
                line = line.strip()
                if not line or line[0] == '$':
                    continue
                c = line[0]
                if c == '#':
                    t = int(line[1:]) * self.timescale_ps
                elif c in 'bBrR':
                    v, code = line[1:].split()
                    if code in self.changes:
                        w = code_w[code]
                        v = v.lower()
                        if len(v) < w:  # extension VCD: rellena con 0, o con x/z
                            pad = v[0] if v[0] in 'xz' else '0'
                            v = pad * (w - len(v)) + v
                        self._add(code, t, v)
                elif c in '01xzXZ':
                    code = line[1:]
                    if code in self.changes:
                        self._add(code, t, c.lower())

    def _add(self, code, t, v):
        ch = self.changes[code]
        if ch and ch[-1][0] == t:
            ch[-1] = (t, v)
        else:
            ch.append((t, v))

    # ---------------------------------------------------------------- consultas
    def find(self, name):
        """Nombre exacto o sufijo unico (p. ej. 'dut_alu.o_result')."""
        if name in self.signals:
            return name
        cands = [s for s in self.signals if s.endswith('.' + name)]
        if len(cands) == 1:
            return cands[0]
        # preferir el mas corto (menos profundo)
        if cands:
            return sorted(cands, key=len)[0]
        raise KeyError(name)

    def width(self, name):
        return self.signals[self.find(name)]['width']

    def series(self, name):
        return self.changes[self.signals[self.find(name)]['code']]

    def value_at(self, name, t):
        ch = self.series(name)
        i = bisect.bisect_right(ch, (t, '￿')) - 1
        return ch[i][1] if i >= 0 else 'x'

    def window(self, name, t0, t1):
        """Cambios en [t0, t1], con el valor vigente en t0 como primer punto."""
        ch = self.series(name)
        out = [(t0, self.value_at(name, t0))]
        i = bisect.bisect_right(ch, (t0, '￿'))
        while i < len(ch) and ch[i][0] <= t1:
            if ch[i][1] != out[-1][1]:
                out.append(ch[i])
            i += 1
        return out

    def rising_edges(self, name, t0, t1):
        prev = None
        out = []
        for t, v in self.window(name, t0, t1):
            if prev == '0' and v == '1' and t > t0:
                out.append(t)
            prev = v
        return out

    def times_where(self, name, pred, t0=0, t1=None):
        out = []
        for t, v in self.series(name):
            if t < t0 or (t1 is not None and t > t1):
                continue
            if pred(v):
                out.append(t)
        return out


def to_int(v):
    if any(c in 'xz' for c in v):
        return None
    return int(v, 2)
