"""Configuracion de figuras y textos por modulo (testbenches unitarios)."""
from disasm import disasm

ALU_OPS = {0: 'ADD', 1: 'SUB', 2: 'SLL', 3: 'SLT', 4: 'SLTU', 5: 'XOR', 6: 'SRL', 7: 'SRA',
           8: 'OR', 9: 'AND', 10: 'PASS_B'}
f_aluop = lambda n: ALU_OPS.get(n, format(n, '04b'))
f_mn = lambda n: disasm(n, short=True)
f_ins = lambda n: disasm(n).replace('\n', ' ')
IMM_SEL = {0: 'I', 1: 'S', 2: 'B', 3: 'U', 4: 'J'}
f_immsel = lambda n: IMM_SEL.get(n, format(n, '03b'))
LD = {0: 'B', 1: 'H', 2: 'W', 4: 'BU', 5: 'HU'}
f_f3ld = lambda n: LD.get(n, format(n, '03b'))


def S(name, label=None, fmt='hex', role='in', h=1.0):
    return (name, label, fmt, role, h)


MODULES = []


def M(**kw):
    MODULES.append(kw)


# =============================================================================
# Nivel 4: elementos basicos
# =============================================================================
M(tb='adder_tb', mod='adder', grp='E', title='adder (sumador)',
  func='Sumador combinacional de WIDTH bits (32 por defecto) sin acarreo de salida. Se usa para PC + 4 y '
       'para el sumador de destinos de saltos (PC + imm o rs1 + imm).',
  what='Se aplican seis pares de operandos, uno por nanosegundo, y se compara o_sum con el resultado '
       'esperado módulo 2<sup>WIDTH</sup>: el caso típico PC + 4, un acarreo que cruza al bit 12, la suma con '
       'un número negativo en complemento a 2, el desborde sin signo (FFFFFFFF + 1 = 0), el desborde con '
       'signo (7FFFFFFF + 1 = 80000000) y una segunda instancia con WIDTH = 8 para comprobar el parámetro.',
  figs=[dict(t0=0, t1=6.5, rows=[S('a', 'i_a'), S('b', 'i_b'), S('s', 'o_sum', role='out'),
                                 S('a8', 'i_a (W=8)'), S('b8', 'i_b (W=8)'), S('s8', 'o_sum (W=8)', role='out')],
             cap='adder: o_sum para cada par de operandos, incluida la vuelta módulo 2<sup>32</sup> y la instancia de 8 bits.',
             read=['De 0 a 1 ns, 0 + 4 = 4: es la suma PC + 4 que usa la etapa IF.',
                   'De 1 a 2 ns, FFC + 4 = 1000: el acarreo se propaga desde el bit 2 hasta el bit 12.',
                   'De 2 a 3 ns, 100 + FFFFFFF0 = F0: sumar FFFFFFF0 (−16 en complemento a 2) equivale a restar 16, '
                   'como ocurre con un desplazamiento negativo de salto.',
                   'De 3 a 5 ns, FFFFFFFF + 1 = 0 y 7FFFFFFF + 1 = 80000000: el resultado da la vuelta sin señal '
                   'de error, que es el comportamiento que pide RV32I (no hay excepciones por desborde).',
                   'Las filas de 8 bits están en X hasta 5 ns porque el testbench aún no las había asignado; en '
                   '5 ns, F0 + 20 = 10 (módulo 2<sup>8</sup>), lo que confirma que WIDTH cambia el ancho del sumador.'])])

M(tb='mux_tb', mod='mux', grp='E', title='mux (multiplexor parametrizable)',
  func='Multiplexor único reutilizado en todo el diseño. NUM_INPUTS puede ser 2, 3, 4 o 64; las entradas '
       'van en un arreglo empaquetado i_d (i_d[0] = d0). Un código de selección sin entrada devuelve d0.',
  what='Con d0 = AAAA0000, d1 = BBBB1111, d2 = CCCC2222 y d3 = DDDD3333 fijos, se recorre cada código de '
       'selección de las instancias 2:1, 3:1 y 4:1 (incluido el código 11 no usado del 3:1, que debe dar d0), '
       'y las 64 selecciones de la instancia 64:1 de 8 bits, cuya entrada k vale 3k + 1. La última prueba '
       'cambia d1 con la selección fija para comprobar que la salida sigue al dato.',
  figs=[dict(t0=0, t1=10.5, rows=[S('sel2', 'i_sel (2:1)', 'bin'), S('y2', 'o_y (2:1)', role='out'),
                                  S('sel3', 'i_sel (3:1)', 'bin'), S('y3', 'o_y (3:1)', role='out'),
                                  S('sel4', 'i_sel (4:1)', 'bin'), S('y4', 'o_y (4:1)', role='out')],
             cap='mux 2:1, 3:1 y 4:1: cada código de selección entrega su entrada.',
             read=['De 0 a 2 ns el 2:1 entrega AAAA0000 con i_sel = 0 y BBBB1111 con i_sel = 1.',
                   'De 2 a 6 ns el 3:1 recorre 00, 01, 10 y 11. Con 11, que no tiene entrada asociada, la salida '
                   'vuelve a AAAA0000 (d0), como define el diseño.',
                   'De 6 a 10 ns el 4:1 entrega d0, d1, d2 y d3 en orden, sin ningún valor X entre cambios.']),
        dict(t0=10, t1=42, rows=[S('sel64', 'i_sel (64:1)', 'dec'), S('y64', 'o_y (64:1)', 'dec', role='out')],
             cap='mux 64:1 de 8 bits (selecciones 0 a 31; las 32 restantes siguen igual).',
             read=['De 10 a 42 ns, cada nanosegundo i_sel avanza en 1 y o_y vale 3·sel + 1 (1, 4, 7, 10…), es decir, la entrada '
                   'seleccionada. Esta instancia es la que lee el BHT y el BTB, por eso se prueba con 64 entradas.'])])

M(tb='lsb_clear_tb', mod='lsb_clear', grp='E', title='lsb_clear (borrado del bit 0)',
  func='Pone en 0 el bit 0 del destino cuando i_clr = 1. Lo activa jump_branch_decoder solo para JALR, '
       'porque la especificación RV32I define el destino de JALR como (rs1 + imm) & ~1.',
  what='Cinco vectores: con i_clr = 0 el dato pasa intacto (impar y todo en 1); con i_clr = 1 un valor impar '
       'pierde el bit 0, uno par no cambia y FFFFFFFF pasa a FFFFFFFE.',
  figs=[dict(t0=0, t1=5.3, rows=[S('clr', 'i_clr'), S('d', 'i_data'), S('q', 'o_data', role='out')],
             cap='lsb_clear: solo cambia el bit 0 y solo con i_clr = 1.',
             read=['De 0 a 1 ns, i_clr = 0 y 41 pasa igual. De 1 a 2 ns, con i_clr = 1, 41 se convierte en 40.',
                   'De 2 a 3 ns, 40 (par) no cambia: el módulo no altera ningún otro bit.',
                   'De 3 a 5 ns, FFFFFFFF da FFFFFFFE con i_clr = 1 y FFFFFFFF con i_clr = 0.'])])

M(tb='register_tb', mod='register', grp='E', title='register (registro parametrizable)',
  func='Registro de WIDTH bits con reset asíncrono activo en bajo (al valor CLEAR_VALUE), habilitación '
       'i_cen, escritura i_wr, borrado síncrono i_clr y salida de tres estados i_rd. Es el bloque con el que '
       'se construyen el PC, todos los campos de los registros de segmentación y las entradas del BHT y el BTB.',
  what='Se prueban dos instancias: 32 bits con CLEAR_VALUE = 0 y 8 bits con CLEAR_VALUE = A5. Se espera: '
       'reset asíncrono al valor de borrado; carga solo en el flanco de subida con i_cen = i_wr = 1; retención '
       'si i_cen = 0 o i_wr = 0; i_clr síncrono y con prioridad sobre la carga, aun con i_cen = 0; '
       'salida en alta impedancia con i_rd = 0; y un reset a mitad de ciclo que actúa sin esperar al reloj.',
  figs=[dict(t0=0, t1=95, rows=[S('clk', 'clk'), S('rst_n', 'i_rst_n'), S('cen', 'i_cen'), S('wr', 'i_wr'),
                                S('clr', 'i_clr'), S('rd', 'i_rd'), S('d32', 'i_data (32)'),
                                S('q32', 'o_data (32)', role='out'), S('d8', 'i_data (8)'),
                                S('q8', 'o_data (8, CV=A5)', role='out')],
             cap='register: reset asíncrono, carga, retención, borrado síncrono y salida en alta impedancia.',
             read=['En 11 ns i_rst_n baja y las salidas pasan a 0 y A5 de inmediato, sin flanco: el reset es '
                   'asíncrono y cada instancia vuelve a su CLEAR_VALUE. En el flanco de 15 ns, aún en reset, '
                   'o_data no carga DEADBEEF.',
                   'En el flanco de 25 ns se carga 12345678 (y 3C en la de 8 bits). Aunque i_data cambia a '
                   'CAFE0000 en 30 ns, la salida no cambia hasta un flanco habilitado.',
                   'En los flancos de 35 ns (i_cen = 0) y 45 ns (i_wr = 0) el valor se mantiene en 12345678.',
                   'i_clr sube en 50 ns con i_cen = 0: la salida no cambia en ese instante (el borrado es '
                   'síncrono) y pasa a 0 / A5 en el flanco de 55 ns. En 75 ns i_clr gana a la carga de FFFFFFFF.',
                   'Entre 86 y 87 ns i_rd = 0 y la salida pasa a Z (línea discontinua). Al volver i_rd = 1 se ve otra '
                   'vez el valor guardado, A5A55A5A. En 92 ns un pulso de reset a mitad de ciclo borra el registro.'])])

M(tb='regfile_tb', mod='regfile', grp='E', title='regfile (banco de registros)',
  func='Banco de 32 registros de 32 bits con dos puertos de lectura combinacionales y uno de escritura '
       'síncrona en el flanco de subida. x0 vale siempre 0. Incluye el bypass escritura→lectura del mismo ciclo '
       '(si WB escribe el registro que ID está leyendo, la lectura devuelve el dato nuevo), excepto para x0. Con '
       'i_rs_rd = 0 los puertos de lectura quedan en alta impedancia.',
  what='Tras el reset se leen los 32 registros por ambos puertos (64 lecturas en 0). Luego se escriben x1 a x31 '
       'con valores distintos (10000000 + r·0101) y se leen de vuelta por los dos puertos. Después: escritura a x0 '
       'ignorada, escritura solo en el flanco, bypass en ambos puertos, sin bypass para otro registro ni con '
       'i_rd_wr = 0, sin bypass para x0, lectura en Z con i_rs_rd = 0 y reset asíncrono que borra todo.',
  figs=[dict(t0=0, t1=62, rows=[S('clk', 'clk'), S('rst_n', 'i_rst_n'), S('rs1', 'i_rs1', 'dec'),
                                S('rdata1', 'o_rdata1', role='out'), S('rs2', 'i_rs2', 'dec'),
                                S('rdata2', 'o_rdata2', role='out'), S('rd_wr', 'i_rd_wr'),
                                S('rd', 'i_rd', 'dec'), S('wdata', 'i_w_data')],
             cap='regfile: lectura de todos los registros tras el reset y primeras escrituras.',
             read=['El reset dura de 1 a 3 ns. De 3 a 35 ns el puerto 1 recorre x0…x31 y el puerto 2 x31…x0, uno por '
                   'nanosegundo: ambas salidas se quedan en 0 todo el tiempo.',
                   'Desde 40 ns comienza la escritura: i_rd = 1 con i_w_data = 10000101 e i_rd_wr = 1 se escribe en el '
                   'flanco de 45 ns, luego x2 = 10000202 en 55 ns, etc. (una escritura por ciclo hasta x31).']),
        dict(t0=372, t1=422, rows=[S('clk', 'clk'), S('rst_n', 'i_rst_n'), S('rs_rd', 'i_rs_rd'),
                                   S('rs1', 'i_rs1', 'dec'), S('rdata1', 'o_rdata1', role='out'),
                                   S('rs2', 'i_rs2', 'dec'), S('rdata2', 'o_rdata2', role='out'),
                                   S('rd_wr', 'i_rd_wr'), S('rd', 'i_rd', 'dec'), S('wdata', 'i_w_data')],
             cap='regfile: x0 fijo en 0, escritura en el flanco, bypass, alta impedancia y reset.',
             read=['Hasta 377 ns termina la relectura de x1…x31 (todas iguales al valor escrito; ver tabla).',
                   'Entre 380 y 385 ns se intenta escribir FFFFFFFF en x0; en 386 ns se lee x0 por ambos puertos y '
                   'la salida es 0.',
                   'En 390 ns se presenta x5 = ABCD0005 con i_rd_wr = 1. Antes del flanco, el puerto 1 lee x6 (sin '
                   'cambio); después del flanco de 395 ns, x5 ya vale ABCD0005.',
                   'En 400 ns se escribe x9 y a la vez se lee x9 por los dos puertos: ambos entregan 99990009 antes del '
                   'flanco. Es el bypass que permite que una instrucción en ID lea el valor que WB está escribiendo. '
                   'Con i_rs2 = 10 o con i_rd_wr = 0 no hay bypass.',
                   'Al escribir x0 con bypass activo (410 ns) la lectura sigue siendo 0. En 416 ns, con i_rs_rd = 0, '
                   'ambos puertos quedan en Z, y el pulso de reset de 419 ns deja x31 y x5 en 0.'])])

M(tb='imm_gen_tb', mod='imm_gen', grp='E', title='imm_gen (generador de inmediatos)',
  func='Extrae y extiende con signo el inmediato de la instrucción según i_imm_sel: I (000), S (001), B (010), '
       'U (011) y J (100). Los códigos 101–111 dan 0.',
  what='Las instrucciones se arman con los codificadores de tb_pkg, escritos desde los formatos del manual '
       'RV32I, no desde el RTL. Se prueban valores positivos, negativos y extremos de cada formato (por ejemplo '
       '−2048 en I y S, +4094 y −4096 en B, ±1 MiB en J, el bit 11 de B que se guarda en instr[7]), y los '
       'códigos de selección no usados.',
  figs=[dict(t0=0, t1=11, rows=[S('instr', 'i_instr', f_ins), S('sel', 'i_imm_sel', f_immsel),
                                S('imm', 'o_imm', role='out')],
             cap='imm_gen: formatos I, S y B.',
             read=['De 0 a 4 ns, formato I: 5, FFFFFFFB (−5), 7FF (2047) y FFFFF800 (−2048). El bit 31 de la '
                   'instrucción se copia en los 20 bits altos.',
                   'De 4 a 7 ns, formato S: el inmediato se arma con instr[31:25] e instr[11:7] (20, −8 y −2048).',
                   'De 7 a 11 ns, formato B: 8, −16, 4094 y −4096. El bit 0 siempre vale 0 porque los saltos son '
                   'múltiplos de 2.']),
        dict(t0=11, t1=21, rows=[S('instr', 'i_instr', f_ins), S('sel', 'i_imm_sel', f_immsel),
                                 S('imm', 'o_imm', role='out')],
             cap='imm_gen: bit 11 de B, formatos U y J, y selecciones no usadas.',
             read=['En 11 ns, beq con desplazamiento +2048 da 800: confirma que el bit 11 del inmediato B se toma de '
                   'instr[7].',
                   'De 12 a 14 ns, formato U: lui 0x12345 da 12345000 y auipc 0xFFFFF da FFFFF000 (los 12 bits bajos '
                   'en 0).',
                   'De 14 a 18 ns, formato J: 800, FFFFFFFC (−4), FFFFE (+1048574) y FFF00000 (−1048576), los '
                   'extremos de JAL.',
                   'De 18 a 21 ns, con i_imm_sel = 101, 110 y 111 y una instrucción todo en 1, la salida es 0.'])])

M(tb='main_decoder_tb', mod='main_decoder', grp='E', title='main_decoder (decodificador principal)',
  func='A partir de opcode, funct3 y funct7 genera las señales de control de la Tabla 5.2 de la especificación '
       '(reg_write, rs_rd, use_rs1, use_rs2, imm_sel, mem_write, mem_read, wb_sel, branch, jal, jalr). Valida '
       'la codificación (Tabla 5.3): cualquier instrucción no soportada se ejecuta como NOP (todas las señales en 0).',
  what='Se aplica una instrucción de cada una de las 37 soportadas y se compara el vector completo de 14 bits '
       'con la fila de la Tabla 5.2 escrita literalmente en el testbench. Después se aplican 20 codificaciones '
       'inválidas o fuera de RV32I base (FENCE, PAUSE, ECALL, EBREAK, opcode 0000000 y 1111111, funct3 '
       'reservados de LOAD/STORE/BRANCH/JALR, funct7 incorrecto en SLLI/SRLI y en R, y MUL de la extensión M), '
       'que deben dar la fila NOP.',
  figs=[dict(t0=t0, t1=t1, rows=[S('instr', 'instrucción', f_mn), S('reg_write', 'o_reg_write', role='out'),
                                 S('rs_rd', 'o_rs_rd', role='out'), S('use_rs1', 'o_use_rs1', role='out'),
                                 S('use_rs2', 'o_use_rs2', role='out'), S('imm_sel', 'o_imm_sel', f_immsel, role='out'),
                                 S('mem_write', 'o_mem_write', role='out'), S('mem_read', 'o_mem_read', role='out'),
                                 S('wb_sel', 'o_wb_sel', 'bin', role='out'), S('branch', 'o_branch', role='out'),
                                 S('jal', 'o_jal', role='out'), S('jalr', 'o_jalr', role='out')],
             cap=cap, read=rd)
        for (t0, t1, cap, rd) in [
            (0, 20, 'main_decoder: tipo R e I aritméticas.',
             ['De 0 a 10 ns, las 10 instrucciones R: reg_write = 1, use_rs1 = use_rs2 = 1, sin memoria, wb_sel = 00 '
              '(resultado de la ALU). Todas tienen la misma fila de control; la operación la decide alu_decoder.',
              'De 10 a 20 ns, las I aritméticas: use_rs2 baja a 0 (el campo rs2 contiene parte del inmediato) e '
              'imm_sel = I. Esto es lo que evita falsos riesgos en la unidad de detección (escenario HZ-11).']),
            (20, 38, 'main_decoder: cargas, almacenamientos, saltos condicionales, JAL, JALR, LUI y AUIPC.',
             ['De 20 a 25 ns, cargas: mem_read = 1 y wb_sel = 01 (dato de memoria). De 25 a 28 ns, almacenamientos: '
              'reg_write = 0, mem_write = 1 e imm_sel = S.',
              'De 28 a 34 ns, saltos condicionales: branch = 1, imm_sel = B, y no se escribe registro.',
              'En 34 ns JAL: jal = 1, wb_sel = 10 (PC + 4), imm_sel = J y rs_rd = 0 (no lee registros). En 35 ns '
              'JALR: jalr = 1 y sí lee rs1. En 36 ns LUI (imm_sel = U) y en 37 ns AUIPC con wb_sel = 11 '
              '(PC + imm).']),
            (38, 57, 'main_decoder: codificaciones inválidas o no soportadas (deben dar NOP).',
             ['Desde 38 ns todas las codificaciones son inválidas o no soportadas y todas las salidas quedan en 0: '
              'ninguna escribe registros ni memoria ni cambia el flujo. Así, una instrucción desconocida no puede '
              'corromper el estado del procesador (requisito FR-04).'])]])

M(tb='alu_decoder_tb', mod='alu_decoder', grp='E', title='alu_decoder (decodificador de la ALU)',
  func='Genera o_alu_ctrl (operación de la ALU, Tabla 5.4) y o_alu_src_b (0 = rs2, 1 = inmediato) a partir de '
       'opcode, funct3 y funct7. Los saltos condicionales usan SUB (la ALU solo genera las banderas) y LUI usa '
       'PASS_B. Las instrucciones inválidas y las que no usan la ALU dan ADD con src_b = 0.',
  what='Una instrucción de cada clase (42 vectores) con el código esperado escrito literalmente en el testbench '
       '(por ejemplo 0001 para SUB), de modo que un error en las constantes de riscv_pkg no se esconda. Se '
       'incluye ADDI con inmediato −1024 para confirmar que no se interpreta como "SUBI" aunque el bit 30 valga 1.',
  figs=[dict(t0=t0, t1=t1, rows=[S('instr', 'instrucción', f_mn), S('alu_ctrl', 'o_alu_ctrl', f_aluop, role='out'),
                                 S('alu_src_b', 'o_alu_src_b', role='out')], cap=cap, read=rd)
        for (t0, t1, cap, rd) in [
            (0, 21, 'alu_decoder: instrucciones R e I aritméticas.',
             ['De 0 a 10 ns las instrucciones R dan su operación (ADD, SUB, SLL…AND) con src_b = 0.',
              'De 10 a 20 ns las I dan la misma operación con src_b = 1. En 11 ns, ADDI −1024 sigue siendo ADD: '
              'funct7 solo distingue SUB/SRA en instrucciones R y SRAI en las I de desplazamiento (en 19 ns, SRAI → SRA).']),
            (21, 42, 'alu_decoder: memoria, saltos, LUI/AUIPC/JAL/JALR y no soportadas.',
             ['De 20 a 28 ns, cargas y almacenamientos: ADD con src_b = 1 (dirección = rs1 + imm).',
              'De 28 a 34 ns, los seis saltos: SUB con src_b = 0. El comparador de ID decide el salto; la ALU solo '
              'necesita las banderas.',
              'En 34 ns LUI = PASS_B con src_b = 1 (pasa el inmediato). AUIPC, JAL y JALR dan ADD con src_b = 0 '
              'porque su suma la hace el sumador de destinos, no la ALU. FENCE, ECALL, EBREAK y el opcode 1111111 '
              'también dan ADD / 0.'])]])

M(tb='alu_tb', mod='alu', grp='E', title='alu (unidad aritmético-lógica)',
  func='Calcula ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND y PASS_B según i_alu_ctrl (códigos no usados = ADD) '
       'y genera tres banderas independientes de la operación: o_alu_eq (a = b), o_alu_lt (a < b con signo) y '
       'o_alu_ltu (a < b sin signo).',
  what='Cada operación se prueba con valores típicos y de borde (0, −1, MAX = 7FFFFFFF, MIN = 80000000). Los '
       'desplazamientos usan solo b[4:0]. Al final se fija PASS_B y se comprueban las banderas con cinco pares, '
       'para mostrar que no dependen de la operación seleccionada.',
  figs=[dict(t0=0, t1=13, rows=[S('ctrl', 'i_alu_ctrl', f_aluop), S('a', 'i_a'), S('b', 'i_b'),
                                S('y', 'o_result', role='out')],
             cap='alu: ADD, SUB, SLL, SLT y SLTU con valores de borde.',
             read=['De 0 a 3 ns, ADD: 3 + 4 = 7, FFFFFFFF + 1 = 0 y MAX + 1 = MIN (vuelta sin excepción).',
                   'De 3 a 5 ns, SUB: 3 − 4 = FFFFFFFF y MIN − 1 = MAX.',
                   'De 5 a 7 ns, SLL: 1 << 31 = 80000000, y 1 << 24 (hexadecimal, 36 decimal) = 10, porque solo se usan '
                   'los 5 bits bajos (36 mód 32 = 4).',
                   'De 7 a 10 ns, SLT compara con signo: −1 < 1 da 1, 1 < −1 da 0, MIN < MAX da 1. De 10 a 13 ns, SLTU '
                   'compara sin signo: 1 < FFFFFFFF da 1, FFFFFFFF < 1 da 0 y 5 < 5 da 0.']),
        dict(t0=13, t1=29.3, rows=[S('ctrl', 'i_alu_ctrl', f_aluop), S('a', 'i_a'), S('b', 'i_b'),
                                   S('y', 'o_result', role='out'), S('eq', 'o_alu_eq', role='out'),
                                   S('lt', 'o_alu_lt', role='out'), S('ltu', 'o_alu_ltu', role='out')],
             cap='alu: XOR, desplazamientos, OR, AND, PASS_B, códigos no usados y banderas.',
             read=['En 13 ns XOR. De 14 a 16 ns SRL rellena con ceros (MIN >> 31 = 1). De 16 a 19 ns SRA replica el '
                   'signo: MIN >> 31 = FFFFFFFF, −16 >> 2 = −4, y un positivo se desplaza como SRL.',
                   'De 19 a 22 ns OR, AND y PASS_B (entrega b: 12345000, como en LUI). De 22 a 24 ns los códigos 1011 '
                   'y 1111 suman (10 + 20 = 30 = 1E).',
                   'De 24 a 29 ns la operación queda en PASS_B y solo cambian las banderas: 5 vs 5 → eq; −1 vs 1 → lt '
                   'pero no ltu; 1 vs −1 → ltu pero no lt; MIN vs MAX → lt; 0 vs 1 → lt y ltu. Son exactamente las '
                   'condiciones que necesitan BEQ/BNE, BLT/BGE y BLTU/BGEU.'])])

M(tb='branch_cmp_tb', mod='branch_cmp', grp='E', title='branch_cmp (comparador de saltos en ID)',
  func='Comparador combinacional que resuelve los saltos condicionales en la etapa ID: o_eq, o_lt (con signo) '
       'y o_ltu (sin signo). Adelantar la resolución a ID reduce la penalización por mala predicción a un ciclo.',
  what='Ocho pares de operandos, incluidos los casos en que la comparación con signo y sin signo dan resultados '
       'opuestos (−1 vs 1, MIN vs MAX).',
  figs=[dict(t0=0, t1=8.3, rows=[S('a', 'i_a'), S('b', 'i_b'), S('eq', 'o_eq', role='out'),
                                 S('lt', 'o_lt', role='out'), S('ltu', 'o_ltu', role='out')],
             cap='branch_cmp: banderas de igualdad, menor con signo y menor sin signo.',
             read=['En 0–1 ns, 7 vs 7 solo activa eq; en 1–2 ns, 0 vs 1 activa lt y ltu.',
                   'En 2–3 ns, FFFFFFFF vs 1: con signo es −1 < 1 (lt = 1) pero sin signo es el mayor número (ltu = 0). '
                   'En 3–4 ns ocurre lo contrario.',
                   'En 4–6 ns, MIN vs MAX y MAX vs MIN repiten esa diferencia en los extremos; en 6–7 ns, −2 < −1 en '
                   'ambos sentidos; en 7–8 ns, 0 vs 0 solo activa eq.'])])

M(tb='jump_branch_decoder_tb', mod='jump_branch_decoder', grp='E',
  title='jump_branch_decoder (decisión de salto)',
  func='Decide si se toma el salto (o_pc_sel) a partir de branch, jal, jalr, funct3 y las banderas eq/lt/ltu, '
       'y activa o_clr (borrado del bit 0) solo para JALR. Se instancia en ID (saltos condicionales) y en EXE '
       '(JAL/JALR).',
  what='Recorrido exhaustivo: los 8 valores de funct3 por las 8 combinaciones de banderas con branch = 1 (64 '
       'casos, comparados con la tabla de condiciones de RV32I: BEQ = eq, BNE = ¬eq, BLT = lt, BGE = ¬lt, BLTU = '
       'ltu, BGEU = ¬ltu, y funct3 010/011 nunca saltan). Luego 8 casos con branch = 0 y banderas en 1 (no debe '
       'saltar), y JAL (pc_sel = 1, clr = 0) y JALR (pc_sel = 1, clr = 1).',
  figs=[dict(t0=0, t1=74.5, rows=[S('funct3', 'i_funct3', 'bin'), S('branch', 'i_branch'), S('eq', 'i_alu_eq'),
                                  S('lt', 'i_alu_lt'), S('ltu', 'i_alu_ltu'), S('jal', 'i_jal'), S('jalr', 'i_jalr'),
                                  S('pc_sel', 'o_pc_sel', role='out'), S('clr', 'o_clr', role='out')],
             cap='jump_branch_decoder: las 64 combinaciones de funct3 y banderas, sin salto, JAL y JALR.',
             read=['Cada bloque de 8 ns tiene un funct3 fijo y las banderas cuentan de 000 a 111 (ltu es el bit que '
                   'cambia cada nanosegundo).',
                   'De 0 a 8 ns, con funct3 = 000 (BEQ), pc_sel copia eq; de 8 a 16 ns, con 001 (BNE), pc_sel es el '
                   'inverso de eq.',
                   'De 16 a 32 ns, funct3 = 010 y 011 no son saltos válidos y pc_sel se queda en 0.',
                   'De 32 a 64 ns, 100 (BLT) copia lt, 101 (BGE) es su inverso, 110 (BLTU) copia ltu y 111 (BGEU) es '
                   'su inverso, cada uno durante 8 ns.',
                   'De 64 a 72 ns branch = 0 con todas las banderas en 1: no hay salto. En 72 ns JAL da pc_sel = 1 con '
                   'clr = 0 y en 73 ns JALR da pc_sel = 1 con clr = 1.'])])

M(tb='mem_tb', mod='mem', grp='E', title='mem (memoria de instrucciones y de datos)',
  func='Memoria de 4 KiB direccionada por bytes (arreglo mem_array), usada como memoria de instrucciones y de '
       'datos. Lectura combinacional de 4 bytes en orden little-endian; escritura síncrona de 1, 2 o 4 bytes según '
       'i_mode (00 byte, 01 media palabra, 10 palabra); el modo 11 no escribe y la lectura queda en Z. Admite '
       'accesos no alineados y la dirección da la vuelta en 4 KiB.',
  what='Se limpia una zona de trabajo y se comprueba: orden little-endian, que SB y SH solo modifiquen sus '
       'bytes (también desalineados), SW desalineado, que la lectura no dependa del modo, el modo 11, la salida '
       'en Z con i_rd = 0, que la escritura ocurra solo en el flanco, la vuelta de dirección en FFE y la carga '
       'inicial con $readmemh (un byte por línea).',
  figs=[dict(t0=335, t1=419, rows=[S('clk', 'clk'), S('wr', 'i_wr'), S('rd', 'i_rd'), S('mode', 'i_mode', 'bin'),
                                   S('addr', 'i_addr'), S('wdata', 'i_wdata'), S('rdata', 'o_rdata', role='out')],
             cap='mem: little-endian, escrituras parciales y desalineadas, modo 11, Z y vuelta de dirección.',
             read=['La figura empieza después de limpiar la zona de trabajo (0–335 ns).',
                   'En el flanco de 345 ns se escribe 11223344 en 010 (modo 10). Al leer en 010 se obtiene 11223344 y '
                   'leyendo en 011 (desalineado) se obtiene 00112233: el byte bajo está en la dirección menor.',
                   'En 355 ns, SB en 021 con dato AABBCCDD escribe solo DD: la palabra en 020 queda 0000DD00. En 365 ns, '
                   'SH en 033 escribe 78 en 033 y 56 en 034 (cruza el límite de palabra).',
                   'En 375 ns, SW en 041 escribe DEADBEEF desalineado y se lee igual en 041. Con modos 00 y 01 la lectura '
                   'sigue devolviendo 4 bytes: la extensión la hace load_ext después.',
                   'En el flanco de 395 ns, con modo 11, la escritura de FFFFFFFF se ignora (en 396 ns se lee 0); en 397 ns la '
                   'lectura en modo 11 da Z, y en 398 ns también da Z con i_rd = 0.',
                   'En 400 ns se presenta 5A5A5A5A en 060: no aparece antes del flanco y sí después del de 405 ns. En 415 ns, SW '
                   'en FFE escribe FE en 000 y CA en 001: la dirección da la vuelta. En 417 ns se lee la palabra cargada con '
                   '$readmemh (00A00513).'])])

M(tb='byte_selector_tb', mod='byte_selector', grp='E', title='byte_selector (ancho del acceso a memoria)',
  func='Traduce funct3 de LOAD/STORE al modo de la memoria: 00 byte (LB, LBU, SB), 01 media palabra (LH, LHU, SH) '
       'y 10 palabra (LW, SW).',
  what='Los cinco valores de funct3 que usan las cargas y almacenamientos.',
  figs=[dict(t0=0, t1=5.3, rows=[S('funct3', 'i_funct3', 'bin'), S('mode', 'o_mode', 'bin', role='out')],
             cap='byte_selector: modo de memoria para cada funct3.',
             read=['De 0 a 5 ns, un funct3 por nanosegundo: 000 → 00, 001 → 01, 010 → 10, 100 → 00 y 101 → 01. LBU y LHU usan el mismo ancho que LB y LH; '
                   'la diferencia (extensión con o sin signo) la hace load_ext.'])])

M(tb='load_ext_tb', mod='load_ext', grp='E', title='load_ext (extensión de cargas)',
  func='Toma los 4 bytes leídos y entrega el valor de la carga: LB/LH con extensión de signo, LBU/LHU con '
       'ceros, LW sin cambios. Un funct3 no usado deja pasar la palabra.',
  what='Cada tipo de carga con el bit de signo en 1 y en 0 (por ejemplo 80 y 7F para bytes, 8001 y 7FFF para '
       'medias palabras).',
  figs=[dict(t0=0, t1=10.3, rows=[S('funct3', 'i_funct3', f_f3ld), S('rdata', 'i_rdata'),
                                  S('ldata', 'o_load_data', role='out')],
             cap='load_ext: extensión con signo y sin signo.',
             read=['En 0–2 ns, LB: 80 da FFFFFF80 y 7F da 7F. En 2–4 ns, LH: 8001 da FFFF8001 y 7FFF da 7FFF.',
                   'En 4–5 ns, LW pasa 87654321 completo.',
                   'En 5–9 ns, LBU y LHU rellenan con ceros: 80 da 80 y 8001 da 8001, aunque el bit alto esté en 1.',
                   'En 9–10 ns, funct3 = 011 pasa la palabra.'])])

M(tb='next_pc_ctrl_tb', mod='next_pc_ctrl', grp='E', title='next_pc_ctrl (selección del siguiente PC)',
  func='Elige la fuente del siguiente PC con prioridad: redirección de EXE (JAL/JALR, 11) > redirección de ID '
       '(salto mal predicho, 10) > predicción del BPU (01) > PC + 4 (00).',
  what='Las 8 combinaciones de las tres entradas, comparadas con la prioridad de la especificación.',
  figs=[dict(t0=0, t1=8.3, rows=[S('exe_r', 'i_exe_redirect'), S('id_r', 'i_id_redirect'), S('pred', 'i_pred_taken'),
                                 S('sel', 'o_npc_sel', 'bin', role='out')],
             cap='next_pc_ctrl: prioridad EXE > ID > predicción > PC + 4.',
             read=['De 0 a 4 ns no hay redirección de EXE: con todo en 0 sale 00, con solo predicción 01, y con '
                   'i_id_redirect = 1 sale 10 aunque haya predicción.',
                   'De 4 a 8 ns i_exe_redirect = 1 y la salida es 11 sin importar las otras dos. La instrucción en EXE '
                   'es la más antigua, por eso su redirección tiene la prioridad más alta.'])])

M(tb='branch_check_tb', mod='branch_check', grp='E', title='branch_check (verificación de la predicción)',
  func='Compara la predicción hecha en IF con el resultado real calculado en ID. Pide redirección si se predijo '
       'no tomado y se tomó, si se predijo tomado y no se tomó, o si se tomó pero hacia otro destino. Solo actúa '
       'si i_valid = 1.',
  what='Las cuatro combinaciones predicción/resultado, el caso de destino distinto, una instrucción que no es '
       'salto pero tuvo acierto en el BTB (debe redirigir a PC + 4), y tres casos con i_valid = 0.',
  figs=[dict(t0=0, t1=9.3, rows=[S('valid', 'i_valid'), S('actual', 'i_actual_taken'), S('pred', 'i_pred_taken'),
                                 S('pred_target', 'i_pred_target'), S('br_target', 'i_br_target'),
                                 S('redirect', 'o_redirect', role='out')],
             cap='branch_check: redirección ante cada tipo de mala predicción.',
             read=['0–1 ns: predicción NT y resultado NT, sin redirección. 1–2 ns: NT predicho y salto tomado, '
                   'redirección.',
                   '2–3 ns: tomado y predicho tomado con el mismo destino (100), sin redirección. 3–4 ns: mismo caso '
                   'pero el destino predicho es 104: hay redirección.',
                   '4–5 ns: predicho tomado y no tomado, redirección. 5–6 ns: instrucción que no es salto con acierto '
                   'en el BTB, también redirige.',
                   '6–9 ns: con i_valid = 0 (burbuja o instrucción anulada) nunca hay redirección.'])])

M(tb='bht_tb', mod='bht', grp='E', title='bht (tabla de historia de saltos)',
  func='Tabla de 64 entradas de 1 bit (2<sup>IDX_W</sup>), indexada con pc[7:2]. Guarda si el salto se tomó la '
       'última vez (regla "última vez", Tabla 12.3). Lectura combinacional, escritura en el flanco de subida, '
       'reset a "no tomado".',
  what='Tras el reset se leen las 64 entradas (todas en 0). Luego: escribir "tomado" en la entrada 10 sin '
       'afectar 9 y 11; i_wr_en = 0 no escribe; una lectura de la entrada que se está escribiendo devuelve el valor '
       'anterior hasta el flanco; la regla última vez sobrescribe; la entrada 63; una instancia con IDX_W = 2; y '
       'reset que vuelve a borrar.',
  figs=[dict(t0=66, t1=121, rows=[S('clk', 'clk'), S('rst_n', 'i_rst_n'), S('wr_en', 'i_wr_en'),
                                  S('wr_idx', 'i_wr_idx', 'dec'), S('wr_taken', 'i_wr_taken'),
                                  S('rd_idx', 'i_rd_idx', 'dec'), S('taken', 'o_taken', role='out'),
                                  S('wr_en4', 'i_wr_en (IDX_W=2)'), S('wr_idx4', 'i_wr_idx (IDX_W=2)', 'dec'),
                                  S('rd_idx4', 'i_rd_idx (IDX_W=2)', 'dec'), S('taken4', 'o_taken (IDX_W=2)', role='out')],
             cap='bht: escritura de una entrada, lectura del valor anterior y regla "última vez".',
             read=['De 3 a 67 ns (antes de la figura) se leyeron las 64 entradas tras el reset: todas "no tomado".',
                   'En el flanco de 75 ns se escribe tomado en la entrada 10. En 76–79 ns se leen 10 (1), 11 (0) y 9 (0): '
                   'solo cambió la entrada indicada.',
                   'En el flanco de 85 ns i_wr_en = 0 con índice 20: la entrada 20 sigue en 0.',
                   'En 90 ns se escribe "no tomado" en la entrada 10 mientras se lee: o_taken sigue en 1 hasta el flanco '
                   'de 95 ns y luego baja a 0. La lectura del mismo ciclo ve el valor anterior y la historia se '
                   'sobrescribe con el último resultado.',
                   'En 105 ns se escribe la entrada 63, y en 115 ns la entrada 3 de la instancia de 4 entradas (la 2 '
                   'sigue en 0). El pulso de reset de 118 ns borra la entrada 63.'])])

M(tb='btb_tb', mod='btb', grp='E', title='btb (buffer de destinos de saltos)',
  func='Tabla de 64 entradas indexada con pc[7:2]; cada entrada guarda valid, una etiqueta pc[11:8] y el '
       'destino de 32 bits. o_hit = 1 solo si la entrada es válida y la etiqueta coincide. Escritura en el flanco.',
  what='Las 64 entradas fallan tras el reset y valid_array = 0. Luego: escribir (índice 5, etiqueta A, destino A40) '
       'y obtener acierto con esa etiqueta, fallo con otra etiqueta o en otra entrada; lectura del mismo ciclo con '
       'el valor anterior; sobrescritura con nueva etiqueta y destino; i_wr_en = 0; y reset.',
  figs=[dict(t0=66, t1=100, rows=[S('clk', 'clk'), S('rst_n', 'i_rst_n'), S('wr_en', 'i_wr_en'),
                                  S('wr_idx', 'i_wr_idx', 'dec'), S('wr_tag', 'i_wr_tag'), S('wr_target', 'i_wr_target'),
                                  S('rd_idx', 'i_rd_idx', 'dec'), S('rd_tag', 'i_rd_tag'), S('hit', 'o_hit', role='out'),
                                  S('target', 'o_target', role='out')],
             cap='btb: acierto solo con etiqueta igual, sobrescritura y reset.',
             read=['Antes de la figura se comprobó que las 64 entradas fallan tras el reset.',
                   'En el flanco de 75 ns se escribe la entrada 5 con etiqueta A y destino A40. En 76 ns la lectura '
                   '(5, A) da hit = 1 y o_target = A40; en 77 ns (5, B) falla por etiqueta y en 78 ns (6, A) falla por '
                   'índice.',
                   'En 80 ns se busca (5, 3) mientras se escribe esa entrada con etiqueta 3: hit sigue en 0 hasta el '
                   'flanco de 85 ns y luego pasa a 1 con el destino nuevo 310. La etiqueta vieja A ya no acierta.',
                   'En el flanco de 95 ns i_wr_en = 0 no escribe la entrada 40, y el reset de 97 ns invalida la '
                   'entrada 5 (hit = 0).'])])

# =============================================================================
# Nivel 2: etapas y registros de segmentacion
# =============================================================================
M(tb='if_stage_tb', mod='if_stage', grp='S', title='if_stage (etapa de búsqueda)',
  func='Contiene el PC (register), el sumador PC + 4, next_pc_ctrl, el mux 4:1 del siguiente PC y la memoria '
       'de instrucciones. Con i_pc_en = 0 el PC se congela (stall).',
  what='La memoria se carga con $readmemh con un patrón conocido (byte k = 7k + 1), así que la instrucción '
       'esperada en cualquier PC se puede calcular. Se comprueba: PC = 0 tras el reset; avance secuencial; '
       'congelamiento con pc_en = 0; salto al destino predicho; prioridad EXE > ID > predicción; búsqueda '
       'desalineada (102); búsqueda en FFC y vuelta en 1000; y reset asíncrono.',
  figs=[dict(t0=0, t1=121, rows=[S('clk', 'clk'), S('rst_n', 'i_rst_n'), S('pc_en', 'i_pc_en'),
                                 S('pred_taken', 'i_pred_taken'), S('pred_target', 'i_pred_target'),
                                 S('id_redirect', 'i_id_redirect'), S('exe_redirect', 'i_exe_redirect'),
                                 S('exe_target', 'i_exe_target'), S('pc', 'o_pc', role='out'),
                                 S('pc_plus4', 'o_pc_plus4', role='out'), S('instr', 'o_instr', role='out')],
             cap='if_stage: secuencia del PC y prioridad de las redirecciones.',
             read=['El destino predicho es 40, el de ID es 80 (constante, no se dibuja) y el de EXE es 100.',
                   'Tras el reset el PC es 0 y o_instr = 160F0801, los bytes 01, 08, 0F y 16 de las direcciones 0 a 3 leídos '
                   'en little-endian. En los flancos de 15 y 25 ns el PC pasa a 4 y 8.',
                   'En 35 ns pc_en = 0 y el PC se queda en 8. En 45 ns, con predicción, el PC salta a 40.',
                   'En 55 ns hay predicción y redirección de ID: gana ID (80). En 65 ns están las tres: gana EXE (100). '
                   'En 75 y 85 ns cada redirección sola lleva a 80 y a 100.',
                   'En 95 ns el destino de EXE es 102: el PC toma 102 y se busca desde ese byte (sin excepción, OI-07). '
                   'En 105 ns se salta a FFC y en 115 ns el PC llega a 1000; la memoria usa solo 12 bits, así que lee '
                   'la dirección 000 (o_instr vuelve a ser 160F0801). En 118 ns el reset asíncrono devuelve el PC a 0.'])])

M(tb='if_id_reg_tb', mod='if_id_reg', grp='S', title='if_id_reg (registro IF/ID)',
  func='Registro de segmentación entre IF y ID: instrucción, PC, PC + 4, bit de predicción y destino predicho. '
       'Con reset o i_clr (vaciado) la instrucción pasa a NOP (00000013) y los demás campos a 0; con i_cen = 0 '
       'mantiene su valor (stall). El vaciado tiene prioridad sobre el stall.',
  what='Reset, carga, retención con cen = 0, vaciado con cen = 0 (el vaciado gana), carga después del vaciado '
       'y vaciado con cen = 1. En cada caso se comparan los cinco campos.',
  figs=[dict(t0=0, t1=58, rows=[S('clk', 'clk'), S('rst_n', 'i_rst_n'), S('cen', 'i_cen'), S('clr', 'i_clr'),
                                S('i_instr', 'i_instr'), S('i_pc', 'i_pc'), S('i_ptk', 'i_pred_taken'),
                                S('o_instr', 'o_instr', role='out'), S('o_pc', 'o_pc', role='out'),
                                S('o_pc4', 'o_pc_plus4', role='out'), S('o_ptk', 'o_pred_taken', role='out'),
                                S('o_ptgt', 'o_pred_target', role='out')],
             cap='if_id_reg: NOP en reset y vaciado, carga y stall.',
             read=['Con el reset (1–10 ns) la salida es la NOP 00000013 con PC 0, aunque la entrada sea 00A00513.',
                   'En el flanco de 15 ns se captura la instrucción 00A00513 de PC 20, PC + 4 = 24 y predicción '
                   'tomada con destino 80.',
                   'En 25 ns, con i_cen = 0, la entrada cambia a 11111111 / 40 pero la salida no: así se congela ID '
                   'durante un stall.',
                   'En 35 ns i_cen = 0 e i_clr = 1: la salida pasa a NOP. Esto es lo que ocurre cuando una '
                   'redirección coincide con un stall: la instrucción del camino equivocado se descarta.',
                   'En 45 ns se carga 00400093 (PC 44) y en 55 ns un vaciado con cen = 1 vuelve a dar NOP.'])])

M(tb='id_stage_tb', mod='id_stage', grp='S', title='id_stage (etapa de decodificación)',
  func='Decodifica la instrucción (main_decoder, alu_decoder, imm_gen), lee el banco de registros, resuelve los '
       'saltos condicionales (branch_cmp con operandos adelantados desde EX/MEM, sumador PC + imm, '
       'jump_branch_decoder, branch_check) y genera la redirección de ID y la actualización del predictor.',
  what='Primero se escriben x1 = 5, x2 = 5, x3 = 7, x5 = FFFFFFFF y x6 = 1 por el puerto de WB. Luego: campos '
       'y control de un ADD; bypass desde WB; x0; LW y JALR; las combinaciones de la Tabla 12.5 (tomado/no tomado '
       'contra predicho/no predicho y destino distinto); comparaciones con signo y sin signo; que un stall o una '
       'redirección de EXE bloqueen la resolución y la actualización; el adelantamiento EX/MEM → comparador; '
       'una instrucción que no es salto con acierto en el BTB; y una NOP.',
  figs=[dict(t0=56, t1=73, rows=[S('instr', 'i_instr', f_mn), S('pc', 'i_pc'), S('pred_taken', 'i_pred_taken'),
                                 S('pred_target', 'i_pred_target'), S('wb_reg_write', 'i_wb_reg_write'),
                                 S('rs1_data', 'o_rs1_data', role='out'), S('rs2_data', 'o_rs2_data', role='out'),
                                 S('branch', 'o_branch', role='out'), S('id_redirect', 'o_id_redirect', role='out'),
                                 S('id_redirect_pc', 'o_id_redirect_pc', role='out'),
                                 S('bp_update', 'o_bp_update', role='out'), S('bp_taken', 'o_bp_taken', role='out')],
             cap='id_stage: lectura de registros, bypass y resolución de BEQ/BNE contra la predicción.',
             read=['En 56 ns entra add x4,x1,x3 en PC 10: rs1_data = 5 y rs2_data = 7, sin redirección ni '
                   'actualización (no es salto).',
                   'En 58 ns WB escribe 99 en x3 en el mismo ciclo y rs2_data muestra 99 de inmediato (bypass); al '
                   'quitar la escritura vuelve a 7.',
                   'Desde 63 ns, beq x1,x2 (5 = 5, tomado) en PC 40 con destino 50. Sin predicción: redirección a 50 y '
                   'actualización con tomado. Con predicción tomada a 50: sin redirección pero sí actualización. Con '
                   'predicción a 60 (destino incorrecto): redirección.',
                   'Desde 67 ns, bne x1,x2 no se toma. Con predicción tomada, redirige a PC + 4 = 44; sin predicción, '
                   'no hay redirección. bp_update vale 1 en todos los saltos: el predictor siempre aprende el resultado.']),
        dict(t0=69, t1=89, rows=[S('instr', 'i_instr', f_mn), S('pc', 'i_pc'), S('pred_taken', 'i_pred_taken'),
                                 S('stall', 'i_stall'), S('exe_redirect', 'i_exe_redirect'),
                                 S('fwd_br_a', 'i_fwd_br_a'), S('fwd_br_b', 'i_fwd_br_b'),
                                 S('mem_fwd_data', 'i_mem_fwd_data'), S('id_redirect', 'o_id_redirect', role='out'),
                                 S('id_redirect_pc', 'o_id_redirect_pc', role='out'),
                                 S('bp_update', 'o_bp_update', role='out'), S('bp_taken', 'o_bp_taken', role='out')],
             cap='id_stage: comparaciones con signo, bloqueo por stall o por redirección de EXE, y adelantamiento al comparador.',
             read=['De 70 a 78 ns: blt −1 < 1 se toma (con signo), bltu FFFFFFFF < 1 no; bge 1 ≥ −1 se toma, '
                   'bgeu 1 ≥ FFFFFFFF no. El destino con desplazamiento negativo es 78.',
                   'En 79–81 ns, con i_stall = 1 y luego i_exe_redirect = 1, beq tomado no redirige ni actualiza: '
                   'durante un stall los operandos todavía no son válidos, y con redirección de EXE la instrucción en '
                   'ID es del camino equivocado (requisito BR-05).',
                   'En 81–84 ns beq x1,x3 (5 vs 7) no se toma con valores del banco. Con fwd_br_b = 1 y EX/MEM = 5 el '
                   'operando B se reemplaza y se toma; con fwd_br_a = 1 y EX/MEM = 7 también.',
                   'En 85 ns entra addi en PC 100; en 86 ns, con acierto en el BTB (i_pred_taken = 1), redirige a PC + 4 = 104 '
                   'sin actualizar el predictor. En 87 ns una NOP no produce nada.'])])

M(tb='id_ex_reg_tb', mod='id_ex_reg', grp='S', title='id_ex_reg (registro ID/EX)',
  func='Registro de segmentación de 190 bits entre ID y EXE: señales de control, datos de rs1 y rs2, inmediato, '
       'PC, PC + 4 y números de registro. i_clr inserta una burbuja (todo en 0), incluso con i_cen = 0.',
  what='Se usan dos patrones complementarios aleatorios A y ~A que cubren los 190 bits: así cada bit se '
       'comprueba en 0 y en 1. Se verifica reset, carga de A, carga de ~A, retención con cen = 0, burbuja con '
       'cen = 0 y burbuja con cen = 1.',
  figs=[dict(t0=0, t1=58, rows=[S('clk', 'clk'), S('rst_n', 'i_rst_n'), S('cen', 'i_cen'), S('clr', 'i_clr'),
                                S('rs1_data', 'i_rs1_data'), S('imm', 'i_imm'),
                                S('o_rs1_data', 'o_rs1_data', role='out'), S('o_imm', 'o_imm', role='out'),
                                S('o_pc', 'o_pc', role='out'), S('o_alu_ctrl', 'o_alu_ctrl', 'bin', role='out'),
                                S('o_reg_write', 'o_reg_write', role='out'), S('o_rd', 'o_rd', 'dec', role='out')],
             cap='id_ex_reg: carga de dos patrones complementarios, retención y burbuja (se muestran 6 de los 17 campos).',
             read=['Durante el reset (1–10 ns) todas las salidas están en 0. En el flanco de 15 ns se captura el patrón A y en 25 ns su '
                   'complemento ~A (cada campo cambia a su complemento bit a bit).',
                   'En 35 ns, con cen = 0, la entrada vuelve a A pero la salida mantiene ~A.',
                   'En 45 ns, con cen = 0 y clr = 1, todo pasa a 0: es la burbuja que la unidad de riesgos inserta en '
                   'EXE durante un stall. Una burbuja tiene reg_write = mem_write = 0, así que no altera el estado.',
                   'En 55 ns el borrado también gana con cen = 1. La tabla compara los 190 bits concatenados.'])])

M(tb='exe_stage_tb', mod='exe_stage', grp='S', title='exe_stage (etapa de ejecución)',
  func='Contiene los muxes de adelantamiento de los operandos A y B (00 = ID/EX, 01 = MEM/WB, 10 = EX/MEM), el '
       'mux de inmediato, la ALU, el sumador de destinos (base PC o rs1), lsb_clear y el jump_branch_decoder que '
       'decide la redirección por JAL/JALR. El resto de señales pasa a EX/MEM.',
  what='Con rs1 = 1000, rs2 = 2000, EX/MEM = 3000 y MEM/WB = 4000 fijos, cada código de fwd_a y fwd_b debe '
       'llevar el valor correcto a la ALU y al dato de almacenamiento. Además: inmediato en lugar de rs2 (pero el '
       'dato de almacenamiento sigue adelantado), SUB y PASS_B, señales que pasan, AUIPC, JAL hacia adelante y '
       'hacia atrás, y JALR con base adelantada y bit 0 borrado.',
  figs=[dict(t0=0, t1=12, rows=[S('fwd_a', 'i_fwd_a', 'bin'), S('fwd_b', 'i_fwd_b', 'bin'), S('alu_src_b', 'i_alu_src_b'),
                                S('alu_ctrl', 'i_alu_ctrl', f_aluop), S('imm', 'i_imm'),
                                S('alu_result', 'o_alu_result', role='out'), S('store_data', 'o_store_data', role='out')],
             cap='exe_stage: selección de operandos adelantados.',
             read=['De 0 a 4 ns la ALU suma operando A + 0. Con fwd_a = 00, 01, 10 y 11 el resultado es 1000 (rs1), '
                   '4000 (MEM/WB), 3000 (EX/MEM) y 1000 (código no usado → d0).',
                   'De 4 a 8 ns src_b = 0 (ALU = A + B). fwd_b = 00, 01 y 10 dan store_data 2000, 4000 y 3000 y '
                   'resultado 3000, 5000 y 4000.',
                   'En 8 ns, con src_b = 1 e imm = FFFFFFF0 la ALU da 1000 − 16 = FF0, mientras store_data sigue '
                   'siendo el rs2 adelantado (3000): un SW usa el inmediato para la dirección y rs2 como dato.',
                   'En 9 ns SUB da 1000 − 2000 = FFFFF000 y en 10 ns PASS_B entrega el inmediato 12345000 (LUI).']),
        dict(t0=12, t1=19.3, rows=[S('fwd_a', 'i_fwd_a', 'bin'), S('jal', 'i_jal'), S('jalr', 'i_jalr'),
                                   S('imm', 'i_imm'), S('mem_fwd_data', 'i_mem_fwd_data'),
                                   S('pc_imm', 'o_pc_imm', role='out'), S('exe_redirect', 'o_exe_redirect', role='out'),
                                   S('exe_target', 'o_exe_target', role='out')],
             cap='exe_stage: AUIPC, JAL y JALR (destino, redirección y bit 0).',
             read=['En 12 ns (AUIPC, PC = 100, imm = 12345000), pc_imm = 12345100 y no hay redirección.',
                   'En 13–15 ns, JAL redirige a 100 + 20 = 120 y, con imm = −8, a F8.',
                   'En 15 ns, JALR con base adelantada desde EX/MEM (201) e imm = 4: la suma es 205 y el destino es 204 '
                   '(bit 0 borrado). En 16 ns la base viene de MEM/WB (40) y en 17 ns de ID/EX (333 → 332).',
                   'En 18 ns, sin jal ni jalr, exe_redirect baja a 0.'])])

M(tb='ex_mem_reg_tb', mod='ex_mem_reg', grp='S', title='ex_mem_reg (registro EX/MEM)',
  func='Registro de segmentación de 141 bits entre EXE y MEM: control, resultado de la ALU, dato a almacenar, '
       'PC + 4, PC + imm y rd.',
  what='Reset a 0, carga de un patrón A y de su complemento ~A (cubre los 141 bits en 0 y en 1), retención con '
       'cen = 0 y borrado a 0.',
  figs=[dict(t0=0, t1=48, rows=[S('clk', 'clk'), S('rst_n', 'i_rst_n'), S('cen', 'i_cen'), S('clr', 'i_clr'),
                                S('alu_result', 'i_alu_result'), S('o_alu_result', 'o_alu_result', role='out'),
                                S('o_store_data', 'o_store_data', role='out'), S('o_pc_imm', 'o_pc_imm', role='out'),
                                S('o_reg_write', 'o_reg_write', role='out'), S('o_mem_write', 'o_mem_write', role='out'),
                                S('o_rd', 'o_rd', 'dec', role='out')],
             cap='ex_mem_reg: carga, retención y borrado (se muestran 6 de los 10 campos).',
             read=['Durante el reset (1–10 ns) todo está en 0. En el flanco de 15 ns se carga A y en el de 25 ns ~A (cada campo se invierte).',
                   'En 35 ns, con cen = 0, la entrada vuelve a A pero la salida conserva ~A.',
                   'En 45 ns i_clr = 1 lleva todo a 0, incluidos reg_write y mem_write, de modo que la instrucción '
                   'anulada no escribe nada.'])])

M(tb='mem_stage_tb', mod='mem_stage', grp='S', title='mem_stage (etapa de memoria)',
  func='Contiene la memoria de datos con byte_selector y load_ext, y el mux que elige el dato que se adelanta '
       'desde EX/MEM (resultado de la ALU, PC + 4 o PC + imm según wb_sel). Usa solo los 12 bits bajos de la '
       'dirección.',
  what='Se escriben palabras con SW y se leen con cada tipo de carga (con extensión de signo y sin ella, '
       'alineadas y desalineadas). Luego SB y SH desalineado modifican solo sus bytes, una dirección 1100 lee lo '
       'mismo que 100, y el dato adelantado sigue a wb_sel. Las señales de control pasan sin cambio.',
  figs=[dict(t0=25, t1=74, rows=[S('clk', 'clk'), S('mem_write', 'i_mem_write'), S('mem_read', 'i_mem_read'),
                                 S('funct3', 'i_funct3', f_f3ld), S('alu_result', 'i_alu_result (dirección)'),
                                 S('store_data', 'i_store_data'), S('load_data', 'o_load_data', role='out'),
                                 S('wb_sel', 'i_wb_sel', 'bin'), S('mem_fwd_data', 'o_mem_fwd_data', role='out')],
             cap='mem_stage: SW/SB/SH, cargas con y sin signo, y dato adelantado.',
             read=['En el flanco de 35 ns, SW escribe 8899AABB en 100 (antes se limpiaron 100 y 104).',
                   'De 36 a 42 ns: LW da 8899AABB; LB en 100 da FFFFFFBB (BB tiene el bit 7 en 1) y LBU da BB; LH en '
                   '102 da FFFF8899 y LHU da 8899; LH desalineado en 101 da FFFF99AA.',
                   'En 55 ns, SB en 101 con dato 12345677 escribe solo 77: la palabra queda 889977BB. En 65 ns, SH en '
                   '103 escribe 22 en 103 y 11 en 104: la palabra en 100 queda 229977BB y el byte en 104 es 11.',
                   'En 68 ns, la dirección 1100 lee 229977BB, igual que 100: se ignoran los bits altos.',
                   'De 69 a 73 ns, o_mem_fwd_data entrega ABC con wb_sel = 00 y 01, PC + 4 = 104 con 10 y PC + imm = '
                   '5100 con 11. Así, una instrucción JAL o AUIPC en MEM adelanta el valor correcto (FW-06).'])])

M(tb='mem_wb_reg_tb', mod='mem_wb_reg', grp='S', title='mem_wb_reg (registro MEM/WB)',
  func='Registro de segmentación de 136 bits entre MEM y WB: reg_write, wb_sel, resultado de la ALU, dato '
       'cargado, PC + 4, PC + imm y rd.',
  what='Igual que EX/MEM: reset, patrón A, patrón ~A, retención con cen = 0 y borrado.',
  figs=[dict(t0=0, t1=48, rows=[S('clk', 'clk'), S('rst_n', 'i_rst_n'), S('cen', 'i_cen'), S('clr', 'i_clr'),
                                S('load_data', 'i_load_data'), S('o_load_data', 'o_load_data', role='out'),
                                S('o_alu_result', 'o_alu_result', role='out'), S('o_wb_sel', 'o_wb_sel', 'bin', role='out'),
                                S('o_reg_write', 'o_reg_write', role='out'), S('o_rd', 'o_rd', 'dec', role='out')],
             cap='mem_wb_reg: carga, retención y borrado (se muestran 5 de los 7 campos).',
             read=['Durante el reset (1–10 ns) todo está en 0. En el flanco de 15 ns se carga A y en el de 25 ns ~A; en 35 ns, '
                   'con cen = 0, se conserva ~A, y en 45 ns clr pone todo en 0.'])])

M(tb='wb_stage_tb', mod='wb_stage', grp='S', title='wb_stage (etapa de escritura)',
  func='Mux 4:1 que elige el dato que se escribe en el banco: 00 resultado de la ALU, 01 dato cargado, 10 PC + 4 '
       '(JAL/JALR), 11 PC + imm (AUIPC). reg_write y rd pasan al banco de registros.',
  what='Con las cuatro entradas distintas (A, B, C, D), cada valor de wb_sel debe elegir la suya; reg_write y rd '
       'deben pasar sin cambio.',
  figs=[dict(t0=0, t1=5.3, rows=[S('wb_sel', 'i_wb_sel', 'bin'), S('wb_data', 'o_wb_data', role='out'),
                                 S('reg_write', 'i_reg_write'), S('o_reg_write', 'o_reg_write', role='out'),
                                 S('rd', 'i_rd', 'dec'), S('o_rd', 'o_rd', 'dec', role='out')],
             cap='wb_stage: selección del dato de escritura.',
             read=['De 0 a 4 ns, wb_sel = 00, 01, 10 y 11 entregan A, B, C y D.',
                   'En 4 ns reg_write y rd cambian a 0 y la salida los sigue de inmediato (paso combinacional).'])])

# =============================================================================
# Nivel 2: unidades de riesgos, adelantamiento y prediccion
# =============================================================================
M(tb='hazard_unit_tb', mod='hazard_unit', grp='U', title='hazard_unit (unidad de detección de riesgos)',
  func='Detecta los riesgos que el adelantamiento no resuelve y genera {stall, pc_en, if_id_en, if_id_clr, '
       'id_ex_clr} según la Tabla 10.6. Hay stall en: (1) carga en EXE cuyo rd usa la instrucción en ID '
       '(load-use); (2) salto en ID cuyo operando lo produce la instrucción en EXE; (3) salto en ID cuyo operando '
       'lo produce una carga en MEM. Solo cuentan los operandos que la instrucción realmente usa (use_rs1/use_rs2) '
       'y nunca x0.',
  what='Cada escenario HZ de la especificación a nivel de unidad, con la salida esperada como vector literal: '
       'NONE = 01100, STALL = 10001, ID_RED = 01110, EXE_RED = 01111 y EXE_STALL = 11011.',
  figs=[dict(t0=0, t1=22.3, rows=[S('rs1_id', 'i_rs1_id', 'dec'), S('use_rs1', 'i_use_rs1_id'),
                                  S('rs2_id', 'i_rs2_id', 'dec'), S('use_rs2', 'i_use_rs2_id'),
                                  S('branch_id', 'i_branch_id'), S('rd_ex', 'i_rd_ex', 'dec'),
                                  S('reg_write_ex', 'i_reg_write_ex'), S('mem_read_ex', 'i_mem_read_ex'),
                                  S('rd_mem', 'i_rd_mem', 'dec'), S('mem_read_mem', 'i_mem_read_mem'),
                                  S('id_redirect', 'i_id_redirect'), S('exe_redirect', 'i_exe_redirect'),
                                  S('stall', 'o_stall', role='out'), S('pc_en', 'o_pc_en', role='out'),
                                  S('if_id_en', 'o_if_id_en', role='out'), S('if_id_clr', 'o_if_id_clr', role='out'),
                                  S('id_ex_clr', 'o_id_ex_clr', role='out')],
             cap='hazard_unit: stall por load-use y por operandos de salto, y combinación con redirecciones.',
             read=['En 0–1 ns no hay riesgo: pc_en = if_id_en = 1 y nada se borra.',
                   'De 1 a 4 ns, una carga en EXE (mem_read_ex = 1, rd = 2) y una instrucción en ID que usa x2 como '
                   'rs1, como rs2 o como dato de SW: stall = 1, pc_en = if_id_en = 0 (se congela) e id_ex_clr = 1 '
                   '(burbuja en EXE).',
                   'De 4 a 7 ns no hay stall: el destino es x0 (HZ-04), o el campo coincide pero use_rs2 = 0 (ADDI, '
                   'HZ-11) o use_rs1 = 0 (LUI, HZ-12). En 7–9 ns tampoco: una ALU en EXE o una carga en MEM se '
                   'resuelven con adelantamiento.',
                   'De 9 a 18 ns, saltos en ID: stall si el operando lo produce la instrucción en EXE (cualquier tipo) o '
                   'una carga en MEM; no si EXE no escribe, si es x0, si en MEM hay una ALU (se adelanta desde EX/MEM) '
                   'o si la carga en MEM es a x0.',
                   'De 18 a 22 ns, Tabla 10.6: id_redirect solo borra IF/ID; exe_redirect borra IF/ID e ID/EX; con '
                   'stall y exe_redirect a la vez, pc_en = 1 para cargar el destino del salto mientras se borran las '
                   'dos etapas (HZ-09).'])])

M(tb='forwarding_unit_tb', mod='forwarding_unit', grp='U', title='forwarding_unit (unidad de adelantamiento)',
  func='Genera los selectores de adelantamiento hacia EXE (fwd_a y fwd_b: 10 desde EX/MEM, 01 desde MEM/WB, 00 '
       'sin adelanto) y hacia el comparador de saltos en ID (fwd_br_a/b: 1 desde EX/MEM). EX/MEM tiene prioridad '
       'porque es el valor más reciente; x0 nunca se adelanta; la etapa de origen debe tener reg_write = 1.',
  what='Escenarios FW de la especificación a nivel de unidad. Las entradas por defecto no tienen dependencias '
       '(rs1_ex = 10, rs2_ex = 11, rs1_id = 12, rs2_id = 13, rd_mem = 20, rd_wb = 21); cada prueba cambia un '
       'campo para crear una dependencia. La salida esperada es {fwd_a, fwd_b, fwd_br_a, fwd_br_b}.',
  figs=[dict(t0=0, t1=18.3, rows=[S('rs1_ex', 'i_rs1_ex', 'dec'), S('rs2_ex', 'i_rs2_ex', 'dec'),
                                  S('rs1_id', 'i_rs1_id', 'dec'), S('rs2_id', 'i_rs2_id', 'dec'),
                                  S('rd_mem', 'i_rd_mem', 'dec'), S('rw_mem', 'i_reg_write_mem'),
                                  S('rd_wb', 'i_rd_wb', 'dec'), S('rw_wb', 'i_reg_write_wb'),
                                  S('fwd_a', 'o_fwd_a', 'bin', role='out'), S('fwd_b', 'o_fwd_b', 'bin', role='out'),
                                  S('fwd_br_a', 'o_fwd_br_a', role='out'), S('fwd_br_b', 'o_fwd_br_b', role='out')],
             cap='forwarding_unit: selección EX/MEM vs. MEM/WB, prioridad, x0 y adelantamiento al comparador.',
             read=['En 0–1 ns no hay coincidencias: todo en 0.',
                   'En 1–2 ns rd_mem = 10 = rs1_ex: fwd_a = 10 (FW-01). En 2–3 ns rd_mem = 11: fwd_b = 10 (también '
                   'para el dato de SW, FW-05). En 3–5 ns la coincidencia está en WB: 01.',
                   'En 5–6 ns rd_mem = rd_wb = 10: gana EX/MEM (10), el valor más nuevo (FW-03). En 6–8 ns se mezclan '
                   'fuentes: el mismo registro en A y B, o A desde WB y B desde MEM.',
                   'De 8 a 12 ns, si la etapa no escribe (reg_write = 0) no se adelanta desde ella, y x0 nunca se '
                   'adelanta (FW-04).',
                   'De 12 a 18 ns, adelantamiento al comparador de ID: fwd_br_a/b = 1 solo si coincide rd_mem (FW-08). '
                   'Una coincidencia en WB da 0 porque ese valor llega por el bypass del banco de registros.'])])

M(tb='branch_prediction_unit_tb', mod='branch_prediction_unit', grp='U',
  title='branch_prediction_unit (unidad de predicción de saltos)',
  func='Combina el BHT de 1 bit y el BTB. En IF predice tomado si el BTB acierta (válido y etiqueta igual) y el '
       'BHT dice tomado, y entrega el destino guardado. En la actualización (desde ID) escribe siempre el BHT y '
       'escribe el BTB solo si el salto se tomó.',
  what='Tras el reset, los 64 PC posibles se predicen no tomados (BP-01). Luego: la primera ejecución tomada '
       'crea la entrada; un vecino y un PC con el mismo índice y otra etiqueta no aciertan; un resultado no tomado '
       'pone el BHT en 0 y deja el BTB válido; un salto que nunca se toma no ocupa el BTB (BP-04); upd_en = 0 no '
       'escribe; dos saltos con el mismo índice se reemplazan (BP-05); el BHT sin etiqueta se comparte; y el reset '
       'borra todo.',
  figs=[dict(t0=66, t1=161, rows=[S('clk', 'clk'), S('rst_n', 'i_rst_n'), S('upd_en', 'i_upd_en'),
                                  S('upd_pc', 'i_upd_pc'), S('upd_taken', 'i_upd_taken'),
                                  S('upd_target', 'i_upd_target'), S('pc_if', 'i_pc_if'),
                                  S('pred_taken', 'o_pred_taken', role='out'),
                                  S('pred_target', 'o_pred_target', role='out')],
             cap='branch_prediction_unit: creación, actualización y reemplazo de entradas.',
             read=['En el flanco de 75 ns se actualiza PC 40 como tomado hacia 80. En 76 ns la predicción para 40 es '
                   'tomado con destino 80; para 44 no; para 140 (mismo índice 16, etiqueta 1) tampoco.',
                   'En 85 ns PC 40 se actualiza no tomado y la predicción cae a 0 (pero la entrada del BTB sigue '
                   'válida, OI-P05). En 95 ns vuelve a tomado y la predicción vuelve sin tener que reinstalar el BTB.',
                   'En 105 y 115 ns el salto de 48 se actualiza dos veces como no tomado: no se instala en el BTB y se '
                   'predice no tomado (BP-04). En 125 ns upd_en = 0 no escribe nada para 60.',
                   'En 135 ns PC 140 (mismo índice que 40) se instala con destino 200: ahora 140 acierta y 40 falla por '
                   'etiqueta (BP-05).',
                   'En 145 ns PC 40 se actualiza no tomado: como el BHT no tiene etiqueta, también pone en 0 la '
                   'predicción de 140 (aliasing, comportamiento esperado del diseño). En 155 ns se usa el último índice '
                   '(FFC, etiqueta F) y en 157 ns el reset borra las entradas.'])])
