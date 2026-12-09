# -*- coding: utf-8 -*-
"""Genera el PDF del informe de pruebas de mutacion.

    python3 informe_mutaciones.py <carpeta trabajo (results.json, build_*)> <salida.pdf> <dir informe_verificacion>
"""
import datetime, json, os, re, sys

WORK, OUT, IV = sys.argv[1], sys.argv[2], sys.argv[3]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, IV)
from vcd import VCD
from waves import Sig, plot
import core as CORE
from mutants import M
from notas import NOTAS, FIGS, CORE_FIGS

from reportlab.lib.pagesizes import letter
from reportlab.lib.units import cm
from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_JUSTIFY
from reportlab.lib.styles import ParagraphStyle
from reportlab.platypus import (BaseDocTemplate, PageTemplate, Frame, Paragraph, Spacer, Image, Table,
                                TableStyle, PageBreak, KeepTogether, NextPageTemplate, CondPageBreak)
from reportlab.platypus.tableofcontents import TableOfContents
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.fonts import addMapping
import matplotlib

R = json.load(open(os.path.join(WORK, 'results.json')))
FIGDIR = os.path.join(WORK, 'figs')
os.makedirs(FIGDIR, exist_ok=True)

# ----------------------------------------------------------------------------- estilo (igual al informe v1)
MPL = os.path.join(os.path.dirname(matplotlib.__file__), 'mpl-data', 'fonts', 'ttf')
LIB = '/usr/share/fonts/truetype/liberation'


def _font(c):
    return next(x for x in c if os.path.exists(x))


pdfmetrics.registerFont(TTFont('Serif', _font([LIB + '/LiberationSerif-Regular.ttf', MPL + '/DejaVuSerif.ttf'])))
pdfmetrics.registerFont(TTFont('Serif-B', _font([LIB + '/LiberationSerif-Bold.ttf', MPL + '/DejaVuSerif-Bold.ttf'])))
pdfmetrics.registerFont(TTFont('Serif-I', _font([LIB + '/LiberationSerif-Italic.ttf', MPL + '/DejaVuSerif-Italic.ttf'])))
pdfmetrics.registerFont(TTFont('Serif-BI', _font([LIB + '/LiberationSerif-BoldItalic.ttf', MPL + '/DejaVuSerif-BoldItalic.ttf'])))
pdfmetrics.registerFont(TTFont('Mono', MPL + '/DejaVuSansMono.ttf'))
pdfmetrics.registerFont(TTFont('Sym', MPL + '/DejaVuSans.ttf'))
addMapping('Serif', 0, 0, 'Serif'); addMapping('Serif', 1, 0, 'Serif-B')
addMapping('Serif', 0, 1, 'Serif-I'); addMapping('Serif', 1, 1, 'Serif-BI')

NAVY = colors.HexColor('#1b2a4a'); GREY = colors.HexColor('#555555'); LIGHT = colors.HexColor('#eef1f6')
GREEN = '#1e7d32'; RED = '#c0392b'
st = {}
st['body'] = ParagraphStyle('body', fontName='Serif', fontSize=10.5, leading=14, alignment=TA_JUSTIFY, spaceAfter=5)
st['li'] = ParagraphStyle('li', parent=st['body'], leftIndent=16, bulletIndent=4, spaceAfter=3)
st['h1'] = ParagraphStyle('h1', fontName='Serif-B', fontSize=15, leading=19, textColor=NAVY, spaceBefore=6, spaceAfter=8)
st['h2'] = ParagraphStyle('h2', fontName='Serif-B', fontSize=12.5, leading=16, textColor=NAVY, spaceBefore=10, spaceAfter=5)
st['h3'] = ParagraphStyle('h3', fontName='Serif-B', fontSize=10.5, leading=14, spaceBefore=4, spaceAfter=2)
st['cap'] = ParagraphStyle('cap', fontName='Serif-I', fontSize=9.2, leading=12, alignment=TA_CENTER, textColor=GREY,
                           spaceBefore=2, spaceAfter=8)
st['cell'] = ParagraphStyle('cell', fontName='Serif', fontSize=8.0, leading=9.4)
st['cellm'] = ParagraphStyle('cellm', fontName='Mono', fontSize=7.0, leading=8.6)
st['cellh'] = ParagraphStyle('cellh', fontName='Serif-B', fontSize=8.4, leading=10, textColor=colors.white)
st['code'] = ParagraphStyle('code', fontName='Mono', fontSize=7.8, leading=10, leftIndent=10, spaceAfter=6,
                            backColor=LIGHT, borderPadding=4)
st['toc1'] = ParagraphStyle('toc1', fontName='Serif-B', fontSize=10.5, leading=15)
st['toc2'] = ParagraphStyle('toc2', fontName='Serif', fontSize=10, leading=13, leftIndent=16)


def esc(s):
    return s.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')


def P(t, s='body'):
    return Paragraph(t, st[s])


def code(t):
    return Paragraph(esc(t).replace(' ', '&nbsp;').replace('\n', '<br/>'), st['code'])


def table(data, widths, mono_cols=(), style_extra=()):
    rows = []
    for i, r in enumerate(data):
        row = []
        for j, c in enumerate(r):
            if isinstance(c, Paragraph):
                row.append(c)
            elif i == 0:
                row.append(Paragraph(str(c), st['cellh']))
            else:
                row.append(Paragraph(str(c), st['cellm'] if j in mono_cols else st['cell']))
        rows.append(row)
    t = Table(rows, colWidths=widths, repeatRows=1)
    t.setStyle(TableStyle([('BACKGROUND', (0, 0), (-1, 0), NAVY),
                           ('ROWBACKGROUNDS', (0, 1), (-1, -1), [colors.white, LIGHT]),
                           ('VALIGN', (0, 0), (-1, -1), 'TOP'),
                           ('LINEBELOW', (0, 0), (-1, -1), 0.25, colors.HexColor('#cccccc')),
                           ('TOPPADDING', (0, 0), (-1, -1), 1.5), ('BOTTOMPADDING', (0, 0), (-1, -1), 1.5),
                           ('LEFTPADDING', (0, 0), (-1, -1), 3), ('RIGHTPADDING', (0, 0), (-1, -1), 3)]
                          + list(style_extra)))
    return t


FIG_N = [0]
FIG_W = 17.0 * cm


def fig(png, cap, h_in):
    FIG_N[0] += 1
    return [Image(png, width=FIG_W, height=FIG_W * h_in / 7.0), P('<b>Figura %d.</b> %s' % (FIG_N[0], cap), 'cap')]


# ----------------------------------------------------------------------------- datos
def failed_tbs(mid):
    return {tb: x for tb, x in R[mid]['tbs'].items() if x['verdict'] != 'PASS' or x['fails']}


BASE = R['BASE']['tbs']
N_TB = len(BASE)
N_CHK = sum(x['checks'] for x in BASE.values())
DET = [m for m in M if failed_tbs(m['id'])]
UNDET = [m for m in M if not failed_tbs(m['id'])]
CORE_TB = 'riscv_mcu_top_tb'


class Merged:
    """Une dos VCD (O/ = original, M/ = mutado) para dibujarlos en la misma figura."""
    def __init__(self, a, b):
        self.v = {'O': a, 'M': b}

    def _r(self, n):
        p, rest = n.split('/', 1)
        return self.v[p], rest

    def window(self, n, t0, t1):
        v, r = self._r(n); return v.window(r, t0, t1)

    def width(self, n):
        v, r = self._r(n); return v.width(r)

    def value_at(self, n, t):
        v, r = self._r(n); return v.value_at(r, t)

    def rising_edges(self, n, t0, t1):
        v, r = self._r(n); return v.rising_edges(r, t0, t1)


def module_fig(mid):
    f = FIGS[mid]
    tb = f['tb']
    vo = VCD(os.path.join(WORK, 'build_BASE', tb + '.vcd'))
    vm = VCD(os.path.join(WORK, 'build_' + mid, tb + '.vcd'))
    mv = Merged(vo, vm)
    rows = [Sig('M/%s.%s' % (tb, n), lab, fmt, role) for (n, lab, fmt, role) in f['rows']]
    rows.append(None)
    for (n, lab, fmt) in f['cmp']:
        rows.append(Sig('O/%s.%s' % (tb, n), lab + ' (original)', fmt, 'out'))
        rows.append(Sig('M/%s.%s' % (tb, n), lab + ' (mutado)', fmt, 'int'))
    fails = R[mid]['tbs'][tb]['fails']
    seen, marks = set(), []
    for t, *_ in fails:
        if t not in seen and f['t0'] <= t <= f['t1']:
            seen.add(t); marks.append((t, 'error'))
    clk = ('M/%s.clk' % tb) if any(r[0] == 'clk' for r in f['rows']) else None
    png = os.path.join(FIGDIR, '%s_%s.png' % (mid, tb))
    h = plot(mv, rows, f['t0'], f['t1'], png, clk=clk, marks=marks, edges=clk is not None)
    return fig(png, f['cap'] + ' Las líneas naranjas marcan los instantes en que el testbench reportó el error.', h)


def run_info_safe(v):
    """Como core.run_info, pero tolera escenarios que nunca llegan a la parada (RTL mutado)."""
    from vcd import to_int
    TB, D = CORE.TB, CORE.D
    info = {}
    for t, val in v.series(TB + '.run_id'):
        k = to_int(val)
        if not k or k > len(CORE.RUNS):
            continue
        fall = [x for x in v.times_where(TB + '.rst_n', lambda s: s == '0', t) if x > t][0]
        rel = [x for x in v.times_where(TB + '.rst_n', lambda s: s == '1', fall) if x > fall][0]
        org = rel / 1000 - 5
        pcmap = {}
        t_end = rel + 400 * 1000
        for tt, _ in v.window(D + '.pc_if', rel - 10000, t_end) + v.window(D + '.instr_if', rel - 10000, t_end):
            p = to_int(v.value_at(D + '.pc_if', tt)); w = to_int(v.value_at(D + '.instr_if', tt))
            if p is not None and w is not None:
                pcmap.setdefault(p, w)
        info[CORE.RUNS[k - 1]] = dict(org=org, rel=rel / 1000, pcmap=pcmap)
    return info


def core_figs(mid):
    sc, c0, c1, cap = CORE_FIGS[mid]
    out = []
    for tag, d, lab in (('O', 'build_BASE', 'RTL original'), ('M', 'build_' + mid, 'RTL con ' + mid)):
        v = VCD(os.path.join(WORK, d, CORE_TB + '.vcd'))
        info = run_info_safe(v)
        png = os.path.join(FIGDIR, '%s_core_%s.png' % (mid, tag))
        h = CORE.core_fig(v, info[sc], c0, c1, png)
        out += fig(png, '%s, %s, ciclos %d a %d.' % (cap, lab, c0, c1), h)
    return out


# ----------------------------------------------------------------------------- documento
TITLE = 'Proyecto 3 de Diseño de Sistemas Digitales'
SUB = 'Procesador RISC-V RV32I segmentado: pruebas de mutación de los testbenches'
AUTH = ['Daniela Pacheco', 'Sebastián Meneses', 'María Paula Ramírez']
MESES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre',
         'noviembre', 'diciembre']
today = datetime.date.today()
FECHA = '%d de %s de %d' % (today.day, MESES[today.month - 1], today.year)


class Doc(BaseDocTemplate):
    def __init__(self, fn):
        super().__init__(fn, pagesize=letter, leftMargin=2.3 * cm, rightMargin=2.3 * cm, topMargin=2.2 * cm,
                         bottomMargin=2.0 * cm, title=TITLE + ': ' + SUB, author=', '.join(AUTH))
        fr = Frame(self.leftMargin, self.bottomMargin, self.width, self.height, id='f')
        self.addPageTemplates([PageTemplate('cover', [fr]), PageTemplate('body', [fr], onPage=self._decor)])

    def _decor(self, c, d):
        c.saveState()
        c.setFont('Serif-I', 8.5); c.setFillColor(GREY)
        c.drawString(self.leftMargin, letter[1] - 1.3 * cm, TITLE)
        c.drawRightString(letter[0] - self.rightMargin, letter[1] - 1.3 * cm, 'Pruebas de mutación')
        c.setStrokeColor(colors.HexColor('#bbbbbb')); c.setLineWidth(0.4)
        c.line(self.leftMargin, letter[1] - 1.45 * cm, letter[0] - self.rightMargin, letter[1] - 1.45 * cm)
        c.setFont('Serif', 9)
        c.drawCentredString(letter[0] / 2, 1.1 * cm, str(d.page))
        c.restoreState()

    def afterFlowable(self, f):
        if isinstance(f, Paragraph) and f.style.name in ('h1', 'h2'):
            lvl = 0 if f.style.name == 'h1' else 1
            txt = f.getPlainText(); key = 'k%d' % id(f)
            self.canv.bookmarkPage(key)
            self.canv.addOutlineEntry(txt, key, level=lvl, closed=lvl > 0)
            self.notify('TOCEntry', (lvl, txt, self.page, key))


def cover():
    s = [Spacer(1, 3.2 * cm)]
    s.append(Paragraph(TITLE, ParagraphStyle('c0', fontName='Serif-B', fontSize=22, leading=28, alignment=TA_CENTER,
                                             textColor=NAVY)))
    s.append(Spacer(1, 0.6 * cm))
    s.append(Paragraph('Procesador RISC-V RV32I segmentado', ParagraphStyle('c1', fontName='Serif', fontSize=16,
                                                                           leading=21, alignment=TA_CENTER)))
    s.append(Spacer(1, 0.3 * cm))
    s.append(Paragraph('Pruebas de mutación: inyección deliberada de errores en el RTL para evaluar los testbenches',
                       ParagraphStyle('c2', fontName='Serif-I', fontSize=12.5, leading=16, alignment=TA_CENTER,
                                      textColor=GREY)))
    s.append(Spacer(1, 2.6 * cm))
    s.append(Paragraph('Estudiantes', ParagraphStyle('c3', fontName='Serif-B', fontSize=12, alignment=TA_CENTER,
                                                     spaceAfter=6)))
    for a in AUTH:
        s.append(Paragraph(a, ParagraphStyle('c4', fontName='Serif', fontSize=13, leading=18, alignment=TA_CENTER)))
    s.append(Spacer(1, 2.6 * cm))
    cs = ParagraphStyle('c5', fontName='Serif', fontSize=11.5, leading=16, alignment=TA_CENTER)
    s.append(Paragraph('Curso: Diseño de Sistemas Digitales', cs))
    s.append(Paragraph(FECHA, cs))
    s += [NextPageTemplate('body'), PageBreak()]
    return s


def short_tb(tb):
    return tb.replace('_tb', '')


def summary_table():
    data = [['ID', 'Archivo:línea', 'Error inyectado', 'Testbenches que fallan (errores)', 'Resultado']]
    extra = []
    for i, m in enumerate(M, 1):
        ft = failed_tbs(m['id'])
        tbs = ', '.join('%s (%d)' % (short_tb(tb), len(x['fails'])) for tb, x in ft.items()) or '—'
        ok = bool(ft)
        res = Paragraph('<font color="%s"><b>%s</b></font>' % (GREEN if ok else RED,
                                                                 'Detectado' if ok else 'No detectado'), st['cell'])
        data.append([m['id'], '%s:%d' % (m['file'], R[m['id']]['line']), esc(m['desc']), tbs, res])
    return table(data, [0.9 * cm, 4.2 * cm, 5.2 * cm, 4.6 * cm, 1.8 * cm])


def level_table():
    rows = [['Nivel de detección', 'Mutaciones', 'Cantidad']]
    both = [m['id'] for m in DET if CORE_TB in failed_tbs(m['id']) and len(failed_tbs(m['id'])) > 1]
    unit_only = [m['id'] for m in DET if CORE_TB not in failed_tbs(m['id'])]
    core_only = [m['id'] for m in DET if list(failed_tbs(m['id'])) == [CORE_TB]]
    rows.append(['Prueba unitaria y prueba del núcleo', ', '.join(both), len(both)])
    rows.append(['Solo prueba unitaria', ', '.join(unit_only), len(unit_only)])
    rows.append(['Solo prueba del núcleo', ', '.join(core_only) or '—', len(core_only)])
    rows.append(['Ningún testbench', ', '.join(m['id'] for m in UNDET) or '—', len(UNDET)])
    return table(rows, [5.5 * cm, 9.6 * cm, 1.6 * cm]), unit_only


def mutant_section(m, num):
    mid = m['id']
    r = R[mid]
    ft = failed_tbs(mid)
    s = [CondPageBreak(6 * cm), P('%s %s: %s' % (num, mid, esc(m['desc'])), 'h2')]
    s.append(P('<b>Categoría:</b> %s. <b>Archivo:</b> <font name="Mono" size="9">src/%s</font>, línea %d.'
               % (m['cat'], m['file'], r['line'])))
    s.append(P('<b>Regla de la especificación que se viola:</b> ' + esc(m['spec'])))
    s.append(P('<b>Cambio aplicado</b> (arriba la línea original, abajo la mutada):', 'body'))
    s.append(code('- ' + m['old'].replace('\n', '\n- ') + '\n+ ' + m['new'].replace('\n', '\n+ ')))
    if ft:
        names = ', '.join('<font name="Mono" size="9">%s</font>' % tb for tb in ft)
        tot = sum(len(x['fails']) for x in ft.values())
        s.append(P('<b>Resultado:</b> <font color="%s"><b>DETECTADO</b></font> por %d testbench%s (%s), con %d '
                   'comparaciones fallidas en total. Los demás %d testbenches siguen en PASS.'
                   % (GREEN, len(ft), 'es' if len(ft) > 1 else '', names, tot, N_TB - len(ft))))
        data = [['Testbench', 't (ns)', 'Comprobación que falla', 'Esperado', 'Obtenido']]
        for tb, x in ft.items():
            for t, name, a, e in x['fails'][:4]:
                data.append([short_tb(tb) + '_tb', '%g' % t, esc(name[:70]), '0x' + e, '0x' + a])
            if len(x['fails']) > 4:
                data.append([short_tb(tb) + '_tb', '', '... y %d comparaciones más' % (len(x['fails']) - 4), '', ''])
        s.append(table(data, [3.5 * cm, 1.3 * cm, 6.6 * cm, 2.7 * cm, 2.7 * cm], mono_cols=(3, 4)))
        s.append(Spacer(1, 4))
    else:
        s.append(P('<b>Resultado:</b> <font color="%s"><b>NO DETECTADO</b></font>: los %d testbenches siguen en PASS.'
                   % (RED, N_TB)))
    s.append(P('<b>Explicación.</b> ' + NOTAS[mid]))
    if mid in FIGS:
        s.append(KeepTogether(module_fig(mid)))
    if mid in CORE_FIGS:
        s.append(P('Las dos figuras siguientes muestran el pipeline completo en el escenario del núcleo, primero con '
                   'el RTL original y luego con el error. Cada fila IF/ID/EXE indica la instrucción que ocupa la '
                   'etapa en cada ciclo.'))
        cf = core_figs(mid)
        s.append(KeepTogether(cf[:2])); s.append(KeepTogether(cf[2:]))
        if mid == 'M15':
            s.append(P('En el original, el <i>add</i> queda un ciclo en ID (stall = 1) y EXE recibe una burbuja; '
                       'luego el dato de la carga se anticipa desde MEM/WB y x7 = 0x11 + 0xB = 0x1C. En el mutado no '
                       'hay burbuja: el <i>add</i> entra a EXE mientras la carga aún está en MEM, y usa como operando '
                       'la dirección 0x100 en vez del dato (x7 = 0x100 + 0xB = 0x10B), que es exactamente el valor '
                       'que reporta el testbench.'))
        if mid == 'M17':
            s.append(P('En el original, cuando el <i>beq</i> se resuelve en ID como tomado, if_id_clr = 1 y la '
                       'instrucción <i>addi x7, x0, 1</i> (ruta equivocada) se convierte en NOP. En el mutado '
                       'if_id_clr se queda en 0, la instrucción continúa por el pipeline y escribe x7 = 1, valor que '
                       'el testbench compara contra el esperado 0.'))
    return s


def build():
    story = cover()
    toc = TableOfContents(); toc.levelStyles = [st['toc1'], st['toc2']]
    story += [Paragraph('Contenido', st['h1']), toc, PageBreak()]

    pct = 100.0 * len(DET) / len(M)
    # 1
    story.append(P('1. Introducción y objetivo', 'h1'))
    story.append(P(
        'El paso 6 de la metodología del proyecto exige que los testbenches se deriven de la especificación y no del '
        'RTL. Un testbench escrito a partir del RTL tiende a "copiar" sus errores: si el diseño hace algo mal, el valor '
        'esperado se calcula igual de mal y la prueba pasa. Para comprobar que nuestros testbenches realmente '
        'verifican el comportamiento especificado, aplicamos <b>pruebas de mutación</b>: introducimos a propósito un '
        'error pequeño en el RTL, ejecutamos todos los testbenches sin cambiarlos y observamos si alguno reporta '
        'FAIL. Si un testbench detecta el error, sus valores esperados provienen de una fuente independiente del '
        'RTL (la especificación RV32I, las tablas del documento de arquitectura o el modelo de referencia).'))
    story.append(P(
        'Se inyectaron <b>%d errores</b>, uno por vez, en %d archivos distintos del RTL, cubriendo la ALU, los '
        'decodificadores, el generador de inmediatos, el banco de registros, la anticipación, la unidad de '
        'riesgos, la predicción de saltos, la memoria, la escritura y los registros de pipeline. '
        '<b>%d de %d (%.1f %%) fueron detectados</b> por al menos un testbench. '
        'La campaña se hizo en dos pasos. Con los testbenches de la rama V1 se detectaron 30 de 31 errores; el que '
        'faltaba (M05) reveló un vector de prueba ausente en alu_decoder_tb. Ese vector, derivado de la '
        'especificación de ADDI, se agregó en la rama V2 y la campaña se repitió completa: este informe presenta '
        'los resultados sobre V2. El análisis de la brecha encontrada está en la sección 5.'
        % (len(M), len({m['file'] for m in M}), len(DET), len(M), pct)))

    # 2
    story.append(P('2. Metodología', 'h1'))
    for i, x in enumerate([
        'Se partió de la rama V2 del repositorio (commit 9027c82), que es la rama V1 (commit b820267) más un vector '
        'nuevo en alu_decoder_tb (sección 5.1); el RTL es idéntico en ambas ramas. Con el RTL original los %d testbenches pasan '
        '(%d comparaciones en total, de las cuales %d corresponden a riscv_mcu_top_tb).'
        % (N_TB, N_CHK, BASE[CORE_TB]['checks']),
        'Para cada mutación se copia el directorio riscv_pipeline_sv a una carpeta temporal y se reemplaza una única '
        'expresión de un archivo de src/. El repositorio nunca se modifica y la copia se borra al terminar.',
        'Se compilan y simulan los %d testbenches con Icarus Verilog 12.0, usando el mismo procedimiento del '
        'informe de verificación (gen_waves.sh): cada testbench registra cada comparación y genera un VCD. Los '
        'testbenches no se cambian durante la campaña.' % N_TB,
        'Una mutación se considera <b>detectada</b> si al menos un testbench termina en FAIL. Para cada una se '
        'registran los testbenches que fallan, las comparaciones que fallan (nombre, instante, valor esperado y '
        'obtenido) y, en los casos más ilustrativos, se dibujan las formas de onda del RTL original y del mutado.',
        'Al final se vuelve a ejecutar la regresión completa sobre el repositorio sin modificar para confirmar que '
        'el RTL original sigue intacto (OVERALL RESULT: PASS, %d testbenches).' % N_TB]):
        story.append(Paragraph(x, st['li'], bulletText='%d.' % (i + 1)))
    story.append(P(
        'Los errores se eligieron imitando fallas típicas de un diseño segmentado: operador equivocado, señal de '
        'control faltante, prioridad invertida, extensión de signo incorrecta, condición de x0 olvidada y '
        'actualización incorrecta del predictor. Cada uno viola una regla concreta de la especificación, que se '
        'indica en su sección.'))

    # 3
    story.append(PageBreak())
    story.append(P('3. Resumen de resultados', 'h1'))
    story.append(P('La Tabla 1 lista las %d mutaciones. La columna de testbenches indica entre paréntesis cuántas '
                   'comparaciones fallaron en cada uno.' % len(M)))
    story.append(summary_table())
    story.append(P('Tabla 1. Mutaciones inyectadas y testbenches que las detectan.', 'cap'))
    lt, unit_only = level_table()
    story.append(P('La Tabla 2 agrupa las mutaciones según el nivel en que fueron detectadas.'))
    story.append(lt)
    story.append(P('Tabla 2. Nivel de detección.', 'cap'))
    story.append(P(
        'Se observan dos hechos importantes. Primero, cada mutación detectada la detecta también la prueba unitaria '
        'del módulo modificado (o del módulo que lo contiene), y la comparación que falla tiene un nombre que señala '
        'directamente la regla violada; esto facilita ubicar el error. Segundo, la prueba del núcleo '
        '(riscv_mcu_top_tb, con su modelo de referencia ISS) detecta la mayoría de errores funcionales aunque no '
        'conozca el detalle interno, porque compara el estado final de los registros y de la memoria con el '
        'resultado que exige la especificación. Las mutaciones detectadas solo por pruebas unitarias (%s) se '
        'explican en la sección 5.' % ', '.join(unit_only)))

    # 4
    story.append(PageBreak())
    story.append(P('4. Detalle de cada mutación', 'h1'))
    story.append(P('Para cada mutación se muestra el cambio exacto, la regla de la especificación que viola, los '
                   'testbenches que fallan con sus primeras comparaciones fallidas (como las imprime el testbench: '
                   'nombre de la comprobación, valor esperado y obtenido) y la explicación de por qué fallan. En las '
                   'figuras, las señales en gris son estímulos del testbench, en azul la salida del RTL original y en '
                   'verde la salida del RTL mutado.'))
    for i, m in enumerate(M, 1):
        story += mutant_section(m, '4.%d' % i)

    # 5
    story.append(PageBreak())
    story.append(P('5. Brecha encontrada y limitaciones', 'h1'))
    story.append(P('5.1 M05: ADDI con inmediato de la forma 0100000xxxxx (corregido en V2)', 'h2'))
    story.append(P(
        'La mutación M05 hace que el decodificador de la ALU trate los bits imm[11:5] de una instrucción tipo I como '
        'si fueran funct7. Solo cambia el resultado de ADDI cuando imm[11:5] = 0100000, es decir, con inmediatos '
        'entre 1024 y 1055 (0x400 a 0x41F): en ese caso el RTL mutado resta en lugar de sumar. El resto de '
        'instrucciones tipo I no se ve afectado, porque solo funct3 = 000 y 101 tienen variante alterna.'))
    story.append(P(
        '<b>Resultado con los testbenches de V1: no detectado.</b> alu_decoder_tb intentaba cubrir este riesgo con '
        'el vector "ADDI -1024 (no SUBI)", pero -1024 se codifica como 0xC00, con imm[11:5] = 1100000, que no '
        'coincide con 0100000. Ningún programa del núcleo usa un inmediato entre 1024 y 1055. No era un valor '
        'esperado copiado del RTL, sino un estímulo que faltaba.'))
    story.append(P(
        '<b>Corrección en V2.</b> Se agregó a alu_decoder_tb el vector siguiente, cuyo valor esperado (ALU_ADD, '
        'operando B = inmediato) sale de la definición de ADDI en la especificación (no existe SUBI):'))
    story.append(code('// imm[11:5] = 0100000 (same bits as funct7 of SUB/SRA): ADDI must still add\n'
                      't("ADDI +1024 (imm[11:5] = 0100000, no SUBI)", rv_addi(1,2,1024), 4\'b0000, 1);'))
    m05 = R['M05']['tbs'].get('alu_decoder_tb', {})
    lines = '\n'.join(m05.get('fail_lines', [])[:2]) or '(sin fallas)'
    story.append(P(
        'Con el RTL original los 31 testbenches siguen en PASS, y al repetir la campaña sobre V2 la mutación M05 '
        'queda detectada (sección 4.5):'))
    story.append(code('RTL con M05 (V2):\n' + lines))
    story.append(P('5.2 Mutaciones que solo detectan las pruebas unitarias', 'h2'))
    for t in [
        '<b>M08 y M09 (inmediatos S y B).</b> Los programas del núcleo usan desplazamientos pequeños; con ellos la '
        'extensión de signo de S solo importaría para desplazamientos negativos (no hay), y los bits 11 y 12 del '
        'inmediato B son iguales. imm_gen_tb los detecta porque incluye a propósito los valores extremos del '
        'formato. Para reforzar la prueba del núcleo se podría agregar un almacenamiento con desplazamiento '
        'negativo y un salto de más de 2 KiB.',
        '<b>M13 (anticipación de x0 por el operando B).</b> El escenario FW-04 del núcleo usa x0 como rs1; no hay '
        'un caso con x0 como rs2 después de una escritura a x0. forwarding_unit_tb sí lo prueba.',
        '<b>M22 y M24 (comprobación del destino predicho y prioridad EXE/ID).</b> Son <b>mutaciones equivalentes</b> '
        'a nivel de núcleo: en este diseño la BTB cubre los 12 bits de dirección (no hay alias) y id_stage anula la '
        'resolución en ID cuando hay exe_redirect, de modo que las condiciones que el error altera nunca se '
        'presentan en el procesador completo. Ningún programa podría detectarlas; las pruebas unitarias '
        '(branch_check_tb, id_stage_tb, next_pc_ctrl_tb, if_stage_tb) sí, porque aplican directamente esas '
        'combinaciones de entrada.']:
        story.append(P(t))
    story.append(P(
        'M20 (BTB escrita en saltos no tomados) es un caso parecido: no cambia ningún resultado del programa, pero '
        'sí se detecta porque tanto branch_prediction_unit_tb como riscv_mcu_top_tb (BP-04) comprueban directamente '
        'la regla de la especificación de que un salto no tomado no reserva entrada en la BTB.'))

    # 6
    story.append(P('6. Conclusiones', 'h1'))
    for t in [
        'Con los testbenches de V1 se detectaron 30 de 31 errores. La mutación restante (M05) se debía a un estímulo '
        'faltante, no a un valor esperado copiado del RTL. Tras agregar en V2 un vector derivado de la '
        'especificación, se detectan %d de %d (%.1f %%).' % (len(DET), len(M), pct),
        'Los mensajes de error identifican la regla violada (por ejemplo "x0 never forwarded", "clear beats load", '
        '"HZ-01: stall cycles", "after not-taken update: pred_taken"), lo que muestra que los testbenches están '
        'organizados por requisito de la especificación y no por la estructura interna del RTL.',
        'La combinación de pruebas unitarias y prueba del núcleo con modelo de referencia es complementaria: las '
        'unitarias detectan errores en condiciones que el procesador completo nunca produce (mutaciones '
        'equivalentes M22 y M24) y la del núcleo detecta el efecto real en los programas.',
        'Después de las pruebas, el repositorio quedó sin cambios y la regresión completa vuelve a dar '
        'OVERALL RESULT: PASS (%d testbenches).' % N_TB]:
        story.append(Paragraph(t, st['li'], bulletText='•'))

    # Anexo
    story.append(P('Anexo A. Cómo reproducir las pruebas', 'h1'))
    story.append(P('Los scripts están en la carpeta <font name="Mono" size="9">revision-v1/pruebas_mutacion/</font>. '
                   'Requieren Icarus Verilog 12, Python 3, matplotlib y reportlab, y reutilizan '
                   'gen_waves.sh, vcd.py, waves.py y core.py del informe de verificación.'))
    story.append(code('bash generar_informe_mutaciones.sh <ruta a riscv_pipeline_sv> [salida.pdf]\n\n'
                      'mutants.py              lista de mutaciones (archivo, texto original, texto mutado)\n'
                      'run_mutants.py          aplica cada mutación a una copia y corre los 31 testbenches\n'
                      'notas.py                explicaciones y configuración de figuras\n'
                      'informe_mutaciones.py   genera este PDF'))
    doc = Doc(OUT)
    doc.multiBuild(story)


if __name__ == '__main__':
    build()
    print('PDF:', OUT, 'figuras:', FIG_N[0])
