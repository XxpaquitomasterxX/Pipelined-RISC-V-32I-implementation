"""Escenarios del nucleo (Tablas 10.7, 11.5 y 12.10 de la especificacion del pipeline)."""

PRE_TXT = ('Todos los programas (salvo BP-01) empiezan con el mismo preámbulo de 8 instrucciones sin riesgos '
           '(x1 = 100, x2 = 5, x3 = 6, x4 = 11, x5 = 3 y tres NOP; en memoria [100] = 11), de modo que la primera '
           'instrucción del escenario está en la dirección 20 (hexadecimal) y entra a IF en el ciclo 9.')

# id, titulo, programa, que se espera, ventanas de ciclos [(c0, c1)], explicacion de la figura
SC = []


def C(**kw):
    SC.append(kw)


# ------------------------------------------------------------------ riesgos
C(id='HZ-01', grp='HZ', title='load-use en rs1',
  prog='lw x6,0(x1) ; add x7,x6,x4',
  exp='Un ciclo de stall (la carga aún no tiene el dato cuando add llega a EXE) y después adelantamiento desde '
      'MEM/WB (fwd_a = 01). x7 = 11 + 11 = 22 (1C).',
  win=[(8, 15)],
  read=['Ciclo 10: lw está en ID y add en IF. Ciclo 11: lw pasa a EXE y add está en ID. La unidad de riesgos ve '
        'mem_read en EXE con rd = x6 = rs1 de add, y activa stall: el PC (28) y el registro IF/ID se congelan '
        '(add sigue en ID en el ciclo 12) e id_ex_clr inserta una burbuja.',
        'Ciclo 12: en EXE está la burbuja; lw está en MEM leyendo la memoria.',
        'Ciclo 13: add llega a EXE con fwd_a = 01: el operando A sale de MEM/WB, donde ya está el dato cargado. '
        'En ese ciclo WB escribe x6 ← 11.',
        'Ciclo 14: el halt (jal x0) está en EXE y redirige; es el ciclo 14 que predice la fórmula '
        '3 + 10 instrucciones + 1 stall. En el ciclo 15 WB escribe x7 ← 1C.'])

C(id='HZ-02', grp='HZ', title='load-use en rs2',
  prog='lw x6,0(x1) ; add x7,x4,x6',
  exp='Igual que HZ-01 pero la dependencia está en rs2: 1 stall y fwd_b = 01. x7 = 1C.',
  win=[(8, 15)],
  read=['En el ciclo 11 se activa stall con la misma forma que en HZ-01, ahora porque rd de lw coincide con rs2.',
        'En el ciclo 13 add está en EXE con fwd_b = 01 (fwd_a = 00): el operando B llega desde MEM/WB.',
        'El halt llega a EXE en el ciclo 14 y en el ciclo 15 se escribe x7 ← 1C.'])

C(id='HZ-03', grp='HZ', title='load seguido de store del mismo registro',
  prog='lw x6,0(x1) ; sw x6,4(x1)',
  exp='El dato del SW depende de la carga: 1 stall y el dato a almacenar se adelanta desde MEM/WB (fwd_b = 01). '
      'En memoria, [104] = 11.',
  win=[(8, 16)],
  read=['Ciclo 11: stall con sw en ID (usa x6 como rs2, el dato a guardar).',
        'Ciclo 13: sw en EXE con fwd_b = 01: el dato de almacenamiento viene de MEM/WB (11).',
        'Ciclo 14: la fila "MEM: escritura" muestra [104] ← 11, la escritura del SW con el valor correcto.'])

C(id='HZ-04', grp='HZ', title='load a x0 (sin riesgo)',
  prog='lw x0,0(x1) ; add x7,x0,x4',
  exp='x0 no es un registro real, así que no hay stall ni adelantamiento: x7 = 0 + 11 = 11 (B) y x0 sigue en 0.',
  win=[(8, 14)],
  read=['No hay stall en ningún ciclo: el PC avanza 20, 24, 28… sin repetirse y nunca aparece una burbuja.',
        'Ciclo 12: add en EXE con fwd_a = 00 (no se adelanta el dato cargado hacia x0).',
        'El halt llega a EXE en el ciclo 13, uno antes que en HZ-01, porque no hay stall. WB escribe x7 ← B y no '
        'escribe x0.'])

C(id='HZ-05', grp='HZ', title='load con una instrucción de separación',
  prog='lw x6,0(x1) ; nop ; add x7,x6,x4',
  exp='Con una instrucción en medio el dato ya está en MEM/WB cuando add llega a EXE: sin stall, fwd_a = 01, x7 = 1C.',
  win=[(8, 15)],
  read=['No hay stall. En el ciclo 13 add está en EXE y lw en WB: fwd_a = 01 toma el dato cargado.',
        'El halt llega a EXE en el ciclo 14 = 3 + 11 instrucciones, sin ciclos extra.'])

C(id='HZ-06', grp='HZ', title='salto que depende de una instrucción ALU anterior',
  prog='add x6,x2,x3 ; beq x6,x4,L ; addi x7,x0,1 ; L: addi x8,x0,2',
  exp='El salto se resuelve en ID y necesita x6, que la instrucción add todavía está calculando en EXE: 1 stall '
      'y luego adelantamiento EX/MEM → comparador (fwd_br_a = 1). 5 + 6 = 11 = x4, así que se toma; como es la '
      'primera vez, el BTB falla y hay una mala predicción (id_redirect). x7 no se escribe; x8 = 2.',
  win=[(9, 17)],
  read=['Ciclo 11: beq en ID y add en EXE: stall (el comparador está en ID y el resultado de add aún no existe).',
        'Ciclo 12: add pasó a MEM; beq sigue en ID con fwd_br_a = 1 (operando desde EX/MEM). Se resuelve tomado; '
        'la predicción fue "no tomado" (no había entrada), así que id_redirect = 1 y bp_update = 1.',
        'Ciclo 13: el addi x7 que se había buscado se descarta (ID muestra la NOP del vaciado) y el PC ya está en L '
        '(2C).',
        'El halt llega a EXE en el ciclo 16 = 3 + 11 + 1 stall + 1 mala predicción.'])

C(id='HZ-07', grp='HZ', title='salto que depende de una carga (y BP-06)',
  prog='lw x6,0(x1) ; beq x6,x0,L ; addi x7,x0,1 ; L: addi x8,x0,2',
  exp='El comparador necesita el dato cargado: 2 stalls (carga en EXE y luego en MEM). x6 = 11 ≠ 0, así que el '
      'salto no se toma y coincide con la predicción: sin redirección, pero sí una actualización del predictor '
      '(BP-06). x7 = 1, x8 = 2.',
  win=[(9, 18)],
  read=['Ciclos 11 y 12: stall dos veces seguidas con beq en ID: primero la carga está en EXE y luego en MEM.',
        'Ciclo 13: el dato ya se escribe en el banco (WB: x6 ← 11) y beq lo lee por el bypass del banco. Se '
        'resuelve no tomado: bp_update = 1 pero id_redirect = 0.',
        'Las dos instrucciones siguientes se ejecutan (x7 ← 1, x8 ← 2). El halt llega a EXE en el ciclo 17 = '
        '3 + 12 + 2 stalls.'])

C(id='HZ-08', grp='HZ', title='salto que depende de una carga con una instrucción en medio',
  prog='lw x6,0(x1) ; nop ; beq x6,x0,L ; addi x7,x0,1 ; L: …',
  exp='Un solo stall (la carga está en MEM cuando beq está en ID); después el operando llega por el bypass del '
      'banco (fwd_br_a = 0).',
  win=[(9, 17)],
  read=['Ciclo 12: beq en ID y lw en MEM: stall de un ciclo.',
        'Ciclo 13: lw en WB escribe x6 y beq lo lee en el mismo ciclo por el bypass del banco; fwd_br_a = 0. No se '
        'toma, bp_update = 1.',
        'El halt llega a EXE en el ciclo 16 = 3 + 12 + 1.'])

C(id='HZ-09', grp='HZ', title='JAL seguido de un salto que depende de su rd (y BP-07, BP-08)',
  prog='jal x10,L ; beq x10,x0,M ; M: addi x7,x0,1 ; L: addi x8,x0,2',
  exp='beq (camino equivocado) depende de x10, el rd de JAL que está en EXE: la unidad pide stall, pero en el mismo '
      'ciclo JAL redirige y beq se descarta. El stall no cuesta ciclos, no hay redirección de ID ni actualización '
      'del predictor, y ni el beq ni el JAL quedan en el BHT/BTB. x10 = 24, x7 = 0, x8 = 2.',
  win=[(8, 16)],
  read=['Ciclo 11: jal en EXE y beq en ID. stall = 1 (beq usa x10), pero a la vez exe_redirect = 1: if_id_clr e '
        'id_ex_clr borran las dos etapas y el PC toma el destino L (2C), según la fila 5 de la Tabla 10.6.',
        'Ciclo 12: ID y EXE contienen NOP/burbuja: el beq nunca se resolvió, por eso id_redirect y bp_update se '
        'quedan en 0.',
        'WB escribe x10 ← 24 (PC + 4 de jal) y luego x8 ← 2; x7 nunca se escribe. El halt llega a EXE en el ciclo 15 = '
        '3 + 10 + 2·1 salto.'])

C(id='HZ-10', grp='HZ', title='JALR cuya base viene de una carga',
  prog='lw x5,8(x1) ; jalr x0,0(x5) ; addi x7 ; addi x9 ; L: addi x8,x0,2',
  exp='JALR usa la ALU/sumador en EXE con la base cargada: 1 stall de load-use y la base se adelanta desde MEM/WB '
      '(fwd_a = 01). El destino es L (30); x7 y x9 no se escriben.',
  win=[(9, 18)],
  read=['Ciclo 11: stall por load-use (jalr en ID usa x5 como rs1).',
        'Ciclo 13: jalr en EXE con fwd_a = 01 y exe_redirect = 1: el PC pasa a 30. Las dos instrucciones buscadas '
        'detrás (addi x7, addi x9) se borran con if_id_clr e id_ex_clr.',
        'Solo x5 y x8 se escriben. El halt llega a EXE en el ciclo 17 = 3 + 11 + 1 stall + 2·1 salto.'])

C(id='HZ-11', grp='HZ', title='sin riesgo falso: el campo rs2 de ADDI es inmediato',
  prog='lw x5,0(x1) ; addi x7,x2,5',
  exp='Los bits 24:20 de addi valen 5 (parte del inmediato) y coinciden con rd = x5 de la carga, pero addi no '
      'usa rs2 (use_rs2 = 0): no debe haber stall. x7 = 5 + 5 = 10 (A).',
  win=[(8, 14)],
  read=['No aparece ningún stall en el ciclo 11, aunque lw (rd = x5) está en EXE y addi en ID.',
        'En el ciclo 12 fwd_b = 10 porque el campo rs2 de addi coincide con rd de lw en MEM, pero no tiene efecto: '
        'addi usa el inmediato como operando B (alu_src_b = 1). Los selectores se calculan siempre a partir de los '
        'campos; solo importan si la instrucción usa ese operando.',
        'El halt llega a EXE en el ciclo 13 (sin ciclos extra) y WB escribe x7 ← A.'])

C(id='HZ-12', grp='HZ', title='sin riesgo falso: el campo rs1 de LUI es inmediato',
  prog='lw x2,0(x1) ; lui x7,0x10',
  exp='En lui x7,0x10 los bits 19:15 valen 2 y coinciden con rd = x2, pero LUI no lee registros (use_rs1 = 0): '
      'sin stall. x7 = 10000 y x2 = 11.',
  win=[(8, 14)],
  read=['Sin stall en el ciclo 11; el halt llega a EXE en el ciclo 13.',
        'En el ciclo 12 fwd_a = 10 por la coincidencia del campo, sin efecto: LUI usa PASS_B y no lee el operando A.',
        'WB escribe x2 ← 11 y x7 ← 10000.'])

# ------------------------------------------------------------------ adelantamiento
C(id='FW-01', grp='FW', title='EX/MEM → operando A',
  prog='add x6,x2,x3 ; sub x7,x6,x5',
  exp='sub necesita x6 un ciclo después de que add lo calcula: fwd_a = 10 (desde EX/MEM), sin stall. x7 = 11 − 3 = 8.',
  win=[(8, 14)],
  read=['Ciclo 12: sub en EXE y add en MEM: fwd_a = 10. No hay stall en toda la ventana.',
        'El halt llega a EXE en el ciclo 13 = 3 + 10. WB escribe x6 ← B y luego x7 ← 8.'])

C(id='FW-02', grp='FW', title='MEM/WB → operando B',
  prog='add x6,x2,x3 ; nop ; sub x7,x5,x6',
  exp='Con una instrucción en medio, x6 está en MEM/WB: fwd_b = 01. x7 = 3 − 11 = FFFFFFF8.',
  win=[(8, 15)],
  read=['Ciclo 13: sub en EXE y add en WB: fwd_b = 01.',
        'El halt llega a EXE en el ciclo 14; WB escribe x7 ← FFFFFFF8 (resultado negativo correcto).'])

C(id='FW-03', grp='FW', title='doble dependencia: gana el valor más reciente',
  prog='add x2,x2,x3 ; add x2,x2,x4 ; add x2,x2,x5',
  exp='En la tercera suma, x2 está a la vez en EX/MEM (segunda suma) y en MEM/WB (primera). Debe ganar EX/MEM '
      '(fwd_a = 10). x2 = 5 + 6 + 11 + 3 = 25 (19).',
  win=[(8, 15)],
  read=['Ciclo 12: la segunda suma en EXE con fwd_a = 10 (la primera está en MEM).',
        'Ciclo 13: la tercera suma en EXE: hay coincidencia en MEM y en WB, y fwd_a = 10 elige EX/MEM.',
        'WB escribe x2 ← B, x2 ← 16 y x2 ← 19 en ciclos consecutivos: cada suma usó el valor anterior correcto.'])

C(id='FW-04', grp='FW', title='x0 nunca se adelanta',
  prog='add x0,x2,x3 ; sub x7,x0,x5',
  exp='add escribe (en teoría) x0, pero x0 vale siempre 0: fwd_a = 00 y x7 = 0 − 3 = FFFFFFFD.',
  win=[(8, 14)],
  read=['Ciclo 12: sub en EXE con fwd_a = 00 aunque rd de add en MEM sea x0.',
        'WB no muestra escritura para add x0 (rd = 0) y escribe x7 ← FFFFFFFD.'])

C(id='FW-05', grp='FW', title='dato de un store adelantado desde EX/MEM',
  prog='add x6,x2,x3 ; sw x6,0(x1)',
  exp='El dato del SW sale de EX/MEM (fwd_b = 10). [100] = 11 (B).',
  win=[(8, 14)],
  read=['Ciclo 12: sw en EXE con fwd_b = 10.',
        'Ciclo 13: "MEM: escritura" muestra [100] ← B.'])

C(id='FW-06', grp='FW', title='adelantamiento de AUIPC, LUI y JAL',
  prog='auipc x6,0x1 ; add x7,x6,x0 ; lui x8,0x12345 ; add x9,x8,x0 ; jal x10,L ; L: add x11,x10,x0',
  exp='El valor adelantado debe ser el que escribirá cada instrucción: PC + imm para AUIPC (20 + 1000 = 1020), el '
      'inmediato para LUI (12345000) y PC + 4 para JAL (34). x7 = 1020, x9 = 12345000, x11 = 34.',
  win=[(8, 20)],
  read=['Ciclo 12: add x7 en EXE con fwd_a = 10; el valor adelantado es PC + imm de auipc (lo elige el mux de '
        'mem_stage con wb_sel = 11).',
        'Ciclo 14: add x9 en EXE con fwd_a = 10 toma 12345000 de lui.',
        'Ciclo 15: jal en EXE redirige a L (34); como L es la instrucción siguiente, solo se pierden los dos ciclos '
        'de la redirección. En el ciclo 17 add x11 está en ID mientras WB escribe x10 ← 34 (PC + 4 de jal): lo recibe '
        'por el bypass del banco, por eso en el ciclo 18 fwd_a = 00.',
        'WB escribe x7 ← 1020, x9 ← 12345000 y x11 ← 34. El halt llega a EXE en el ciclo 19 = 3 + 14 + 2·1.'])

C(id='FW-07', grp='FW', title='tres instrucciones de distancia: bypass del banco',
  prog='add x6,x2,x3 ; nop ; nop ; sub x7,x6,x5',
  exp='Cuando sub está en ID, add está en WB y escribe x6 en ese ciclo: la lectura ya sale correcta por el bypass '
      'del banco, así que en EXE fwd_a = 00. x7 = 8.',
  win=[(8, 16)],
  read=['Ciclo 13: sub en ID y add en WB (x6 ← B): el banco entrega el valor nuevo.',
        'Ciclo 14: sub en EXE con fwd_a = 00. El halt llega a EXE en el ciclo 15.'])

C(id='FW-08', grp='FW', title='EX/MEM → comparador de saltos en ID',
  prog='add x6,x2,x3 ; nop ; beq x6,x4,L ; addi x7 ; L: addi x8,x0,2',
  exp='Con una instrucción de separación, add está en MEM cuando beq está en ID: fwd_br_a = 1 y no hay stall. El '
      'salto se toma (11 = 11) y, al ser la primera vez, hay una mala predicción.',
  win=[(9, 17)],
  read=['Ciclo 12: beq en ID, add en MEM: fwd_br_a = 1, stall = 0. Se resuelve tomado con id_redirect = 1 y '
        'bp_update = 1.',
        'Ciclo 13: el addi x7 buscado se vacía y el PC está en L.',
        'El halt llega a EXE en el ciclo 16 = 3 + 12 + 1 mala predicción.'])

C(id='FW-09', grp='FW', title='base de JALR adelantada desde EX/MEM',
  prog='addi x5,x0,L ; jalr x1,0(x5) ; addi x7 ; L: addi x8,x0,2',
  exp='La base de JALR la calcula la instrucción anterior: fwd_a = 10 y destino L. x1 = 28 (enlace), x7 = 0, x8 = 2.',
  win=[(8, 17)],
  read=['Ciclo 12: jalr en EXE con fwd_a = 10 y exe_redirect = 1 hacia L.',
        'Las dos instrucciones buscadas detrás se borran. WB escribe x5, x1 ← 28 y x8 ← 2.',
        'El halt llega a EXE en el ciclo 16 = 3 + 11 + 2·1 salto.'])

# ------------------------------------------------------------------ prediccion
C(id='BP-01', grp='BP', title='tras el reset todo salto se predice no tomado',
  prog='beq x0,x0,L ; addi x7,x0,1 ; L: addi x8,x0,2   (sin preámbulo)',
  exp='beq se toma pero, con el BHT y el BTB vacíos, la predicción es "no tomado": 1 mala predicción y 1 '
      'actualización. x7 = 0.',
  win=[(1, 7)],
  read=['En el ciclo 1, ID y EXE contienen los valores de reset (NOP). beq está en IF con predicción vacía. Ciclo 2: beq en ID se resuelve tomado: id_redirect = 1 y '
        'bp_update = 1.',
        'Ciclo 3: el addi x7 se vacía (NOP en ID) y el PC ya está en L (8).',
        'El halt llega a EXE en el ciclo 6 = 3 + 2 + 1 mala predicción.'])

C(id='BP-02', grp='BP', title='la segunda ejecución de un salto tomado se predice bien',
  prog='addi x6,x0,2 ; L: beq x0,x0,T ; addi x9 ; T: addi x6,x6,−1 ; bne x6,x0,L ; halt',
  exp='beq se ejecuta dos veces. La primera vez hay mala predicción e instala la entrada; la segunda vez se '
      'predice tomado desde IF y no hay burbuja. bne: tomado la primera vez (mala predicción) y no tomado la '
      'segunda, pero predicho tomado (mala predicción). 3 malas predicciones, 2 stalls (bne depende del addi '
      'anterior) y 4 actualizaciones.',
  win=[(9, 24)],
  read=['Ciclo 11: primer beq en ID (PC 24): id_redirect = 1 y bp_update = 1.',
        'En los ciclos 14 y 15, bne depende de addi x6 en EXE (stall); se resuelve tomado con mala predicción y vuelve a L.',
        'Ciclo 16: beq vuelve a IF y la fila "predicción BPU" muestra →2C: en el ciclo 17 ya se busca T, sin pasar '
        'por el addi x9. En ese ciclo beq está en ID con bp_update = 1 pero sin redirección: la predicción fue correcta.',
        'Ciclo 18: bne también se predice tomado (→24). En el ciclo 19 espera un stall y en el 20 se resuelve no '
        'tomado: id_redirect = 1 lleva el PC a la instrucción siguiente (34).',
        'El halt llega a EXE en el ciclo 23 = 3 + 15 + 2 stalls + 3 malas predicciones.'])

C(id='BP-03', grp='BP', title='lazo de 10 iteraciones ejecutado dos veces',
  prog='addi x7,x0,2 ; O: addi x6,x0,10 ; I: addi x6,x6,−1 ; nop ; bne x6,x0,I ; addi x7,x7,−1 ; nop ; bne x7,x0,O',
  exp='Con el predictor de 1 bit, el lazo interno falla en la primera iteración tomada y en la salida de cada '
      'ejecución (2 por ejecución, 4 en total); el lazo externo falla la primera vez (BTB vacío) y en la salida '
      '(2). Total 6 malas predicciones, 22 actualizaciones, sin stalls (la NOP separa la dependencia).',
  win=[(9, 26), (70, 86)],
  read=['En la primera figura (ciclos 9 a 26), en el primer bne interno (ID en el ciclo 14) hay mala predicción. Desde la segunda '
        'iteración el BPU predice →28 en IF (ciclos 17, 20, 23…) y no hay más redirecciones dentro del lazo: cada '
        'iteración tarda exactamente 3 ciclos.',
        'La segunda figura (ciclos 70 a 86) muestra el final de la segunda ejecución. En el ciclo 79 la última iteración de bne se predice tomada '
        'pero no se toma: id_redirect = 1 (mala predicción de salida). En el ciclo 82 el bne externo se predice '
        'tomado (→24) y en el 83 se resuelve no tomado: otra redirección. (La segunda ejecución del lazo interno '
        'vuelve a fallar en su primera iteración, ciclo 51, porque la salida anterior dejó el BHT en "no tomado".)',
        'El halt llega a EXE en el ciclo 86 = 3 + 77 instrucciones + 6 malas predicciones, como predice la fórmula.'])

C(id='BP-04', grp='BP', title='salto nunca tomado: no ocupa el BTB',
  prog='addi x6,x0,3 ; L: beq x2,x0,T ; addi x6,x6,−1 ; nop ; bne x6,x0,L ; halt ; T: …',
  exp='beq (x2 = 5 ≠ 0) se ejecuta 3 veces sin tomarse: nunca redirige y nunca se instala en el BTB. Las 2 '
      'malas predicciones son del bne (primera vez tomado y salida). 6 actualizaciones.',
  win=[(9, 27)],
  read=['Cada vez que beq pasa por ID (ciclos 11, 16 y 20) hay bp_update = 1 pero id_redirect = 0, y cuando beq '
        'está en IF (PC 24) la fila "predicción BPU" siempre está vacía.',
        'Las dos redirecciones de ID son del bne: la primera ejecución en el ciclo 14 (BTB vacío) y la salida del lazo '
        'en el ciclo 23. En el ciclo 18 bne ya se predice tomado (→24) y acierta.',
        'El halt llega a EXE en el ciclo 26 = 3 + 21 + 2 malas predicciones.',
        'Al final el testbench comprueba que la entrada del BTB para beq sigue inválida.'])

C(id='BP-05', grp='BP', title='dos saltos con el mismo índice y distinta etiqueta',
  prog='A: beq x0,x0,X (en 20) ; 62 × nop ; X: addi x7 (en 11C) ; B: beq x0,x0,Y (en 120) ; addi x9 ; Y: addi x8',
  exp='A (índice 8, etiqueta 0) se instala en el BTB. B (índice 8, etiqueta 1) no debe usar la entrada de A: B se '
      'predice no tomado (2 malas predicciones en total) y al tomarse reemplaza la entrada (etiqueta 1, destino 128).',
  win=[(9, 18)],
  read=['Ciclo 10: A en ID se toma con mala predicción y el PC salta a 11C sin ejecutar las 62 NOP.',
        'Ciclo 12: B entra a IF en 120. Aunque el índice es el de A, la fila "predicción BPU" queda vacía: la '
        'etiqueta no coincide.',
        'Ciclo 13: B en ID se resuelve tomado con id_redirect = 1 y bp_update = 1, y el addi x9 se vacía.',
        'El halt llega a EXE en el ciclo 17 = 3 + 12 + 2 malas predicciones.'])

C(id='BP-07J', grp='BP', title='salto en ID mientras JALR está en EXE (BP-07, BP-08)',
  prog='addi x5,x0,L ; nop ; jalr x0,0(x5) ; beq x0,x0,L ; addi x7 ; L: addi x8,x0,2',
  exp='beq está en ID en el ciclo en que JALR redirige desde EXE: beq es del camino equivocado y no debe resolver '
      'ni actualizar el predictor. JALR tampoco se guarda en el BHT/BTB.',
  win=[(9, 18)],
  read=['Ciclo 13: jalr en EXE (exe_redirect = 1) y beq en ID. beq se descarta: id_redirect = 0 y bp_update = 0.',
        'No hay ningún bp_update en toda la ventana. El halt llega a EXE en el ciclo 17 = 3 + 12 + 2·1.'])
