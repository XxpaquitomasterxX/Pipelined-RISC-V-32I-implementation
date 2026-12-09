# -*- coding: utf-8 -*-
"""Explicacion de cada resultado (por que falla cada comprobacion) y figuras."""

NOTAS = {
 'M01': 'El error se detecta en tres niveles. <b>alu_tb</b> aplica vectores tomados de la definición de ADD '
        '(3 + 4 = 7, desbordamiento 0x7FFFFFFF + 1 = 0x80000000) y obtiene la resta. <b>exe_stage_tb</b> falla porque '
        'la etapa EXE calcula rs1 + inmediato con la ALU. En <b>riscv_mcu_top_tb</b> fallan 3500 comparaciones: '
        'el preámbulo de cada programa usa <i>addi</i> para cargar registros, así que el estado final difiere del '
        'modelo de referencia (ISS) del testbench desde el primer escenario (HZ-01).',
 'M02': '<b>alu_tb</b> compara SRA con operandos negativos (-16 &gt;&gt; 2 = 0xFFFFFFFC; 0x80000000 &gt;&gt; 31 = '
        '0xFFFFFFFF) y detecta que no se replica el signo. En el núcleo solo el programa MIXED ejecuta un '
        'desplazamiento aritmético sobre un negativo, y basta esa única diferencia con el ISS (x17) para marcar FAIL.',
 'M03': '<b>alu_tb</b> incluye comparaciones con signo cuyo resultado cambia si se comparan sin signo (-1 &lt; 1, '
        'MIN &lt; MAX). En el núcleo, el programa MIXED ejecuta SLT con un operando negativo y el registro x21 '
        'termina en 0 en lugar de 1.',
 'M04': '<b>alu_decoder_tb</b> espera códigos de control distintos para ADD/SUB y SRL/SRA y detecta que SUB y SRA '
        'se decodifican como ADD y SRL. En el núcleo fallan los escenarios de anticipación FW-01, FW-02, FW-04 y '
        'FW-07, que usan <i>sub</i>: por ejemplo en FW-01 x7 debía valer 8 y vale 0xE (se sumó).',
 'M05': 'Con los testbenches de V1 este error no se detectaba. En V2 lo detecta <b>alu_decoder_tb</b> con el vector '
        'nuevo "ADDI +1024": el inmediato 0x400 tiene imm[11:5] = 0100000, el RTL mutado lo decodifica como SUB '
        '(0x3 = código de SUB con src_b = 1) y la especificación exige ADD (0x1). Ver la sección 5.1.',
 'M06': '<b>main_decoder_tb</b> compara el vector completo de señales de control de JALR y encuentra use_rs1 = 0. '
        'En el núcleo, el escenario HZ-10 (lw x5 seguido de jalr x0, 0(x5)) deja de insertar la burbuja: '
        'JALR usa como base el valor anticipado desde MEM (la dirección de la carga, no el dato), salta a una '
        'dirección equivocada y el programa nunca alcanza la instrucción de parada ("halt reached" = 0).',
 'M07': '<b>main_decoder_tb</b> detecta wb_sel incorrecto para AUIPC. En el núcleo, FW-06 calcula '
        'auipc x6, 1 en pc = 0x20 y espera x6 = 0x1020 (pc + 0x1000); el RTL mutado escribe 0. '
        'El programa MIXED acumula 40 diferencias con el ISS.',
 'M08': 'Solo lo detecta <b>imm_gen_tb</b>, con los vectores sb -8 y sh -2048, elegidos justamente para comprobar '
        'la extensión de signo del formato S. Los programas del núcleo usan solo desplazamientos positivos en '
        'los almacenamientos, por eso riscv_mcu_top_tb pasa. Es un ejemplo de por qué las pruebas unitarias son '
        'necesarias además de la prueba del núcleo.',
 'M09': 'Solo lo detecta <b>imm_gen_tb</b>, que tiene vectores con desplazamientos grandes (+2048, +4094, -4096) '
        'donde imm[12] e imm[11] son distintos. En los saltos cortos de los programas del núcleo ambos bits son '
        'iguales (los dos son copia del signo), así que intercambiarlos no cambia el destino.',
 'M10': '<b>regfile_tb</b> escribe 0xFFFFFFFF en x0 y comprueba que al leer x0 se obtiene 0 por ambos puertos. '
        'En el núcleo falla cada escenario: la instrucción de parada es <i>jal x0, 0</i>, que según la '
        'especificación descarta la dirección de retorno; con el error, x0 queda en pc + 4 (0x2C) y la '
        'comparación "x0 vs ISS" falla.',
 'M11': '<b>regfile_tb</b> escribe y lee el mismo registro en el mismo ciclo y espera el valor nuevo. En el núcleo '
        'fallan HZ-07, HZ-08, FW-06, FW-07, BP-02, BP-03 y MIXED: un salto en ID que lee un registro que se está '
        'escribiendo en WB compara con el valor viejo y toma la decisión equivocada.',
 'M12': '<b>forwarding_unit_tb</b> presenta el caso en que EX/MEM y MEM/WB escriben el mismo registro y espera '
        'fwd_a = 10 (EX/MEM). En el núcleo, el escenario FW-03 (tres <i>add x2</i> encadenados) registra '
        'fwd_a = 01 y deja x2 = 0xE en lugar de 0x19.',
 'M13': 'Solo lo detecta <b>forwarding_unit_tb</b> (comprobación "x0 never forwarded"). En el núcleo, el escenario '
        'FW-04 usa x0 como primer operando (rs1); ningún programa escribe un valor distinto de cero en x0 y lo lee '
        'enseguida como segundo operando (rs2), que es el único caso afectado por este error.',
 'M14': '<b>forwarding_unit_tb</b> espera fwd_br_a = 1 cuando el registro de MEM coincide con rs1 del salto. En el '
        'núcleo, HZ-06 y FW-08 comparan el registro equivocado: el salto toma la decisión incorrecta y x7 '
        '(instrucción que debía saltarse) termina en 1.',
 'M15': '<b>hazard_unit_tb</b> presenta lw x2 seguido de add x3, x2, x4 y espera stall = 1. En el núcleo, HZ-01, '
        'HZ-02, HZ-03 y HZ-10 cuentan 0 ciclos de burbuja en lugar de 1, y el add usa el valor anterior a la carga '
        '(x7 = 0x10B en lugar de 0x1C). Ver la Figura correspondiente.',
 'M16': '<b>hazard_unit_tb</b> detecta que no se detiene un salto cuyo operando lo calcula la instrucción en EX. En '
        'el núcleo, HZ-06 cuenta 0 burbujas y además hay una predicción errónea extra.',
 'M17': '<b>hazard_unit_tb</b> (Tabla 10.6, fila 3) espera if_id_clr = 1 con id_redirect. En el núcleo, la '
        'instrucción buscada por la ruta equivocada no se descarta y se ejecuta: x7, que debía saltarse, vale 1 '
        '(HZ-06, FW-08, BP-01 a BP-05 y MIXED).',
 'M18': '<b>hazard_unit_tb</b> (Tabla 10.6, fila 4) espera id_ex_clr = 1 con exe_redirect. En el núcleo, HZ-10 y '
        'FW-09 ejecutan la instrucción que sigue al salto incondicional (x7 = 1 en lugar de 0).',
 'M19': '<b>branch_prediction_unit_tb</b> actualiza una entrada con "no tomado" y luego espera pred_taken = 0. '
        'En el núcleo, BP-03 cuenta una predicción errónea menos y BP-04 lee directamente la BHT y la encuentra '
        'en "tomado" para un salto que nunca se toma.',
 'M20': 'Este error no cambia el resultado de ningún programa (la BHT sigue en "no tomado", así que no se predice '
        'tomado), pero viola la regla de diseño de la BTB. Lo detectan <b>branch_prediction_unit_tb</b> y '
        '<b>riscv_mcu_top_tb</b> (BP-04), que leen el bit de validez de la entrada y esperan 0.',
 'M21': '<b>branch_prediction_unit_tb</b> prueba el caso BTB acierta y BHT = 0 y espera "no tomado". En el núcleo '
        'cambian los conteos de predicciones erróneas (BP-03 y MIXED), que el testbench compara con los valores '
        'calculados a mano y con el modelo de referencia.',
 'M22': 'Lo detectan <b>branch_check_tb</b> e <b>id_stage_tb</b>. En el núcleo no puede observarse: el índice y '
        'la etiqueta de la BTB cubren los 12 bits de dirección y el destino de un salto B es fijo, así que la BTB '
        'nunca devuelve un destino distinto del real. Es una mutación equivalente a nivel de núcleo.',
 'M23': '<b>id_stage_tb</b> detiene la etapa y espera que no haya redirección ni actualización del predictor. En '
        'el núcleo, HZ-06/07/08, BP-02 y MIXED registran actualizaciones del predictor de más y conteos de '
        'ciclos distintos.',
 'M24': 'Lo detectan <b>next_pc_ctrl_tb</b> e <b>if_stage_tb</b> (exe=1, id=1 debe elegir EXE). En el núcleo '
        'nunca ocurren las dos redirecciones a la vez, porque id_stage anula la resolución en ID cuando hay '
        'exe_redirect; por eso es una mutación equivalente a nivel de núcleo.',
 'M25': '<b>jump_branch_decoder_tb</b> recorre todas las combinaciones de funct3 y banderas; <b>id_stage_tb</b> '
        'ejecuta bge 1 &gt;= -1 y espera que salte. En el núcleo, el programa MIXED difiere del ISS en x24 y en los '
        'conteos de predicción.',
 'M26': '<b>lsb_clear_tb</b> y <b>exe_stage_tb</b> usan una base impar y esperan el bit 0 en cero. En el núcleo, '
        'MIXED ejecuta un JALR con base impar: el PC queda desalineado, el programa se desvía y la parada llega '
        'mucho más tarde (55980 ns en lugar de 8840 ns).',
 'M27': '<b>load_ext_tb</b> (byte 0x80 debe dar 0xFFFFFF80) y <b>mem_stage_tb</b> (LB de 0xBB debe dar 0xFFFFFFBB) '
        'lo detectan. En el núcleo, MIXED almacena después el valor cargado y la memoria difiere del ISS.',
 'M28': '<b>load_ext_tb</b> (LHU de 0x8001 debe dar 0x00008001) y <b>mem_stage_tb</b> lo detectan; en el núcleo '
        'la diferencia aparece en la memoria de datos al final de MIXED.',
 'M29': '<b>mem_tb</b> y <b>mem_stage_tb</b> escriben una media palabra y leen el byte alto, que queda en 0. En el '
        'núcleo, MIXED tiene 10 bytes de memoria distintos del ISS.',
 'M30': '<b>wb_stage_tb</b> selecciona cada entrada del multiplexor y detecta el intercambio. En el núcleo, los '
        'enlaces de JAL/JALR (HZ-09, FW-09) y AUIPC (FW-06) quedan con el valor del otro (x10 = 0x2C en lugar '
        'de 0x24).',
 'M31': '<b>register_tb</b>, <b>if_id_reg_tb</b> e <b>id_ex_reg_tb</b> prueban el borrado con cen = 1 y esperan '
        'el valor de reinicio. En el núcleo, los vaciados por redirección dejan de funcionar y fallan casi todos '
        'los escenarios con saltos.',
}

# Figuras de modulo: (tb, t0, t1, filas[(senal, etiqueta, formato, rol, alto)], senales a comparar, pie)
FIGS = {
 'M01': dict(tb='alu_tb', t0=0, t1=6.5, rows=[('a', 'a', 'hex8', 'in'), ('b', 'b', 'hex8', 'in'),
                                               ('ctrl', 'alu_ctrl', 'bin', 'in')],
             cmp=[('y', 'resultado', 'hex8')],
             cap='alu_tb con el RTL original y con M01. Con alu_ctrl = 0000 (ADD) el resultado mutado es a - b.'),
 'M10': dict(tb='regfile_tb', t0=376, t1=416, rows=[('clk', 'clk', 'bin', 'in'), ('rd_wr', 'rd_wr', 'bin', 'in'),
                                                   ('rd', 'rd', 'dec', 'in'), ('wdata', 'wdata', 'hex8', 'in'),
                                                   ('rs1', 'rs1', 'dec', 'in'), ('rs2', 'rs2', 'dec', 'in')],
             cmp=[('rdata1', 'rdata1', 'hex8'), ('rdata2', 'rdata2', 'hex8')],
             cap='regfile_tb: escritura de 0xFFFFFFFF en x0 y lectura de x0. El original lee 0; el mutado lee el valor escrito.'),
 'M19': dict(tb='branch_prediction_unit_tb', t0=70, t1=92, rows=[('clk', 'clk', 'bin', 'in'), ('upd_en', 'upd_en', 'bin', 'in'),
                                                               ('upd_pc', 'upd_pc', 'hex', 'in'), ('upd_taken', 'upd_taken', 'bin', 'in'),
                                                               ('pc_if', 'pc_if', 'hex', 'in')],
             cmp=[('pred_taken', 'pred_taken', 'bin')],
             cap='branch_prediction_unit_tb: tras actualizar la entrada con "no tomado", el original predice 0 y el mutado sigue prediciendo 1.'),
 'M24': dict(tb='next_pc_ctrl_tb', t0=0, t1=8.5, rows=[('exe_r', 'exe_redirect', 'bin', 'in'), ('id_r', 'id_redirect', 'bin', 'in'),
                                                      ('pred', 'pred_taken', 'bin', 'in')],
             cmp=[('sel', 'npc_sel', 'bin')],
             cap='next_pc_ctrl_tb: con exe_redirect = id_redirect = 1 el original elige EXE (11) y el mutado elige ID (10).'),
 'M27': dict(tb='load_ext_tb', t0=0, t1=10.5, rows=[('funct3', 'funct3', 'bin', 'in'), ('rdata', 'rdata', 'hex8', 'in')],
             cmp=[('ldata', 'load_data', 'hex8')],
             cap='load_ext_tb: LB (funct3 = 000) de un byte con bit 7 = 1. El original extiende el signo; el mutado rellena con ceros.'),
 'M31': dict(tb='if_id_reg_tb', t0=44, t1=60, rows=[('clk', 'clk', 'bin', 'in'), ('cen', 'cen', 'bin', 'in'),
                                                   ('clr', 'clr', 'bin', 'in'), ('i_instr', 'i_instr', 'hex8', 'in')],
             cmp=[('o_instr', 'o_instr', 'hex8'), ('o_pc', 'o_pc', 'hex')],
             cap='if_id_reg_tb: borrado con cen = 1. El original carga la NOP (0x00000013); el mutado carga la instrucción de entrada.'),
}

# Figuras del nucleo: (escenario, ciclo inicial, ciclo final, pie)
CORE_FIGS = {
 'M15': ('HZ-01', 9, 16, 'Escenario HZ-01 (lw x6, 0(x1); add x7, x6, x4)'),
 'M17': ('HZ-06', 9, 17, 'Escenario HZ-06 (add x6, x2, x3; beq x6, x4, L; addi x7, x0, 1; L: ...)'),
}
