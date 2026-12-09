"""Aplica cada mutacion a una COPIA del RTL, corre todos los testbenches y guarda resultados.

    python3 run_mutants.py <riscv_pipeline_sv original> <carpeta trabajo> <gen_waves.sh>
El repositorio original nunca se modifica.
"""
import json, os, re, shutil, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mutants import M

SRC, WORK, GEN = [os.path.abspath(a) for a in sys.argv[1:4]]
only = sys.argv[4:]
os.makedirs(WORK, exist_ok=True)


def parse_build(bdir):
    res = {}
    for f in sorted(os.listdir(bdir)):
        if not f.endswith('.log'):
            continue
        tb = f[:-4]
        txt = open(os.path.join(bdir, f), errors='replace').read()
        m = re.search(r'\[%s\] (PASS|FAIL[^\n]*)' % tb, txt)
        verdict = m.group(1) if m else 'SIN RESULTADO'
        fails, n = [], 0
        for line in txt.splitlines():
            if line.startswith('[CHK] '):
                n += 1
                t, name, a, e = line[6:].split('|', 3)
                if a.lower() != e.lower():
                    fails.append((float(t), name, a.upper(), e.upper()))
        fail_lines = [l.strip() for l in txt.splitlines() if '[FAIL]' in l]
        res[tb] = dict(verdict=verdict, checks=n, fails=fails, fail_lines=fail_lines,
                       errors_log=[l for l in txt.splitlines() if 'error' in l.lower() and '[FAIL]' not in l][:5])
    return res


results = {}
targets = [m for m in M if not only or m['id'] in only]
for m in [dict(id='BASE', file=None)] + targets:
    wdir = os.path.join(WORK, 'src_' + m['id'])
    shutil.rmtree(wdir, ignore_errors=True)
    shutil.copytree(SRC, wdir)
    line = None
    if m['file']:
        p = os.path.join(wdir, 'src', m['file'])
        txt = open(p).read()
        c = txt.count(m['old'])
        assert c == 1, (m['id'], c)
        line = txt[:txt.index(m['old'])].count('\n') + 1
        open(p, 'w').write(txt.replace(m['old'], m['new']))
        d = subprocess.run(['diff', '-u', os.path.join(SRC, 'src', m['file']), p], capture_output=True, text=True).stdout
    else:
        d = ''
    bdir = os.path.join(WORK, 'build_' + m['id'])
    shutil.rmtree(bdir, ignore_errors=True)
    out = subprocess.run(['bash', GEN, wdir, bdir], capture_output=True, text=True)
    for f in os.listdir(bdir):
        if f.endswith('.vvp'):
            os.remove(os.path.join(bdir, f))
    r = parse_build(bdir)
    results[m['id']] = dict(line=line, diff=d, tbs=r, gen_out=out.stdout[-3000:] + out.stderr[-3000:])
    failed = [tb for tb, v in r.items() if v['verdict'] != 'PASS' or v['fails']]
    print(m['id'], 'line', line, 'tbs', len(r), 'failed:', failed, flush=True)
    shutil.rmtree(wdir)

json.dump(results, open(os.path.join(WORK, 'results.json' if not only else 'results_partial.json'), 'w'), indent=1)
