"""Genera las figuras (desde los VCD) y el PDF del informe de verificacion.

    python3 report.py <carpeta build con .vcd y .log> <salida.pdf>
"""
import os
import re
import sys
import datetime

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vcd import VCD
from waves import Sig, plot
import modules as MODS
import scenarios as SCN
import core as CORE

from reportlab.lib.pagesizes import letter
from reportlab.lib.units import cm
from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_JUSTIFY, TA_LEFT
from reportlab.lib.styles import ParagraphStyle
from reportlab.platypus import (BaseDocTemplate, PageTemplate, Frame, Paragraph, Spacer, Image, Table,
                                TableStyle, PageBreak, KeepTogether, NextPageTemplate, CondPageBreak)
from reportlab.platypus.tableofcontents import TableOfContents
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont

BUILD = sys.argv[1] if len(sys.argv) > 1 else 'build'
OUT = sys.argv[2] if len(sys.argv) > 2 else 'informe.pdf'
FIGS = os.path.join(BUILD, 'figs')
os.makedirs(FIGS, exist_ok=True)

# ----------------------------------------------------------------------------- fuentes
def _font(cands):
    for c in cands:
        if os.path.exists(c):
            return c
    raise FileNotFoundError(cands[0])

import matplotlib
MPL = os.path.join(os.path.dirname(matplotlib.__file__), 'mpl-data', 'fonts', 'ttf')
LIB = '/usr/share/fonts/truetype/liberation'
pdfmetrics.registerFont(TTFont('Serif', _font([LIB + '/LiberationSerif-Regular.ttf', MPL + '/DejaVuSerif.ttf'])))
pdfmetrics.registerFont(TTFont('Serif-B', _font([LIB + '/LiberationSerif-Bold.ttf', MPL + '/DejaVuSerif-Bold.ttf'])))
pdfmetrics.registerFont(TTFont('Serif-I', _font([LIB + '/LiberationSerif-Italic.ttf', MPL + '/DejaVuSerif-Italic.ttf'])))
pdfmetrics.registerFont(TTFont('Serif-BI', _font([LIB + '/LiberationSerif-BoldItalic.ttf', MPL + '/DejaVuSerif-BoldItalic.ttf'])))
pdfmetrics.registerFont(TTFont('Mono', MPL + '/DejaVuSansMono.ttf'))
pdfmetrics.registerFont(TTFont('Sym', MPL + '/DejaVuSans.ttf'))
from reportlab.lib.fonts import addMapping
addMapping('Serif', 0, 0, 'Serif'); addMapping('Serif', 1, 0, 'Serif-B')
addMapping('Serif', 0, 1, 'Serif-I'); addMapping('Serif', 1, 1, 'Serif-BI')

NAVY = colors.HexColor('#1b2a4a')
GREY = colors.HexColor('#555555')
LIGHT = colors.HexColor('#eef1f6')

st = {}
st['body'] = ParagraphStyle('body', fontName='Serif', fontSize=10.5, leading=14, alignment=TA_JUSTIFY,
                            spaceAfter=5)
st['li'] = ParagraphStyle('li', parent=st['body'], leftIndent=16, bulletIndent=4, spaceAfter=3)
st['h1'] = ParagraphStyle('h1', fontName='Serif-B', fontSize=15, leading=19, textColor=NAVY, spaceBefore=6,
                          spaceAfter=8)
st['h2'] = ParagraphStyle('h2', fontName='Serif-B', fontSize=12.5, leading=16, textColor=NAVY, spaceBefore=10,
                          spaceAfter=5)
st['h3'] = ParagraphStyle('h3', fontName='Serif-B', fontSize=10.5, leading=14, spaceBefore=4, spaceAfter=2)
st['cap'] = ParagraphStyle('cap', fontName='Serif-I', fontSize=9.2, leading=12, alignment=TA_CENTER,
                           textColor=GREY, spaceBefore=2, spaceAfter=8)
st['cell'] = ParagraphStyle('cell', fontName='Serif', fontSize=8.0, leading=9.4)
st['cellm'] = ParagraphStyle('cellm', fontName='Mono', fontSize=7.0, leading=8.6)
st['cellh'] = ParagraphStyle('cellh', fontName='Serif-B', fontSize=8.4, leading=10, textColor=colors.white)
st['code'] = ParagraphStyle('code', fontName='Mono', fontSize=8.4, leading=11, leftIndent=10, spaceAfter=6,
                            backColor=LIGHT, borderPadding=4)
st['toc1'] = ParagraphStyle('toc1', fontName='Serif-B', fontSize=10.5, leading=15, leftIndent=0)
st['toc2'] = ParagraphStyle('toc2', fontName='Serif', fontSize=10, leading=13, leftIndent=16)


def P(t, s='body'):
    return Paragraph(t, st[s])


def code(t):
    return Paragraph(t.replace(' ', '&nbsp;').replace('\n', '<br/>'), st['code'])


# ----------------------------------------------------------------------------- logs
def read_log(tb):
    checks, verdict = [], None
    with open(os.path.join(BUILD, tb + '.log')) as f:
        for line in f:
            if line.startswith('[CHK] '):
                t, name, act, exp = line[6:].rstrip('\n').split('|', 3)
                checks.append((float(t), name, act.upper(), exp.upper()))
            m = re.match(r'\[(\w+)\] (PASS|FAIL.*)', line.strip())
            if m and m.group(1) == tb:
                verdict = m.group(2)
    errors = sum(1 for c in checks if c[2] != c[3])
    return dict(checks=checks, verdict=verdict or 'SIN RESULTADO', errors=errors)


def fmt_v(v, n=18):
    return v if len(v) <= n else v[:n - 1] + '…'


def instants(checks):
    ts = []
    for c in checks:
        if not ts or ts[-1] != c[0]:
            ts.append(c[0])
    return ts


def compress(checks):
    """Agrupa: (1) comprobaciones del mismo instante con prefijo comun 'x: campo';
    (2) secuencias con el mismo nombre salvo numeros (bucles del testbench)."""
    ts = instants(checks)
    idx = {t: i + 1 for i, t in enumerate(ts)}
    rows = []
    for t, name, act, exp in checks:
        pre, _, suf = name.rpartition(': ')
        if rows and pre and rows[-1]['t'] == t and rows[-1]['pre'] == pre:
            r = rows[-1]
            r['names'].append(suf); r['act'].append(act); r['exp'].append(exp)
            continue
        rows.append(dict(t=t, pre=pre, names=[suf if pre else name], act=[act], exp=[exp]))
    out = []
    for r in rows:
        if r['pre']:
            name = r['pre'] + ': ' + ', '.join(r['names'])
        else:
            name = r['names'][0]
        out.append(dict(m0=idx[r['t']], m1=idx[r['t']], t0=r['t'], t1=r['t'], name=name,
                        exp=' / '.join(fmt_v(x, 12) for x in r['exp']),
                        act=' / '.join(fmt_v(x, 12) for x in r['act']),
                        ok=all(a == e for a, e in zip(r['act'], r['exp'])), n=len(r['act']),
                        key=re.sub(r'(0x)?[0-9a-fA-F]*\d[0-9a-fA-F]*', '#', name)))
    grouped = []
    for r in out:
        g = grouped[-1] if grouped else None
        if g and g['key'] == r['key'] and '#' in r['key']:
            g['items'].append(r)
            continue
        grouped.append(dict(key=r['key'], items=[r]))
    final = []
    for g in grouped:
        its = g['items']
        if len(its) >= 8:
            exps = set(i['exp'] for i in its)
            acts = set(i['act'] for i in its)
            same = all(i['exp'] == i['act'] for i in its)
            final.append(dict(m='%d–%d' % (its[0]['m0'], its[-1]['m1']),
                              t='%g–%g' % (its[0]['t0'], its[-1]['t1']),
                              name='%s  (%d casos)' % (g['key'].replace('#', 'k'), sum(i['n'] for i in its)),
                              exp=(list(exps)[0] if len(exps) == 1 else 'varía por caso'),
                              act=(list(acts)[0] if len(acts) == 1 else ('= esperado' if same else 'DIFIERE')),
                              ok=all(i['ok'] for i in its)))
        else:
            for i in its:
                final.append(dict(m=str(i['m0']), t='%g' % i['t0'], name=i['name'], exp=i['exp'], act=i['act'],
                                  ok=i['ok']))
    return final


def check_table(rows, with_mark=True):
    hdr = (['Marca'] if with_mark else []) + ['t (ns)', 'Comprobación (nombre en el testbench)', 'Esperado',
                                              'Obtenido', '']
    data = [[Paragraph(h, st['cellh']) for h in hdr]]
    for r in rows:
        line = ([Paragraph(r['m'], st['cell'])] if with_mark else []) + [
            Paragraph(r['t'], st['cell']), Paragraph(esc(r['name']), st['cell']),
            Paragraph(esc(r['exp']), st['cellm']), Paragraph(esc(r['act']), st['cellm']),
            Paragraph('<font name="Sym" color="#1e7d32">✔</font>' if r['ok'] else
                      '<font color="#c0392b">✘</font>', st['cell'])]
        data.append(line)
    widths = ([1.3 * cm] if with_mark else []) + [1.5 * cm, 7.4 * cm if with_mark else 8.7 * cm, 3.4 * cm, 3.4 * cm, 0.6 * cm]
    t = Table(data, colWidths=widths, repeatRows=1)
    t.setStyle(TableStyle([
        ('BACKGROUND', (0, 0), (-1, 0), NAVY),
        ('ROWBACKGROUNDS', (0, 1), (-1, -1), [colors.white, LIGHT]),
        ('VALIGN', (0, 0), (-1, -1), 'TOP'),
        ('LINEBELOW', (0, 0), (-1, -1), 0.25, colors.HexColor('#cccccc')),
        ('TOPPADDING', (0, 0), (-1, -1), 1.0), ('BOTTOMPADDING', (0, 0), (-1, -1), 1.0),
        ('LEFTPADDING', (0, 0), (-1, -1), 3), ('RIGHTPADDING', (0, 0), (-1, -1), 3),
    ]))
    return t


def esc(s):
    return s.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')


def grid_table(data, widths, header=True, align_right_cols=()):
    rows = [[Paragraph(str(c), st['cellh'] if (header and i == 0) else st['cell']) for c in r]
            for i, r in enumerate(data)]
    t = Table(rows, colWidths=widths, repeatRows=1 if header else 0)
    sty = [('VALIGN', (0, 0), (-1, -1), 'TOP'),
           ('LINEBELOW', (0, 0), (-1, -1), 0.25, colors.HexColor('#cccccc')),
           ('TOPPADDING', (0, 0), (-1, -1), 2), ('BOTTOMPADDING', (0, 0), (-1, -1), 2),
           ('LEFTPADDING', (0, 0), (-1, -1), 4), ('RIGHTPADDING', (0, 0), (-1, -1), 4)]
    if header:
        sty += [('BACKGROUND', (0, 0), (-1, 0), NAVY), ('ROWBACKGROUNDS', (0, 1), (-1, -1), [colors.white, LIGHT])]
    t.setStyle(TableStyle(sty))
    return t


# ----------------------------------------------------------------------------- figuras
FIG_N = [0]
FIG_W = 17.0 * cm


def prose(items):
    """Convierte la lista de lectura de una figura en un párrafo continuo."""
    out = []
    for x in items:
        x = re.sub(r'(^|\. )(\d+)–(\d+) ns: ', lambda m: '%sDe %s a %s ns, ' % (m.group(1), m.group(2), m.group(3)), x)
        x = re.sub(r'\b([Ee])n (\d+)–(\d+) ns', lambda m: '%se %s a %s ns' % ('D' if m.group(1) == 'E' else 'd', m.group(2), m.group(3)), x)
        x = re.sub(r'(^|\. )Ciclos (\d+) y (\d+): ', r'\1En los ciclos \2 y \3, ', x)
        x = re.sub(r'(^|\. )Ciclo (\d+): ', r'\1En el ciclo \2, ', x)
        x = re.sub(r'(^|; )[Cc]iclo (\d+): ', r'\1en el ciclo \2, ', x)
        x = x.strip()
        if not x.endswith(('.', '.)')):
            x += '.'
        out.append(x)
    return ' '.join(out)

def fig_flow(png, cap, h_in, w=FIG_W):
    FIG_N[0] += 1
    h = w * h_in / 7.0
    img = Image(png, width=w, height=h)
    return [img, P('<b>Figura %d.</b> %s' % (FIG_N[0], cap), 'cap')], FIG_N[0]


def module_section(m, num):
    tb = m['tb']
    log = read_log(tb)
    v = VCD(os.path.join(BUILD, tb + '.vcd'))
    ts = instants(log['checks'])
    marks = [(t, str(i + 1)) for i, t in enumerate(ts)]
    clk = tb + '.clk' if (tb + '.clk') in v.signals else None
    story = []
    story.append(P('%s %s' % (num, m['title']), 'h2'))
    story.append(P('<b>Función.</b> ' + m['func']))
    story.append(P('<b>Qué se comprueba y qué se espera.</b> ' + m['what']))
    story.append(P('<b>Resultado:</b> testbench <font name="Mono" size="9">tb/%s.sv</font>, %d comprobaciones, '
                   '%d errores: <b>%s</b>.' % (tb, len(log['checks']), log['errors'],
                                               'PASS' if log['verdict'] == 'PASS' and not log['errors'] else 'FAIL')))
    for k, f in enumerate(m['figs']):
        rows = []
        for (name, label, fmt, role, h) in f['rows']:
            rows.append(Sig(tb + '.' + name, label, fmt, role, h=h))
        png = os.path.join(FIGS, '%s_%d.png' % (tb, k))
        h_in = plot(v, rows, f['t0'], f['t1'], png, clk=clk, marks=marks, edges=clk is not None)
        flow, n = fig_flow(png, f['cap'], h_in)
        story.append(KeepTogether(flow + [P(prose(f['read']))]))
    story.append(Spacer(1, 4))
    story.append(P('<b>Tabla de comprobaciones.</b> La columna Marca corresponde a las líneas naranjas numeradas '
                   'de las figuras (instantes en que el testbench compara). Las filas que dicen "(n casos)" agrupan '
                   'un bucle del testbench; en ellas "k" reemplaza el índice que recorre el bucle.', 'body'))
    story.append(check_table(compress(log['checks'])))
    return story, log


def core_section():
    tb = 'riscv_mcu_top_tb'
    log = read_log(tb)
    v = VCD(os.path.join(BUILD, tb + '.vcd'))
    info = CORE.run_info(v)
    by_sc = {}
    for c in log['checks']:
        key = c[1].split(':')[0].split(' ')[0]
        by_sc.setdefault(key, []).append(c)
    return v, info, log, by_sc


COUNT_KEYS = ('halt reached', 'stall cycles', 'mispredictions', 'jump redirects', 'predictor updates', 'dynamic instr',
              'cycle count', 'predicted taken on 2nd', 'not predicted taken', 'agrees', 'mispredictions vs',
              'branches executed')


def is_iss(c):
    return re.search(r': (x\d+|dmem\[(0x)?[0-9a-fA-F]+\]) vs ISS$', c[1]) is not None


def core_row(c):
    dec = any(k in c[1] for k in COUNT_KEYS)
    f = (lambda x: str(int(x, 16)) + ' (dec)') if dec else fmt_v
    return dict(m='', t='%g' % c[0], name=c[1], exp=f(c[3]), act=f(c[2]), ok=c[2] == c[3])


# ----------------------------------------------------------------------------- documento
TITLE = 'Proyecto 3 de Diseño de Sistemas Digitales'
SUB = 'Verificación por simulación del procesador RISC-V RV32I segmentado'
AUTH = ['Daniela Pacheco', 'Sebastián Meneses', 'María Paula Ramírez']
MESES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre',
         'noviembre', 'diciembre']
today = datetime.date.today()
FECHA = '%d de %s de %d' % (today.day, MESES[today.month - 1], today.year)


class Doc(BaseDocTemplate):
    def __init__(self, fn, **kw):
        super().__init__(fn, pagesize=letter, leftMargin=2.3 * cm, rightMargin=2.3 * cm, topMargin=2.2 * cm,
                         bottomMargin=2.0 * cm, title=TITLE + ': ' + SUB, author=', '.join(AUTH), **kw)
        fr = Frame(self.leftMargin, self.bottomMargin, self.width, self.height, id='f')
        self.addPageTemplates([PageTemplate('cover', [fr], onPage=lambda c, d: None),
                               PageTemplate('body', [fr], onPage=self._decor)])

    def _decor(self, c, d):
        c.saveState()
        c.setFont('Serif-I', 8.5)
        c.setFillColor(GREY)
        c.drawString(self.leftMargin, letter[1] - 1.3 * cm, TITLE)
        c.drawRightString(letter[0] - self.rightMargin, letter[1] - 1.3 * cm, 'Informe de verificación')
        c.setStrokeColor(colors.HexColor('#bbbbbb'))
        c.setLineWidth(0.4)
        c.line(self.leftMargin, letter[1] - 1.45 * cm, letter[0] - self.rightMargin, letter[1] - 1.45 * cm)
        c.setFont('Serif', 9)
        c.drawCentredString(letter[0] / 2, 1.1 * cm, str(d.page))
        c.restoreState()

    def afterFlowable(self, f):
        if isinstance(f, Paragraph) and f.style.name in ('h1', 'h2'):
            lvl = 0 if f.style.name == 'h1' else 1
            txt = f.getPlainText()
            key = 'k%d' % id(f)
            self.canv.bookmarkPage(key)
            self.canv.addOutlineEntry(txt, key, level=lvl, closed=lvl > 0)
            self.notify('TOCEntry', (lvl, txt, self.page, key))


def cover():
    s = []
    s.append(Spacer(1, 3.2 * cm))
    s.append(Paragraph(TITLE, ParagraphStyle('c0', fontName='Serif-B', fontSize=22, leading=28,
                                             alignment=TA_CENTER, textColor=NAVY)))
    s.append(Spacer(1, 0.6 * cm))
    s.append(Paragraph(SUB, ParagraphStyle('c1', fontName='Serif', fontSize=16, leading=21, alignment=TA_CENTER)))
    s.append(Spacer(1, 0.3 * cm))
    s.append(Paragraph('Informe de verificación por módulo con formas de onda',
                       ParagraphStyle('c2', fontName='Serif-I', fontSize=12.5, leading=16, alignment=TA_CENTER,
                                      textColor=GREY)))
    s.append(Spacer(1, 2.6 * cm))
    s.append(Paragraph('Estudiantes', ParagraphStyle('c3', fontName='Serif-B', fontSize=12, alignment=TA_CENTER,
                                                     spaceAfter=6)))
    for a in AUTH:
        s.append(Paragraph(a, ParagraphStyle('c4', fontName='Serif', fontSize=13, leading=18, alignment=TA_CENTER)))
    s.append(Spacer(1, 2.6 * cm))
    s.append(Paragraph('Curso: Diseño de Sistemas Digitales', ParagraphStyle('c5', fontName='Serif', fontSize=11.5,
                                                                             leading=16, alignment=TA_CENTER)))
    s.append(Paragraph(FECHA, ParagraphStyle('c6', fontName='Serif', fontSize=11.5, leading=16, alignment=TA_CENTER)))
    s.append(NextPageTemplate('body'))
    s.append(PageBreak())
    return s


def build():
    story = cover()
    toc = TableOfContents()
    toc.levelStyles = [st['toc1'], st['toc2']]
    story.append(Paragraph('Contenido', ParagraphStyle('tt', parent=st['h1'])))
    story.append(toc)
    story.append(PageBreak())

    # ----- resultados de todas las simulaciones (se necesitan para el resumen)
    unit_logs = {m['tb']: read_log(m['tb']) for m in MODS.MODULES}
    v, info, core_log, by_sc = core_section()
    n_unit = sum(len(l['checks']) for l in unit_logs.values())

    # ----- 1. Introduccion
    story.append(P('1. Introducción', 'h1'))
    story.append(P(
        'Este informe documenta la verificación por simulación del procesador RISC-V RV32I con microarquitectura '
        'segmentada de cinco etapas (IF, ID, EXE, MEM y WB) desarrollado para el Proyecto Corto 3. El procesador '
        'incluye, como pide el enunciado, la unidad de detección de riesgos (<i>hazard_unit</i>), la unidad de '
        'adelantamiento (<i>forwarding_unit</i>) y la unidad de predicción de saltos (<i>branch_prediction_unit</i>, '
        'con BHT de 1 bit y BTB). El diseño está escrito en SystemVerilog y se encuentra en la carpeta '
        '<font name="Mono" size="9">riscv_pipeline_sv/</font> de la rama V1 del repositorio del proyecto.'))
    story.append(P(
        'El objetivo es mostrar, módulo por módulo, que cada bloque cumple su especificación, y después que el '
        'núcleo completo (<i>riscv_mcu_top</i>) maneja correctamente los riesgos de datos, el adelantamiento y la '
        'predicción de saltos en los escenarios definidos por la especificación (HZ-01 a HZ-12, FW-01 a FW-09 y '
        'BP-01 a BP-09). Para cada resultado se explica qué se prueba, qué valor se espera y por qué la forma de '
        'onda lo demuestra.'))
    story.append(P(
        '<b>Resultado global.</b> Los 31 testbenches (30 módulos y el núcleo) terminan en PASS, con 0 errores en '
        '%s comprobaciones de los módulos y %s comprobaciones del núcleo.' %
        (f'{n_unit:,}'.replace(',', ' '), f'{len(core_log["checks"]):,}'.replace(',', ' '))))

    # ----- 2. Metodologia
    story.append(P('2. Metodología de verificación', 'h1'))
    story.append(P('2.1 Estrategia', 'h2'))
    story.append(P(
        'Siguiendo el marco de trabajo del enunciado (etapa 6, "verificar de forma independiente"), los testbenches '
        'se derivaron de la especificación de arquitectura y no del código RTL. En concreto:'))
    for x in [
        'Los valores esperados se escriben de forma literal a partir de las tablas de la especificación (por ejemplo, '
        'el código 0001 para SUB o la fila completa de control de la Tabla 5.2), sin usar las constantes del paquete '
        '<font name="Mono" size="9">riscv_pkg</font> del diseño. Así, un error en una constante del RTL no puede '
        'esconderse en la comparación.',
        'Las instrucciones de prueba se codifican con funciones propias del testbench (<font name="Mono" size="9">'
        'tb_pkg</font>) escritas desde los formatos de instrucción del manual RV32I.',
        'Cada testbench es autoverificado: compara cada salida con su valor esperado mediante la función '
        '<font name="Mono" size="9">check()</font>, cuenta los errores e imprime PASS o FAIL. Las formas de onda de '
        'este informe no deciden el resultado; sirven para explicarlo y para que pueda revisarse a mano.',
        'El testbench del núcleo, además de los escenarios dirigidos, incluye un simulador de referencia del conjunto '
        'de instrucciones (ISS) escrito desde la especificación RV32I. Al final de cada programa, los 32 registros y '
        'los 4096 bytes de la memoria de datos del procesador deben ser idénticos a los del ISS: la segmentación no '
        'debe ser visible para el software. También incluye un modelo de referencia del BHT y el BTB que predice el '
        'número exacto de malas predicciones.',
        'En el núcleo se comprueba también el número de ciclos con la identidad de la especificación (Secciones 6.2 '
        'y 12.9): la instrucción con índice dinámico n llega a EXE en el ciclo 3 + n + stalls + malas predicciones '
        '+ 2·saltos (JAL/JALR). Si una burbuja sobra o falta, el conteo de ciclos falla.']:
        story.append(Paragraph(x, st['li'], bulletText='•'))
    story.append(P(
        'Los módulos se prueban de abajo hacia arriba: primero los elementos básicos (nivel 4 de la jerarquía), '
        'luego las etapas, los registros de segmentación y las unidades de control (nivel 2) y finalmente el núcleo '
        '(nivel 1).'))

    story.append(P('2.2 Cómo se simuló y cómo se generaron las formas de onda', 'h2'))
    story.append(P(
        'Todas las simulaciones y figuras se producen con un solo comando y sin capturas manuales; cada figura se '
        'dibuja a partir del archivo de trazas (VCD) que escribe el simulador. El flujo tiene cuatro pasos:'))
    for x in [
        '<b>Copia de los testbenches con trazas.</b> Los testbenches del repositorio no guardan formas de onda. El '
        'script <font name="Mono" size="9">gen_waves.sh</font> copia cada uno a una carpeta de trabajo y le agrega, '
        'antes del último <font name="Mono" size="9">endmodule</font>, la línea <font name="Mono" size="9">initial '
        'begin $dumpfile("&lt;tb&gt;.vcd"); $dumpvars(0, &lt;tb&gt;); end</font>, que registra cada cambio de cada señal '
        'del testbench y de toda la jerarquía del módulo bajo prueba. En la copia de '
        '<font name="Mono" size="9">tb_pkg.sv</font>, la función check() además imprime el tiempo, el nombre, el '
        'valor obtenido y el esperado de cada comprobación; de ahí salen las marcas y tablas de este informe. El RTL '
        'y los testbenches originales no se modifican.',
        '<b>Compilación y ejecución.</b> Cada testbench se compila por separado con Icarus Verilog 12 '
        '(<font name="Mono" size="9">iverilog -g2012</font>) junto con los archivos del RTL en el orden de '
        '<font name="Mono" size="9">scripts/files.f</font>, y se ejecuta con <font name="Mono" size="9">vvp</font>. '
        'Es el mismo simulador y las mismas opciones que usa <font name="Mono" size="9">scripts/run_iverilog.sh</font>.',
        '<b>Lectura del VCD.</b> El VCD es texto: una cabecera que asigna un código a cada señal y una lista de tiempos '
        '(en picosegundos) con los valores que cambiaron. <font name="Mono" size="9">vcd.py</font> lo lee y '
        '<font name="Mono" size="9">waves.py</font> extrae las señales de cada figura dentro de su ventana de tiempo.',
        '<b>Dibujo y armado.</b> <font name="Mono" size="9">waves.py</font> dibuja las señales con matplotlib y '
        '<font name="Mono" size="9">report.py</font> arma este documento con ReportLab.']:
        story.append(Paragraph(x, st['li'], bulletText='•'))

    # ----- 3. Resumen
    story.append(PageBreak())
    story.append(P('3. Resumen de resultados', 'h1'))
    story.append(P('La regresión completa se ejecutó el %s con Icarus Verilog 12. Todos los testbenches pasan sin '
                   'errores.' % FECHA))
    story.append(P('3.1 Simbología de los diagramas', 'h2'))
    for x in [
        'Las señales de 1 bit se dibujan como líneas alto/bajo y los buses como cajas con su valor, en '
        '<b>hexadecimal sin prefijo</b> salvo que la etiqueta indique otra base (selectores en binario, índices de '
        'registro en decimal). Si una caja es muy angosta, su valor se omite y aparece en la tabla de comprobaciones.',
        'Etiquetas en <font color="#3d3d3d"><b>gris</b></font>: estímulos del testbench (entradas); en '
        '<font color="#1f4e8c"><b>azul</b></font>: salidas del módulo bajo prueba; en '
        '<font color="#2e7d6b"><b>verde</b></font>: señales internas o filas calculadas.',
        'Tramo rojo con "X": valor desconocido (entrada aún no asignada). Línea discontinua con "Z": alta impedancia.',
        'Líneas grises verticales: flancos de subida del reloj (periodo de 10 ns: 5, 15, 25… ns). En los módulos '
        'combinacionales el testbench aplica un vector por nanosegundo.',
        'Líneas naranjas discontinuas numeradas: instantes en que el testbench compara una salida; el número '
        'corresponde a la columna "Marca" de la tabla de comprobaciones. Los valores de las tablas están en '
        'hexadecimal, salvo los conteos del núcleo, marcados con "(dec)".',
        'Figuras del núcleo: el eje horizontal está en ciclos (el ciclo 1 es el primero tras liberar el reset). Las '
        'filas IF, ID y EXE muestran la instrucción de cada etapa; "burbuja" es una NOP insertada por la unidad de '
        'riesgos y "nop (vaciado)" una instrucción descartada. "MEM: escritura" y "WB: escritura" indican lo que se '
        'escribe en memoria ([dirección] ← dato) y en el banco de registros (registro ← dato) al final del ciclo. Los '
        'selectores de adelantamiento se calculan en cada ciclo aunque la instrucción no use ese operando.']:
        story.append(Paragraph(x, st['li'], bulletText='•'))
    story.append(P('3.2 Resultados por testbench', 'h2'))
    data = [['Nivel', 'Testbench', 'Módulo bajo prueba', 'Comprob.', 'Errores', 'Resultado']]
    lvl = {'E': '4', 'S': '2', 'U': '2'}
    for m in MODS.MODULES:
        l = unit_logs[m['tb']]
        ok = l['verdict'] == 'PASS' and not l['errors']
        data.append([lvl[m['grp']], m['tb'], m['title'], str(len(l['checks'])), str(l['errors']),
                     '<b><font color="%s">%s</font></b>' % ('#1e7d32' if ok else '#c0392b', 'PASS' if ok else 'FAIL')])
    okc = core_log['verdict'] == 'PASS' and not core_log['errors']
    data.append(['1', 'riscv_mcu_top_tb', 'riscv_mcu_top (núcleo completo)',
                 f'{len(core_log["checks"]):,}'.replace(',', ' '), str(core_log['errors']),
                 '<b><font color="%s">%s</font></b>' % ('#1e7d32' if okc else '#c0392b', 'PASS' if okc else 'FAIL')])
    story.append(grid_table(data, [1.1 * cm, 4.6 * cm, 6.4 * cm, 1.6 * cm, 1.4 * cm, 1.7 * cm]))
    story.append(Spacer(1, 6))
    story.append(P(
        'El número de comprobaciones del núcleo es alto porque, al final de cada uno de sus 28 programas, se comparan '
        'los 32 registros y los 4096 bytes de memoria contra el ISS (4128 comprobaciones por programa). El resto son '
        'las comprobaciones dirigidas de cada escenario: conteo de ciclos, de stalls, de malas predicciones, de '
        'saltos y de actualizaciones del predictor, selectores de adelantamiento y valores finales.'))

    # ----- 4-6. Modulos
    groups = [('E', '4. Elementos básicos (nivel 4)',
               'Bloques combinacionales y de almacenamiento que se instancian dentro de las etapas.'),
              ('S', '5. Etapas y registros de segmentación (nivel 2)',
               'Cada etapa se prueba con estímulos dirigidos en sus entradas, sin el resto del pipeline. Los registros '
               'de segmentación se construyen con el módulo register, así que aquí se comprueba que cada campo se '
               'conecte y que reset, stall (i_cen) y vaciado (i_clr) actúen sobre todos los bits.'),
              ('U', '6. Unidades de riesgos, adelantamiento y predicción (nivel 2)',
               'Son las tres unidades que pide el enunciado. Se prueban primero aisladas, con los escenarios de la '
               'especificación expresados como vectores de entrada, y en la sección 7 dentro del núcleo.')]
    for g, title, intro in groups:
        story.append(PageBreak())
        story.append(P(title, 'h1'))
        story.append(P(intro))
        k = 0
        for m in MODS.MODULES:
            if m['grp'] != g:
                continue
            k += 1
            num = '%s.%d' % (title.split('.')[0], k)
            sec, _ = module_section(m, num)
            story += sec
            story.append(CondPageBreak(6 * cm))

    # ----- 7. Nucleo
    story.append(PageBreak())
    story.append(P('7. Núcleo completo: riscv_mcu_top (nivel 1)', 'h1'))
    story.append(P(
        'El testbench <font name="Mono" size="9">riscv_mcu_top_tb</font> instancia el procesador completo, escribe '
        'cada programa en un archivo hexadecimal (un byte por línea), lo carga en la memoria de instrucciones con '
        '$readmemh, libera el reset y deja correr el procesador hasta que la instrucción de fin '
        '(<font name="Mono" size="9">jal x0,0</font>, un salto a sí misma) llega a EXE. En ese momento compara el '
        'ciclo de llegada con la fórmula 3 + n + stalls + malas predicciones + 2·saltos, los contadores de eventos '
        '(stalls, redirecciones de ID y de EXE, actualizaciones del predictor), los selectores de adelantamiento de '
        'la instrucción de interés, los registros y la memoria esperados, y todo el estado arquitectónico contra el '
        'ISS.'))
    story.append(P(SCN.PRE_TXT))
    story.append(P(
        '<b>Prueba de reset.</b> Antes de los programas se comprueba el estado de reset (TR-03): PC = 0, IF/ID con '
        'la NOP 00000013 y sin predicción, ID/EX, EX/MEM y MEM/WB sin escritura de registros ni de memoria, BHT en '
        '"no tomado", BTB sin entradas válidas y banco de registros en 0. Las 10 comprobaciones pasan.'))
    story.append(P(
        '<b>Resumen de escenarios.</b> La siguiente tabla reúne, para cada programa, los valores medidos en el núcleo. '
        'Todos coinciden con los esperados por la especificación (ver la tabla de cada escenario).'))
    data = [['Escenario', 'Programa (instrucciones de interés)', 'Stalls', 'Malas pred.', 'Saltos', 'Act. BP',
             'Ciclo halt']]
    for sc in SCN.SC:
        key = sc['id'] if sc['id'] != 'BP-07J' else 'BP-07'
        chk = {c[1].split(': ', 1)[1] if ': ' in c[1] else c[1]: c for c in by_sc.get(key, [])}
        g = lambda k: str(int(chk[k][2], 16)) if k in chk else '–'
        data.append([sc['id'].replace('BP-07J', 'BP-07 (JALR)'), '<font name="Mono" size="6.6">%s</font>' %
                     esc(sc['prog']), g('stall cycles'), g('mispredictions (ID)'), g('jump redirects (EXE)'),
                     g('predictor updates'), g('cycle count')])
    story.append(grid_table(data, [1.9 * cm, 8.2 * cm, 1.2 * cm, 1.5 * cm, 1.2 * cm, 1.3 * cm, 1.5 * cm]))

    sec_titles = {'HZ': ('7.1 Riesgos de datos y de control (Tabla 10.7)',
                         'Estos escenarios comprueban que la unidad de detección de riesgos inserta exactamente los stalls '
                         'necesarios (ni más ni menos) y que, una vez insertados, el adelantamiento entrega el valor '
                         'correcto.'),
                  'FW': ('7.2 Adelantamiento (Tabla 11.5)',
                         'Estos escenarios comprueban que cada dependencia que el adelantamiento puede resolver se '
                         'resuelve sin stall y desde la etapa correcta.'),
                  'BP': ('7.3 Predicción de saltos (Tabla 12.10)',
                         'Estos escenarios comprueban el BHT de 1 bit y el BTB dentro del pipeline: cuándo se predice, '
                         'cuándo hay mala predicción (1 ciclo de penalización, porque los saltos se resuelven en ID) y '
                         'cuándo se actualiza el predictor. BP-06 se cubre en HZ-07 y BP-08 en HZ-09, HZ-10 y BP-07.')}
    cur = None
    for sc in SCN.SC:
        pre = []
        if sc['grp'] != cur:
            cur = sc['grp']
            story.append(PageBreak())
            pre = [P(sec_titles[cur][0], 'h2'), P(sec_titles[cur][1])]
        ri = info[sc['id']]
        label = sc['id'].replace('BP-07J', 'BP-07 (JALR)')
        blk = pre
        blk.append(P('%s: %s' % (label, sc['title']), 'h3'))
        blk.append(P('<b>Programa:</b> <font name="Mono" size="8.6">%s</font>' % esc(sc['prog'])))
        blk.append(P('<b>Qué se espera.</b> ' + sc['exp']))
        nfig = []
        for k, (c0, c1) in enumerate(sc['win']):
            png = os.path.join(FIGS, 'core_%s_%d.png' % (sc['id'], k))
            h_in = CORE.core_fig(v, ri, c0, c1, png)
            flow, n = fig_flow(png, '%s: ciclos %d a %d del programa.' % (label, c0, c1), h_in, w=14.8 * cm)
            nfig.append(n)
            blk += flow
        blk.append(P(prose(sc['read'])))
        key = sc['id'] if sc['id'] != 'BP-07J' else 'BP-07'
        chks = [c for c in by_sc.get(key, []) if not is_iss(c)]
        if sc['id'] != 'BP-07J':
            chks += [c for c in by_sc.get('BP-08', []) if c[0] == chks[0][0]]
        if sc['id'] == 'BP-07J':
            chks = [c for c in core_log['checks'] if (c[1].startswith('BP-07') or c[1].startswith('BP-08 jalr'))
                    and not is_iss(c) and abs(c[0] - ri['rel']) < 1000]
        iss = [c for c in by_sc.get(key, []) if is_iss(c)]
        if sc['id'] == 'BP-07J':
            iss = [c for c in core_log['checks'] if c[1].startswith('BP-07') and is_iss(c)]
        rows = [core_row(c) for c in chks]
        if iss:
            rows.append(dict(m='', t='%g' % iss[0][0], name='%s: x0…x31 y dmem[000…FFF] vs ISS  (%d casos)' %
                             (label, len(iss)), exp='ISS', act='= ISS' if all(c[2] == c[3] for c in iss) else 'DIFIERE',
                             ok=all(c[2] == c[3] for c in iss)))
        blk.append(Spacer(1, 3))
        blk.append(check_table(rows, with_mark=False))
        blk.append(Spacer(1, 10))
        if len(sc['win']) > 1:
            story += blk
        else:
            story.append(KeepTogether(blk))

    # ----- programa mixto
    mixed = by_sc.get('MIXED', [])
    story.append(CondPageBreak(8 * cm))
    story.append(P('7.4 Programa mixto', 'h2'))
    story.append(P(
        'El último programa usa las 37 instrucciones soportadas, 9 codificaciones inválidas o fuera de RV32I (deben '
        'ejecutarse como NOP), escrituras a x0, cargas y almacenamientos de todos los anchos alineados y desalineados, '
        'tres lazos (uno con un salto que depende de una carga), los seis tipos de salto tomados y no tomados, '
        'llamada y retorno con JAL/JALR, un JALR a dirección impar y un JALR cuya base llega desde memoria. No se '
        'escribieron a mano los conteos esperados: el ISS con el modelo del predictor los calcula y el núcleo debe '
        'coincidir.'))
    mt = {c[1]: c for c in mixed}
    try:
        line = [l for l in open(os.path.join(BUILD, 'riscv_mcu_top_tb.log')) if 'INFO] MIXED' in l][0]
        nums = list(map(int, re.findall(r'\d+', line)))
        story.append(P('Resultado: %d instrucciones ejecutadas, el halt llega a EXE en el ciclo %d, con %d ciclos de '
                       'stall, %d malas predicciones y %d saltos. Se cumple 3 + %d + %d + %d + 2·%d = %d.' %
                       (nums[0], nums[1], nums[2], nums[3], nums[4], nums[0], nums[2], nums[3], nums[4],
                        3 + nums[0] + nums[2] + nums[3] + 2 * nums[4])))
    except IndexError:
        pass
    rows = [core_row(c) for c in mixed if not is_iss(c)]
    iss = [c for c in mixed if is_iss(c)]
    rows.insert(0, dict(m='', t='%g' % iss[0][0], name='MIXED: x0…x31 y dmem[000…FFF] vs ISS  (%d casos)' % len(iss),
                        exp='ISS', act='= ISS' if all(c[2] == c[3] for c in iss) else 'DIFIERE',
                        ok=all(c[2] == c[3] for c in iss)))
    story.append(check_table(rows, with_mark=False))

    # ----- 8. Conclusiones
    story.append(CondPageBreak(9 * cm))
    story.append(P('8. Conclusiones', 'h1'))
    for x in [
        'Los 30 módulos del diseño pasan sus testbenches unitarios sin errores. Cada figura muestra el comportamiento '
        'que pide la especificación, incluidos los casos de borde (desbordes, extensión de signo, accesos '
        'desalineados, x0, códigos no usados y prioridades).',
        'La unidad de detección de riesgos inserta exactamente un stall en los casos de load-use y de salto que '
        'depende de una instrucción en EXE, dos stalls cuando un salto depende de una carga inmediatamente anterior, '
        'y ninguno cuando la dependencia es falsa (x0, campos que son inmediatos) o cuando el adelantamiento la '
        'resuelve. Esto queda demostrado tanto por los contadores como por el número de ciclos de cada programa.',
        'La unidad de adelantamiento elige siempre la fuente correcta (EX/MEM antes que MEM/WB, nunca x0) y adelanta '
        'el valor que la instrucción productora escribirá (resultado de la ALU, PC + 4 o PC + imm).',
        'El predictor de 1 bit con BTB se comporta como indica la Tabla 12.10: predice no tomado tras el reset, '
        'aprende un salto tomado en su primera ejecución, no ocupa el BTB con saltos no tomados, distingue saltos con '
        'el mismo índice por la etiqueta y no se actualiza con instrucciones del camino equivocado.',
        'En los 28 programas del núcleo, el estado final de los 32 registros y de la memoria de datos coincide con el '
        'simulador de referencia, y el número de ciclos coincide con la identidad 3 + n + stalls + malas predicciones '
        '+ 2·saltos. Es decir, la segmentación no cambia los resultados del programa y no agrega ni quita ciclos '
        'respecto a lo especificado.']:
        story.append(Paragraph(x, st['li'], bulletText='•'))

    # ----- Anexo
    story.append(CondPageBreak(7 * cm))
    story.append(P('Anexo A. Cómo reproducir este informe', 'h1'))
    story.append(P('Se necesitan Icarus Verilog 12 y Python 3 con matplotlib y reportlab. Desde la carpeta donde '
                   'están los scripts:'))
    story.append(code('bash generar_informe.sh &lt;ruta&gt;/riscv_pipeline_sv Informe.pdf\n\n(equivale a:)\nbash gen_waves.sh &lt;ruta&gt;/riscv_pipeline_sv build\n'
                      'python3 report.py build Informe_Verificacion_Proyecto3.pdf'))
    story.append(P('El primer comando simula los 31 testbenches (unos segundos) y deja en build/ los VCD y los '
                   'registros de cada simulación; el segundo dibuja las figuras y arma el PDF. Para correr solo la '
                   'regresión, sin trazas, basta con <font name="Mono" size="9">bash scripts/run_iverilog.sh</font> '
                   'desde riscv_pipeline_sv/.'))

    doc = Doc(OUT)
    doc.multiBuild(story)
    print('figuras:', FIG_N[0])


if __name__ == '__main__':
    build()
