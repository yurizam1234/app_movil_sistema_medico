/// Base de conocimiento y respuestas del chatbot biomédico.
///
/// Lógica pura (sin Flutter ni Firebase) para poder probarla: ver
/// test/chatbot_biomedico_test.dart. Los equipos de Q&Q Medical son los que
/// el administrador cargó en `equipos`; si se agrega un modelo nuevo, sumar
/// su código en [_modelos] de la familia que corresponda.
class ChatbotBiomedico {
  ChatbotBiomedico._();

  static const base = <String, Map<String, String>>{
    // ── Equipos de Q&Q Medical (inventario del hospital) ────────────────
    'gases': {
      'nombre': 'Analizador de Gases en Sangre',
      'marca': 'Radiometer',
      'tipo': 'Laboratorio / punto de atención — Gases, electrolitos y metabolitos',
      'descripcion':
          'Mide pH, pCO₂, pO₂, electrolitos, metabolitos y oximetría en sangre arterial o venosa en pocos minutos.',
      'tipos': '• ABL800 FLEX (laboratorio, alto volumen)\n• ABL90 FLEX (cartucho de sensores)\n• ABL9 (compacto)\n• ABL80 FLEX BASIC (portátil)',
      'mantenimiento':
          '• Revisar calibraciones y control de calidad cada turno\n• Cambiar cartucho de sensores y soluciones según vencimiento o número de pruebas\n• Limpiar y descontaminar el puerto de entrada de muestra a diario\n• Vaciar desechos y revisar tubuladuras\n• Mantenimiento preventivo según cronograma del fabricante',
      'problemas':
          '• Calibración fallida → revisar nivel y vencimiento de soluciones/cartucho y repetir calibración\n• Coágulo u obstrucción en la ruta de muestra → enjuague/descontaminación; usar jeringa heparinizada (safePICO)\n• Burbujas de aire → expulsar el aire de la jeringa antes de inyectar\n• Control fuera de rango → repetir QC con lote nuevo y revisar fecha del cartucho\n• Error de sensor → reemplazar el cartucho o sensor indicado',
    },
    'aqt90': {
      'nombre': 'Analizador de Inmunoensayo AQT90 FLEX',
      'marca': 'Radiometer',
      'tipo': 'Laboratorio / urgencias — Marcadores de emergencia',
      'descripcion':
          'Mide marcadores cardíacos y de emergencia (troponina, NT-proBNP, dímero D, PCR, procalcitonina) en sangre total.',
      'tipos': '• AQT90 FLEX',
      'mantenimiento':
          '• Correr QC diario con controles del fabricante\n• Revisar vencimiento y temperatura de almacenamiento de los cartuchos\n• Vaciar desechos y limpiar el área de carga de tubos\n• Revisar impresora y conexión al LIS\n• Mantenimiento preventivo según fabricante',
      'problemas':
          '• Cartucho rechazado → revisar vencimiento, lote y temperatura de almacenamiento\n• Tubo no detectado → revisar tipo de tubo, tapa y volumen mínimo\n• QC fuera de rango → repetir con control nuevo y recalibrar el lote\n• Error mecánico → reiniciar y revisar que no haya tubos atascados',
    },
    'transcutaneo': {
      'nombre': 'Monitor Transcutáneo TCM5 FLEX',
      'marca': 'Radiometer',
      'tipo': 'Monitoreo no invasivo — tcpO₂ / tcpCO₂',
      'descripcion':
          'Monitorea de forma continua y no invasiva la presión de O₂ y CO₂ a través de la piel; muy usado en neonatología.',
      'tipos': '• TCM5 FLEX',
      'mantenimiento':
          '• Cambiar la membrana del sensor según indique el equipo o si está dañada\n• Calibrar el sensor antes de cada uso\n• Revisar el nivel del gas de calibración\n• Limpiar sensor y anillo de fijación entre pacientes\n• Revisar cable y conector del sensor',
      'problemas':
          '• Calibración fallida → cambiar membrana y electrolito del sensor; revisar gas de calibración\n• Lecturas inestables → revisar fijación del anillo y gel de contacto, evitar entrada de aire\n• Alarma de tiempo/temperatura → reubicar el sensor en otra zona de piel\n• Sin lectura → revisar cable y conector del sensor',
    },
    'quimicaseca': {
      'nombre': 'Analizador de Química Seca',
      'marca': 'Anbio',
      'tipo': 'Laboratorio / punto de atención — Química con tiras',
      'descripcion':
          'Química clínica con tiras o placas listas para usar; no necesita reactivos líquidos.',
      'tipos': '• SHA 200\n• SHA 100',
      'mantenimiento':
          '• Limpiar el compartimiento de lectura y la bandeja de tiras\n• Guardar las tiras selladas y a la temperatura indicada\n• Cargar la tarjeta/código de calibración de cada lote\n• Correr controles diarios',
      'problemas':
          '• Tira no reconocida → cargar el código o la tarjeta de calibración del lote\n• Resultado erróneo → revisar volumen de muestra y tiempo de aplicación\n• Error óptico → limpiar la ventana de lectura y reiniciar',
    },
    'inmunofluorescencia': {
      'nombre': 'Analizador de Inmunofluorescencia',
      'marca': 'Anbio',
      'tipo': 'Laboratorio / punto de atención — Inmunoensayo cuantitativo',
      'descripcion':
          'Lectores de inmunofluorescencia con cartuchos para marcadores cardíacos, inflamatorios, hormonales y otros.',
      'tipos': '• AF 1200\n• AF 100C\n• AF 100S\n• AF 100',
      'mantenimiento':
          '• Limpiar la bandeja/puerto de cartuchos\n• Verificar con cartucho de control o autodiagnóstico al encender\n• Cargar el chip/ID del lote de reactivo\n• Respetar el tiempo de incubación indicado',
      'problemas':
          '• Cartucho no leído → insertarlo en la orientación correcta e ingresar el ID del lote\n• Resultado inválido → revisar volumen de muestra, incubación y vencimiento\n• Error óptico → limpiar la ventana de lectura y reiniciar\n• Impresora sin papel → reponer papel térmico',
    },
    'quimioluminiscencia': {
      'nombre': 'Sistema de Inmunoensayo por Quimioluminiscencia',
      'marca': 'Mindray',
      'tipo': 'Laboratorio — Inmunología',
      'descripcion':
          'Inmunoensayos automatizados (hormonas, marcadores tumorales, infecciosas, cardíacos) por detección de luz.',
      'tipos': '• CL-6000i\n• CL-2600i\n• CL-1200i\n• CL-900i',
      'mantenimiento':
          '• Diario: revisar sustratos, solución de lavado y desechos sólidos (cubetas)\n• Limpiar sondas y estación de lavado\n• Mantener los reactivos refrigerados a bordo y revisar su estabilidad\n• Calibrar por lote y correr QC diario\n• Mantenimiento semanal/mensual según el software del equipo',
      'problemas':
          '• Señal baja / error de sustrato → reemplazar sustrato y revisar temperatura\n• Error de lavado → revisar solución de lavado y agujas de aspiración\n• Contenedor de cubetas lleno → vaciar desechos sólidos\n• QC fuera de rango → recalibrar con el lote actual\n• Coágulo en sonda → limpiar sonda y centrifugar bien las muestras',
    },
    'modular': {
      'nombre': 'Sistema Modular Automatizado',
      'marca': 'Mindray',
      'tipo': 'Laboratorio — Automatización de muestras',
      'descripcion':
          'Líneas que conectan varios analizadores (hematología o química e inmunología) con transporte, carga y descarga automática de tubos.',
      'tipos': '• CAL 6000 (hematología)\n• SAL 6000 (química e inmunología)\n• M-680E (química e inmunología)',
      'mantenimiento':
          '• Revisar el transporte (carriles/cintas) y limpiar residuos\n• Mantener cada módulo con su propio plan\n• Limpiar los lectores de código de barras\n• Revisar la conexión con el LIS\n• Comprobar los sensores de posición de tubos',
      'problemas':
          '• Tubo atascado en el carril → detener la línea y retirar el tubo\n• Código de barras no leído → revisar la etiqueta y limpiar el lector\n• Módulo fuera de línea → revisar comunicación y reiniciar el módulo\n• Muestras sin resultado → revisar reglas de enrutamiento y estado de cada módulo',
    },
    'hematologia': {
      'nombre': 'Analizador Automático de Hematología',
      'marca': 'Mindray',
      'tipo': 'Laboratorio — Hemograma',
      'descripcion':
          'Realiza el hemograma completo (recuento y diferencial de leucocitos, eritrocitos, hemoglobina, plaquetas).',
      'tipos': '• BC-780\n• BC-720\n• BC-6200\n• BC-5180\n• BC-5150\n• BC-30\n• BC-10\n• CX-6000',
      'mantenimiento':
          '• Limpieza diaria con limpiador de sondas/enzimático al cerrar la jornada\n• Revisar reactivos (diluyente, lisantes) y desechos\n• Controles de 3 niveles a diario\n• Calibrar cuando lo indique el QC o tras una reparación\n• Limpiar la apertura de recuento si hay obstrucciones',
      'problemas':
          '• Obstrucción de apertura → ejecutar limpieza de apertura / remojo con limpiador\n• Fondo (background) alto → cebar reactivos y revisar contaminación del diluyente\n• Burbujas → cebar reactivos y revisar tubuladuras\n• Resultados con alarmas → revisar la muestra (coágulos, hemólisis, mezcla)\n• Error de presión/vacío → revisar fugas en tubuladuras y bomba',
    },
    'quimica': {
      'nombre': 'Analizador Automático de Química Sanguínea',
      'marca': 'Mindray',
      'tipo': 'Laboratorio — Bioquímica clínica',
      'descripcion':
          'Determina glucosa, urea, creatinina, perfil lipídico, hepático, enzimas y electrolitos por fotometría.',
      'tipos': '• BS-600M\n• BS-430\n• BS-240 PRO\n• BS-230',
      'mantenimiento':
          '• Diario: limpiar sondas y mezcladores; revisar agua desionizada y desechos\n• Semanal: lavar cubetas de reacción y verificar el blanco de cubetas\n• Revisar la energía de la lámpara fotométrica y reemplazarla al agotarse\n• Calibrar y correr QC por prueba\n• Revisar jeringas y válvulas por fugas',
      'problemas':
          '• Alarma de sonda (coágulo/colisión) → limpiar sonda, retirar coágulos, revisar nivel de muestra\n• Blanco de cubeta alto → lavar o reemplazar cubetas\n• Energía de lámpara baja → reemplazar la lámpara fotométrica\n• Sin agua / desechos llenos → revisar agua desionizada y vaciar desechos\n• QC fuera de rango → recalibrar y revisar reactivo (vencimiento, estabilidad a bordo)',
    },
    'coagulacion': {
      'nombre': 'Analizador de Coagulación',
      'marca': 'Mindray',
      'tipo': 'Laboratorio — Hemostasia',
      'descripcion':
          'Mide tiempo de protrombina (TP/INR), TTPa, fibrinógeno, dímero D y otras pruebas de coagulación.',
      'tipos': '• C3510 (automático)\n• C2000-4 (semiautomático)',
      'mantenimiento':
          '• Revisar reactivos refrigerados y su estabilidad a bordo\n• Limpiar sonda y cubetas; vaciar desechos\n• QC normal y patológico a diario\n• Verificar la temperatura de incubación (37 °C)\n• C2000-4: limpiar pocillos de medición y revisar pipetas',
      'problemas':
          '• "No coagula" → revisar reactivo, temperatura y volumen de plasma\n• QC fuera de rango → reconstituir reactivo nuevo y recalibrar\n• Muestra rechazada → verificar relación sangre/citrato y hemólisis\n• Error de temperatura → esperar estabilización o revisar el calentador',
    },
    'microbiologia': {
      'nombre': 'Equipos de Microbiología',
      'marca': 'Mindray',
      'tipo': 'Laboratorio — Cultivo, antibiograma y turbidimetría',
      'descripcion':
          'Hemocultivo automatizado, antibiograma, dosificación de inóculos y turbidímetros para ajustar la concentración (McFarland).',
      'tipos': '• FA-N240 (cultivo microbiano)\n• AF-300/600 (antibiograma)\n• AP-100 (dosificación)\n• TDR-Z200, TDR-X 060, TDR-X 030 (turbidímetros)',
      'mantenimiento':
          '• Mantener estable la temperatura de incubación y revisar alarmas\n• Limpiar compartimientos y bandejas con desinfectante compatible\n• Verificar el turbidímetro con patrones McFarland\n• Desechar residuos biológicos según bioseguridad\n• Respaldar la base de datos de resultados',
      'problemas':
          '• Frasco o panel no leído → revisar código de barras y posición\n• Turbidez fuera de rango → recalibrar con patrones McFarland y limpiar el tubo\n• Error de temperatura → revisar puerta, ventilación y sensor\n• Falso positivo de crecimiento → revisar frasco, volumen de sangre y tiempo de carga',
    },
    'orina': {
      'nombre': 'Sistema Automático de Análisis de Orina',
      'marca': 'Mindray',
      'tipo': 'Laboratorio — Uroanálisis',
      'descripcion':
          'Analiza química de orina con tiras y, en los modelos EU, el sedimento urinario por imagen.',
      'tipos': '• EU-5600 Pro / 5300 Pro (química + sedimento)\n• UA-600/600T\n• UA-66',
      'mantenimiento':
          '• Diario: limpiar la línea de muestra y la celda de flujo/sedimento\n• Revisar tiras de orina (vencimiento, envase cerrado)\n• Vaciar bandeja de tiras usadas y desechos\n• QC diario con controles positivo y negativo\n• Calibrar el lector con la tira de calibración',
      'problemas':
          '• Tira atascada → limpiar el mecanismo de transporte de tiras\n• Lecturas erróneas → recalibrar con tira de calibración; revisar tiras húmedas o vencidas\n• Imagen de sedimento borrosa → limpiar la celda de flujo y reenfocar\n• Obstrucción → enjuagar la sonda',
    },
    'hemocue': {
      'nombre': 'Sistema HemoCue (punto de atención)',
      'marca': 'HemoCue',
      'tipo': 'POCT — Fotómetros portátiles con microcubetas',
      'descripcion':
          'Equipos portátiles para hemoglobina, glucosa, HbA1c, leucocitos con diferencial y hemoglobina plasmática al lado del paciente.',
      'tipos': '• HbA1c 501\n• WBC DIFF\n• Hb 201+\n• Hb 301\n• Plasma/Low Hb\n• Glucose 201 RT',
      'mantenimiento':
          '• Limpiar el soporte de microcubetas a diario o cuando se ensucie\n• Dejar que haga el autotest al encender\n• Correr controles según el procedimiento del laboratorio\n• Guardar microcubetas cerradas y dentro de su vencimiento\n• Revisar baterías o adaptador',
      'problemas':
          '• Código de error al encender → limpiar soporte de cubetas y óptica, reiniciar\n• Resultados inestables → revisar burbujas y llenado correcto de la microcubeta\n• Cubeta inválida → usar microcubetas del tipo correcto y no vencidas\n• Lecturas altas/bajas → revisar control y temperatura de operación',
    },
    // ── Equipos generales del hospital ──────────────────────────────────
    'ventilador': {
      'nombre': 'Ventilador Mecánico',
      'tipo': 'Equipo de soporte vital — Respiratorio',
      'descripcion':
          'Dispositivo que proporciona soporte ventilatorio a pacientes con insuficiencia respiratoria. Controla flujo, presión y volumen tidal.',
      'tipos': '• Volumétrico (control de volumen)\n• Presométrico (control de presión)\n• CPAP / BiPAP (presión positiva continua)\n• Ventilador de transporte (portátil)',
      'mantenimiento':
          '• Limpiar y reemplazar filtros cada 24 h de uso\n• Revisar circuitos y válvulas semanalmente\n• Calibración de sensores de flujo y presión cada 6 meses\n• Prueba de fugas antes de cada uso\n• Desinfección de circuito del paciente entre usos',
      'problemas':
          '• Alarma presión alta → revisar obstrucción en circuito o vía aérea\n• Alarma desconexión → verificar conexiones del circuito\n• Error flujo → limpiar sensor de flujo\n• Fugas → verificar juntas y tubuladuras',
    },
    'monitor': {
      'nombre': 'Monitor Multiparámetros',
      'tipo': 'Equipo de diagnóstico — Monitoreo continuo',
      'descripcion':
          'Vigilancia continua de signos vitales: ECG, SpO₂, presión arterial no invasiva, temperatura corporal y frecuencia respiratoria.',
      'tipos': '• Monitor de cabecera (unidad fija)\n• Monitor portátil (para traslados)\n• Monitor de transporte UCI',
      'mantenimiento':
          '• Limpiar electrodos y sensores cada turno\n• Verificar nivel de batería semanalmente\n• Calibración del módulo de presión arterial mensual\n• Revisión de cables y conectores mensual\n• Actualización de software semestral',
      'problemas':
          '• ECG con ruido → revisar colocación de electrodos y contacto con la piel\n• SpO₂ sin lectura → revisar perfusión, limpiar sensor óptico\n• Error batería → carga completa o reemplazo de batería\n• Pantalla sin imagen → verificar voltaje de alimentación',
    },
    'desfibrilador': {
      'nombre': 'Desfibrilador / DEA',
      'tipo': 'Equipo de soporte vital — Cardiovascular',
      'descripcion':
          'Dispositivo que administra una descarga eléctrica controlada para restablecer el ritmo cardíaco normal en fibrilación ventricular o taquicardia ventricular sin pulso.',
      'tipos': '• Desfibrilador manual bifásico\n• DEA (Desfibrilador Externo Automático)\n• Desfibrilador cardioversor implantable (DAI)',
      'mantenimiento':
          '• Verificar carga de batería diariamente\n• Revisar parches/paletas antes de cada uso\n• Auto-test del equipo diario (muchos modelos lo hacen automáticamente)\n• Mantenimiento preventivo anual por técnico certificado\n• Verificar fecha de vencimiento de parches cada 3 meses',
      'problemas':
          '• No carga → revisar batería, reemplazar si >2 años\n• Parches no detectados → limpiar conectores, verificar integridad\n• Alarma de batería baja → reemplazar batería inmediatamente\n• Error de ECG → revisar contacto de electrodos con el paciente',
    },
    'bomba': {
      'nombre': 'Bomba de Infusión / Bomba de Jeringa',
      'tipo': 'Equipo terapéutico — Administración de medicamentos',
      'descripcion':
          'Dispositivo electromecánico que administra fluidos intravenosos y medicamentos con flujo exacto y controlado, garantizando precisión en la dosificación.',
      'tipos': '• Bomba volumétrica (grandes volúmenes)\n• Bomba de jeringa (medicamentos concentrados)\n• Bomba de PCA (analgesia controlada por paciente)\n• Bomba enteral (nutrición)',
      'mantenimiento':
          '• Limpiar el mecanismo del cassette/jeringa semanalmente\n• Verificar alarmas y sensores de oclusión mensualmente\n• Calibración de flujo cada 6 meses\n• Revisar batería interna anualmente\n• Purga y limpieza de canales de fluido después de cada uso',
      'problemas':
          '• Alarma oclusión → verificar línea de infusión doblada o pinzada\n• Flujo inexacto → recalibrar o revisar cassette\n• Error de batería → conectar a red y revisar batería\n• Alarma aire en línea → purgar la línea correctamente',
    },
    'electrobistu': {
      'nombre': 'Electrobisturí (Unidad Electroquirúrgica)',
      'tipo': 'Equipo quirúrgico — Energía eléctrica',
      'descripcion':
          'Genera corriente eléctrica de alta frecuencia para cortar tejidos y coagular vasos sanguíneos durante cirugía, minimizando el sangrado.',
      'tipos': '• Monopolar (placa de retorno en paciente)\n• Bipolar (pinzas especializadas)\n• Ultrasónico (harmonic scalpel)\n• Radiofrecuencia (ablación)',
      'mantenimiento':
          '• Inspeccionar cables y conectores antes de cada uso\n• Limpiar el instrumento activo y placa de retorno\n• Verificar potencia de salida mensualmente\n• Revisión de sistema de alarmas de placa trimestralmente\n• Mantenimiento preventivo semestral por técnico',
      'problemas':
          '• Alarma placa → verificar contacto correcto con la piel del paciente\n• Corte ineficiente → aumentar potencia o revisar electrodo activo\n• Interferencia con monitor → separar cables del electrobisturí\n• Quemadura en placa → revisar integridad y colocación de la placa',
    },
    'ecografo': {
      'nombre': 'Ecógrafo / Ultrasonido',
      'tipo': 'Equipo de diagnóstico — Imagen médica',
      'descripcion':
          'Genera imágenes en tiempo real mediante ondas de ultrasonido. Se usa en diagnóstico obstétrico, cardíaco, abdominal, vascular y de partes blandas.',
      'tipos': '• Ecógrafo general (abdomen, obstetricia)\n• Ecocardiógrafo (corazón)\n• Ecógrafo portátil (punto de atención)\n• Doppler (flujo sanguíneo)\n• Ecógrafo 3D/4D',
      'mantenimiento':
          '• Limpiar y desinfectar transductores después de cada uso\n• Revisar cables de transductores semanalmente\n• Calibración de imagen mensual\n• Actualización de software semestral\n• Mantenimiento de sistema de refrigeración anual',
      'problemas':
          '• Imagen con ruido → limpiar transductor, usar gel adecuado\n• Transductor sin imagen → revisar conector y cable\n• Pantalla congelada → reiniciar sistema\n• Imagen oscura → ajustar ganancia y profundidad',
    },
    'rayos': {
      'nombre': 'Equipo de Rayos X',
      'tipo': 'Equipo de diagnóstico — Imagen por radiación',
      'descripcion':
          'Genera radiación ionizante para obtener imágenes diagnósticas de estructuras internas (huesos, tórax, abdomen). Esencial en urgencias y diagnóstico.',
      'tipos': '• Rayos X fijo de sala\n• Rayos X portátil (arco en C)\n• Fluoroscopía (tiempo real)\n• Mamógrafo\n• Tomógrafo (TC / TAC)',
      'mantenimiento':
          '• Verificar integridad del colimador y filtros mensualmente\n• Control de calidad de imagen trimestral\n• Revisión del sistema de refrigeración del tubo semestral\n• Dosimetría y protección radiológica anual\n• Verificar funcionamiento de blindajes y alertas de radiación',
      'problemas':
          '• Imagen sobreexpuesta → reducir kV o mAs\n• Imagen subexpuesta → aumentar técnica radiográfica\n• Artefactos → revisar detector o chasis\n• Equipo no dispara → verificar conexión eléctrica y permisos de usuario',
    },
    'autoclave': {
      'nombre': 'Esterilizador de Vapor (Autoclave)',
      'tipo': 'Equipo de esterilización — Procesamiento de instrumental',
      'descripcion':
          'Esteriliza instrumental médico y quirúrgico mediante vapor de agua saturado a alta temperatura (121–134 °C) y presión. Elimina microorganismos incluyendo esporas.',
      'tipos': '• Autoclave de gravedad (desplazamiento por gravedad)\n• Autoclave de pre-vacío (ciclo rápido)\n• Autoclave de gas plasma (material termosensible)\n• Autoclave de óxido de etileno (ETO)',
      'mantenimiento':
          '• Limpiar cámara interior semanalmente\n• Revisar juntas y sellos de puerta mensualmente\n• Validar ciclos con indicadores biológicos semanalmente\n• Mantenimiento preventivo de válvulas de seguridad semestral\n• Calibración de sensores de presión y temperatura anual',
      'problemas':
          '• Fallo en ciclo → revisar temperatura y presión, verificar carga\n• Fuga de vapor → revisar junta de puerta, reemplazar si necesario\n• Indicador biológico positivo → revalidar ciclo, no usar materiales\n• Error de presión → verificar trampa de vapor y filtros',
    },
    'oximetro': {
      'nombre': 'Oxímetro de Pulso',
      'tipo': 'Equipo de diagnóstico — Monitoreo no invasivo',
      'descripcion':
          'Mide de forma no invasiva la saturación de oxígeno en sangre (SpO₂) y la frecuencia cardíaca mediante luz infrarroja transmitida a través del dedo.',
      'tipos': '• Oxímetro de dedo (portátil)\n• Oxímetro de cabecera (con alarmas)\n• Sensor neonatal (para recién nacidos)\n• Sensor de reflexión (frente)',
      'mantenimiento':
          '• Limpiar sensor con alcohol isopropílico después de cada uso\n• Verificar calibración con oxímetro de referencia mensualmente\n• Revisar cable del sensor semanalmente\n• Reemplazar sensor si la lectura es inconsistente',
      'problemas':
          '• Sin lectura → mejorar perfusión (calentar dedo), limpiar sensor\n• Lectura baja sin causa → verificar con otro dedo o equipo\n• Artefactos por movimiento → usar sensor de frente o neonatal\n• Alarma continua → revisar valores normales del paciente',
    },
    'incubadora': {
      'nombre': 'Incubadora Neonatal',
      'tipo': 'Equipo de soporte vital — Neonatología',
      'descripcion':
          'Proporciona un ambiente térmico controlado y estéril para recién nacidos prematuros o de bajo peso que requieren atención especial fuera del útero materno.',
      'tipos': '• Incubadora cerrada (control de humedad y temperatura)\n• Cuna de calor radiante (acceso abierto para procedimientos)\n• Incubadora de transporte (traslados)',
      'mantenimiento':
          '• Limpiar y desinfectar completamente entre pacientes\n• Verificar temperatura interna vs. sensor cada turno\n• Revisar sistema de humidificación semanalmente\n• Calibración de sensores de temperatura y O₂ mensual\n• Revisión del sistema de alarmas mensual',
      'problemas':
          '• Temperatura inestable → revisar sensor de piel del bebé, verificar corrientes de aire\n• Alarma temperatura alta → revisar configuración y posición del bebé\n• Humedad insuficiente → revisar nivel de agua y calefactor de humidificador\n• Fallo de alarma → revisar batería de respaldo y calibrar',
    },
  };

  /// Palabras que identifican cada familia (sin tildes, en minúsculas).
  static const _palabras = <String, List<String>>{
    'gases':         ['gasometr', 'gases en sangre', 'gases', 'abl', 'safepico'],
    'aqt90':         ['aqt', 'troponina', 'marcadores de emergencia'],
    'transcutaneo':  ['transcutane', 'tcm', 'tcpo2', 'tcpco2'],
    'quimicaseca':   ['quimica seca'],
    'inmunofluorescencia': ['inmunofluoresc', 'fluorescencia'],
    'quimioluminiscencia': ['quimioluminisc', 'quimiolumin'],
    'modular':       ['modular', 'automatizacion de laboratorio'],
    'hematologia':   ['hematolog', 'hemograma', 'contador de celulas'],
    'quimica':       ['quimica sanguinea', 'bioquimic', 'quimica clinica', 'quimica'],
    'coagulacion':   ['coagulaci', 'coagulometr', 'protrombina', 'ttpa'],
    'microbiologia': ['microbio', 'hemocultiv', 'antibiogram', 'turbidimetr', 'mcfarland', 'tdr'],
    'orina':         ['orina', 'uroanalis', 'urianalis', 'sedimento urinario'],
    'hemocue':       ['hemocue', 'hemoglobina', 'hba1c', 'wbc diff'],
    'ventilador':    ['ventilador', 'ventilaci', 'respirador', 'cpap', 'bipap', 'vm-'],
    'monitor':       ['monitor', 'multiparametro', 'ecg', 'electrocardiograma', 'spo2', 'signos vitales'],
    'desfibrilador': ['desfibrilador', 'dea', 'cardioversor', 'fibrilacion', 'descarga'],
    'bomba':         ['bomba', 'infusion', 'perfusion', 'jeringa', 'pca'],
    'electrobistu':  ['electrobisturi', 'bisturi', 'electrocirugia', 'coagulador', 'monopolar', 'bipolar'],
    'ecografo':      ['ecografo', 'ultrasonido', 'ecografia', 'doppler', 'transductor'],
    'rayos':         ['rayos x', 'rayos-x', 'radiografia', 'fluoroscopia', 'tomogr', 'mamogr'],
    'autoclave':     ['autoclave', 'esterilizador', 'esteriliz', 'vapor', 'eto'],
    'oximetro':      ['oximetro', 'oximetria', 'saturacion', 'pulso'],
    'incubadora':    ['incubadora', 'neonatal', 'neonato', 'prematuro', 'cuna de calor'],
  };

  /// Códigos de modelo, comparados sin espacios ni guiones ("BC-6200",
  /// "bc 6200" y "bc6200" son lo mismo). Van antes que las palabras porque
  /// son más precisos.
  static const _modelos = <String, List<String>>{
    'gases':         ['abl800', 'abl90', 'abl9', 'abl80'],
    'aqt90':         ['aqt90'],
    'transcutaneo':  ['tcm5'],
    'quimicaseca':   ['sha200', 'sha100'],
    'inmunofluorescencia': ['af1200', 'af100'],
    'quimioluminiscencia': ['cl6000', 'cl2600', 'cl1200', 'cl900'],
    'modular':       ['cal6000', 'sal6000', 'm680'],
    'hematologia':   ['bc780', 'bc720', 'bc6200', 'bc5180', 'bc5150', 'bc30', 'bc10', 'cx6000'],
    'quimica':       ['bs600', 'bs430', 'bs240', 'bs230'],
    'coagulacion':   ['c3510', 'c2000'],
    'microbiologia': ['fan240', 'af300', 'af600', 'ap100', 'tdrz200', 'tdrx060', 'tdrx030'],
    'orina':         ['eu5600', 'eu5300', 'ua600', 'ua66'],
    'hemocue':       ['hba1c501', 'wbcdiff', 'hb201', 'hb301', 'lowhb', 'glucose201'],
  };

  static const sugerencias = [
    '⚡ Arreglo rápido',
    'Gasómetro ABL90',
    'Hematología BC-6200',
    'Química BS-240',
    'HemoCue',
    'Lista de equipos',
  ];

  static String _sinTildes(String s) => s
      .replaceAll(RegExp('[áàä]'), 'a')
      .replaceAll(RegExp('[éèë]'), 'e')
      .replaceAll(RegExp('[íìï]'), 'i')
      .replaceAll(RegExp('[óòö]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u');

  /// Familia del equipo mencionado, o null.
  static String? equipoDe(String texto) {
    final t = _sinTildes(texto.toLowerCase());
    final compacto = t.replaceAll(RegExp(r'[\s\-_/.+]'), '');
    for (final e in _modelos.entries) {
      if (e.value.any(compacto.contains)) return e.key;
    }
    for (final e in _palabras.entries) {
      if (e.value.any(t.contains)) return e.key;
    }
    return null;
  }

  static String responder(String texto) {
    final input  = _sinTildes(texto.toLowerCase().trim());
    final clave  = equipoDe(input);
    final arreglar = RegExp(
            r'arregl|problem|falla|error|alarma|averia|solucion|no funciona|no enciende|rapido')
        .hasMatch(input);

    if (clave == null) {
      if (RegExp(r'^(hola|buenos|buenas|hi|hey|saludos)').hasMatch(input)) {
        return '¡Hola! ¿Con qué equipo te ayudo? Escribe el nombre o el modelo '
            '(ej: "ABL90", "BC-6200", "ventilador").';
      }
      if (arreglar) {
        return '⚡ **Arreglo rápido**\n\nEscribe el modelo o el equipo con la '
            'falla, por ejemplo:\n• "arreglar BC-6200"\n• "error ABL90"\n'
            '• "alarma bomba de infusión"';
      }
      if (input.contains('mantenim')) {
        return 'Para darte la guía de mantenimiento necesito el equipo. '
            'Ejemplo: "mantenimiento BS-240" o "mantenimiento del ventilador".';
      }
      if (RegExp(r'ayuda|que puedes|lista|todos|cuales|equipos').hasMatch(input)) {
        return _lista();
      }
      return 'No encontré ese equipo. Escribe el nombre o el modelo '
          '(ej: "ABL90", "CL-1200i", "HemoCue", "monitor") o pide la '
          '"lista de equipos".';
    }

    final info = base[clave]!;
    final nombre = info['marca'] != null
        ? '${info['nombre']} — ${info['marca']}'
        : info['nombre']!;
    final etiquetaTipos = info['marca'] != null ? 'Modelos' : 'Tipos';

    if (arreglar) {
      return '⚡ **Arreglo rápido — $nombre**\n\n${info['problemas']}';
    }
    if (input.contains('mantenim') || input.contains('preventivo') || input.contains('limpi')) {
      return '🔧 **Mantenimiento — $nombre**\n\n${info['mantenimiento']}';
    }
    if (RegExp(r'tipo|clase|modelo|cual').hasMatch(input)) {
      return '📋 **$etiquetaTipos — $nombre**\n\n${info['tipos']}';
    }
    return '🏥 **$nombre**\n'
        '📌 *${info['tipo']}*\n\n'
        '${info['descripcion']}\n\n'
        '📋 **$etiquetaTipos:**\n${info['tipos']}\n\n'
        '🔧 **Mantenimiento preventivo:**\n${info['mantenimiento']}\n\n'
        '⚡ **Arreglo rápido:**\n${info['problemas']}';
  }

  static String _lista() {
    final qq = base.entries.where((e) => e.value['marca'] != null);
    final generales = base.entries.where((e) => e.value['marca'] == null);
    return '📋 **Equipos que conozco**\n\n'
        '**Laboratorio (Q&Q Medical):**\n'
        '${qq.map((e) => '• ${e.value['nombre']} — ${e.value['marca']}').join('\n')}\n\n'
        '**Generales:**\n'
        '${generales.map((e) => '• ${e.value['nombre']}').join('\n')}\n\n'
        'Escribe el nombre o el modelo. Para una solución directa: '
        '"arreglar" + modelo (ej: "arreglar BC-6200").';
  }
}
