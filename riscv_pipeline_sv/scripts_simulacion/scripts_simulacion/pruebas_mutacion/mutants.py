# -*- coding: utf-8 -*-
"""Lista de mutaciones (errores inyectados) sobre el RTL de la rama V1.

Cada mutacion cambia UNA linea (o expresion) de un archivo de src/.
Campos: id, archivo, texto original (debe aparecer exactamente una vez),
texto mutado, categoria, descripcion del error y regla de la especificacion
que se viola.
"""

M = []


def mut(mid, f, old, new, cat, desc, spec):
    M.append(dict(id=mid, file=f, old=old, new=new, cat=cat, desc=desc, spec=spec))


# ---------------------------------------------------------------- ALU / decodificacion
mut('M01', 'alu.sv',
    'ALU_ADD:    o_result = i_a + i_b;', 'ALU_ADD:    o_result = i_a - i_b;',
    'ALU',
    'La operación ADD de la ALU resta en vez de sumar.',
    'ADD/ADDI calculan rs1 + rs2 / rs1 + imm; las cargas y almacenamientos usan rs1 + imm como dirección.')
mut('M02', 'alu.sv',
    "ALU_SRA:    o_result = WIDTH'($signed(i_a) >>> shamt);", "ALU_SRA:    o_result = i_a >>> shamt;",
    'ALU',
    'SRA se comporta como desplazamiento lógico (no replica el bit de signo).',
    'SRA/SRAI: desplazamiento aritmético a la derecha, el bit 31 original se copia en los bits vacíos.')
mut('M03', 'alu.sv',
    'assign o_alu_lt  = ($signed(i_a) < $signed(i_b));', 'assign o_alu_lt  = (i_a < i_b);',
    'ALU',
    'SLT compara sin signo (igual que SLTU).',
    'SLT/SLTI comparan como números con signo en complemento a dos.')
mut('M04', 'alu_decoder.sv',
    'o_alu_ctrl  = funct3_op(i_funct3, i_funct7 == F7_ALT);',
    "o_alu_ctrl  = funct3_op(i_funct3, 1'b0);",
    'Decodificación',
    'El decodificador de la ALU ignora funct7 en instrucciones tipo R: SUB se ejecuta como ADD y SRA como SRL.',
    'En tipo R, funct7 = 0100000 selecciona SUB (funct3 000) y SRA (funct3 101).')
mut('M05', 'alu_decoder.sv',
    "o_alu_ctrl  = funct3_op(i_funct3, (i_funct3 == 3'b101) && (i_funct7 == F7_ALT));",
    'o_alu_ctrl  = funct3_op(i_funct3, i_funct7 == F7_ALT);',
    'Decodificación',
    'En tipo I se usan los bits altos del inmediato como si fueran funct7: ADDI con inmediato que empieza en 0100000 resta.',
    'Solo SRAI usa imm[11:5] = 0100000; ADDI no tiene variante de resta (no existe SUBI).')
mut('M06', 'main_decoder.sv',
    "o_reg_write = 1'b1; o_rs_rd = 1'b1; o_use_rs1 = 1'b1;\n          o_imm_sel   = IMM_I; o_wb_sel = WB_PC4; o_jalr = 1'b1;",
    "o_reg_write = 1'b1; o_rs_rd = 1'b1; o_use_rs1 = 1'b0;\n          o_imm_sel   = IMM_I; o_wb_sel = WB_PC4; o_jalr = 1'b1;",
    'Decodificación',
    'JALR no declara que usa rs1, por lo que la unidad de riesgos no ve su dependencia con una carga previa.',
    'JALR lee rs1 (destino = rs1 + imm); un load seguido de JALR que usa ese registro requiere burbuja (load-use).')
mut('M07', 'main_decoder.sv',
    "o_reg_write = 1'b1; o_imm_sel = IMM_U; o_wb_sel = WB_PC_IMM;",
    "o_reg_write = 1'b1; o_imm_sel = IMM_U; o_wb_sel = WB_ALU;",
    'Decodificación',
    'AUIPC escribe el resultado de la ALU en lugar de PC + inmediato.',
    'AUIPC: rd = pc + (imm20 << 12).')
# ---------------------------------------------------------------- inmediatos
mut('M08', 'imm_gen.sv',
    'IMM_S:   imm32 = {{20{i_instr[31]}}, i_instr[31:25], i_instr[11:7]};',
    "IMM_S:   imm32 = {20'b0, i_instr[31:25], i_instr[11:7]};",
    'Inmediatos',
    'El inmediato tipo S no se extiende en signo (desplazamientos negativos de sw/sh/sb fallan).',
    'Todos los inmediatos de RV32I se extienden en signo desde el bit 31 de la instrucción.')
mut('M09', 'imm_gen.sv',
    'IMM_B:   imm32 = {{19{i_instr[31]}}, i_instr[31], i_instr[7], i_instr[30:25],',
    'IMM_B:   imm32 = {{19{i_instr[31]}}, i_instr[7], i_instr[31], i_instr[30:25],',
    'Inmediatos',
    'En el inmediato tipo B se intercambian imm[12] e imm[11].',
    'Formato B: imm[12] = inst[31], imm[11] = inst[7], imm[10:5] = inst[30:25], imm[4:1] = inst[11:8].')
# ---------------------------------------------------------------- banco de registros
mut('M10', 'regfile.sv',
    "end else if (i_rd_wr && (i_rd != '0)) begin", 'end else if (i_rd_wr) begin',
    'Banco de registros',
    'El banco de registros permite escribir en x0.',
    'x0 está cableado a cero: las escrituras a x0 se descartan.')
mut('M11', 'regfile.sv',
    "rdata1 = (i_rd_wr && (i_rd != '0) && (i_rd == i_rs1)) ? i_w_data : regs[i_rs1];",
    'rdata1 = regs[i_rs1];',
    'Banco de registros',
    'Se elimina el paso directo escritura-lectura del puerto 1 (lectura en el mismo ciclo que WB devuelve el valor viejo).',
    'Riesgo WB-ID: el banco escribe en la primera mitad del ciclo y lee en la segunda (o equivalente con bypass interno).')
# ---------------------------------------------------------------- anticipacion (forwarding)
mut('M12', 'forwarding_unit.sv',
    'assign o_fwd_a = ex_a ? FWD_MEM : (wb_a ? FWD_WB : FWD_RF);',
    'assign o_fwd_a = wb_a ? FWD_WB : (ex_a ? FWD_MEM : FWD_RF);',
    'Anticipación',
    'Prioridad de anticipación invertida en el operando A: WB gana sobre MEM.',
    'Si EX/MEM y MEM/WB escriben el mismo registro, debe anticiparse el valor más reciente (EX/MEM).')
mut('M13', 'forwarding_unit.sv',
    "assign ex_b = i_reg_write_mem & (i_rd_mem != 5'd0) & (i_rd_mem == i_rs2_ex);",
    'assign ex_b = i_reg_write_mem & (i_rd_mem == i_rs2_ex);',
    'Anticipación',
    'La anticipación desde MEM al operando B no excluye x0.',
    'Nunca se anticipa un resultado cuyo destino es x0 (x0 siempre vale 0).')
mut('M14', 'forwarding_unit.sv',
    "assign o_fwd_br_a = i_reg_write_mem & (i_rd_mem != 5'd0) & (i_rd_mem == i_rs1_id);",
    "assign o_fwd_br_a = 1'b0;",
    'Anticipación',
    'Se elimina la anticipación MEM→ID del primer operando de los saltos condicionales.',
    'Los saltos se resuelven en ID: un operando producido por una instrucción que está en MEM debe anticiparse a ID.')
# ---------------------------------------------------------------- unidad de riesgos
mut('M15', 'hazard_unit.sv',
    'assign o_stall     = load_use | branch_ex | branch_mem;',
    'assign o_stall     = branch_ex | branch_mem;',
    'Riesgos',
    'La unidad de riesgos no detiene el pipeline en el caso load-use.',
    'Load seguido de una instrucción que usa su destino: 1 ciclo de burbuja (el dato llega en MEM).')
mut('M16', 'hazard_unit.sv',
    'assign o_stall     = load_use | branch_ex | branch_mem;',
    'assign o_stall     = load_use | branch_mem;',
    'Riesgos',
    'No se detiene un salto en ID cuyo operando lo produce la instrucción ALU que está en EX.',
    'Salto en ID que depende de una ALU en EX: 1 ciclo de burbuja (luego anticipación MEM→ID).')
mut('M17', 'hazard_unit.sv',
    'assign o_if_id_clr = i_exe_redirect | i_id_redirect; // flush wins over stall',
    'assign o_if_id_clr = i_exe_redirect;',
    'Riesgos',
    'Una predicción errónea detectada en ID no vacía el registro IF/ID (la instrucción de la ruta equivocada continúa).',
    'Al corregir la ruta en ID se descarta la instrucción buscada por la ruta equivocada.')
mut('M18', 'hazard_unit.sv',
    'assign o_id_ex_clr = o_stall | i_exe_redirect;       // bubble or flush',
    'assign o_id_ex_clr = o_stall;',
    'Riesgos',
    'Un salto incondicional resuelto en EX (JAL/JALR) no vacía ID/EX.',
    'JAL/JALR redirigen en EX: las dos instrucciones más jóvenes (IF/ID e ID/EX) se descartan.')
# ---------------------------------------------------------------- prediccion de saltos
mut('M19', 'branch_prediction_unit.sv',
    '.i_wr_taken(i_upd_taken)', ".i_wr_taken(1'b1)",
    'Predicción',
    'La BHT se actualiza siempre como "tomado", aunque el salto no se haya tomado.',
    'El bit de historia guarda el resultado real de la última ejecución del salto.')
mut('M20', 'branch_prediction_unit.sv',
    '.i_wr_en    (i_upd_en & i_upd_taken),', '.i_wr_en    (i_upd_en),',
    'Predicción',
    'La BTB también se escribe cuando el salto no se toma.',
    'La BTB guarda destinos de saltos tomados (con la BHT a 0 la predicción sigue siendo "no tomado").')
mut('M21', 'branch_prediction_unit.sv',
    'assign o_pred_taken = btb_hit & bht_taken;', 'assign o_pred_taken = btb_hit;',
    'Predicción',
    'La predicción ignora la BHT: todo salto con entrada en la BTB se predice tomado.',
    'Predicción tomada solo si hay acierto en la BTB y la BHT indica tomado.')
mut('M22', 'branch_check.sv',
    '(i_actual_taken & i_pred_taken & (i_pred_target != i_br_target)) );',
    "1'b0 );",
    'Predicción',
    'La comprobación en ID no detecta un destino predicho incorrecto (solo compara tomado/no tomado).',
    'Si se predijo tomado y el salto se toma pero el destino de la BTB difiere, hay que redirigir.')
mut('M23', 'id_stage.sv',
    'assign resolve_valid = ~i_stall & ~i_exe_redirect;', 'assign resolve_valid = ~i_exe_redirect;',
    'Predicción',
    'Un salto detenido en ID se resuelve (y actualiza el predictor) con operandos todavía no válidos.',
    'Un salto solo se resuelve cuando sus operandos son válidos (no durante una burbuja).')
mut('M24', 'next_pc_ctrl.sv',
    'if (i_exe_redirect)     o_npc_sel = NPC_EXE;\n    else if (i_id_redirect) o_npc_sel = NPC_ID;',
    'if (i_id_redirect)      o_npc_sel = NPC_ID;\n    else if (i_exe_redirect) o_npc_sel = NPC_EXE;',
    'Predicción',
    'Prioridad del siguiente PC invertida: una redirección de ID gana sobre una de EX (más antigua).',
    'La redirección de la instrucción más antigua (EX) tiene prioridad sobre la de ID.')
mut('M25', 'jump_branch_decoder.sv',
    "2'b10:   cond = i_alu_lt  ^ i_funct3[0];   // BLT / BGE",
    "2'b10:   cond = i_alu_lt;                  // BLT / BGE",
    'Saltos',
    'BGE se evalúa como BLT (no se invierte la condición con funct3[0]).',
    'BGE salta si rs1 >= rs2 (con signo), es decir, la negación de BLT.')
mut('M26', 'lsb_clear.sv',
    'assign o_data = {i_data[WIDTH-1:1], i_data[0] & ~i_clr};', 'assign o_data = i_data;',
    'Saltos',
    'JALR no pone a cero el bit menos significativo del destino.',
    'JALR: destino = (rs1 + imm) & ~1.')
# ---------------------------------------------------------------- memoria / cargas
mut('M27', 'load_ext.sv',
    "3'b000:  o_load_data = {{(WIDTH-8){i_rdata[7]}},   i_rdata[7:0]};   // LB",
    "3'b000:  o_load_data = {{(WIDTH-8){1'b0}},         i_rdata[7:0]};   // LB",
    'Memoria',
    'LB extiende con ceros en vez de con signo.',
    'LB extiende en signo el byte leído; LBU lo extiende con ceros.')
mut('M28', 'load_ext.sv',
    "3'b101:  o_load_data = {{(WIDTH-16){1'b0}},        i_rdata[15:0]};  // LHU",
    "3'b101:  o_load_data = {{(WIDTH-16){i_rdata[15]}}, i_rdata[15:0]};  // LHU",
    'Memoria',
    'LHU extiende en signo en vez de con ceros.',
    'LHU extiende con ceros la media palabra leída.')
mut('M29', 'mem.sv',
    'mem_array[a0] <= i_wdata[7:0];\n          mem_array[a1] <= i_wdata[15:8];\n        end',
    'mem_array[a0] <= i_wdata[7:0];\n        end',
    'Memoria',
    'SH solo escribe el byte bajo (falta el byte alto de la media palabra).',
    'SH almacena los 16 bits menos significativos de rs2.')
mut('M30', 'wb_stage.sv',
    '.i_d  ({i_pc_imm, i_pc_plus4, i_load_data, i_alu_result}),',
    '.i_d  ({i_pc_plus4, i_pc_imm, i_load_data, i_alu_result}),',
    'Escritura',
    'En el multiplexor de escritura se intercambian PC+4 y PC+imm (JAL/JALR y AUIPC escriben el valor del otro).',
    'JAL/JALR: rd = pc + 4. AUIPC: rd = pc + imm.')
mut('M31', 'register.sv',
    "else if (i_clr)        q <= CLEAR_VALUE;   // flush wins over stall (D-08)\n    else if (i_cen && i_wr) q <= i_data;",
    "else if (i_cen && i_wr) q <= i_data;\n    else if (i_clr)        q <= CLEAR_VALUE;",
    'Registros de pipeline',
    'En el registro genérico la habilitación gana sobre el borrado síncrono (un flush no vacía la etapa si no hay stall).',
    'Vaciado (flush) tiene prioridad sobre carga/retención (D-08).')
