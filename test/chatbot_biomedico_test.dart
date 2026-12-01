import 'package:flutter_test/flutter_test.dart';
import 'package:proyect/services/chatbot_biomedico.dart';

void main() {
  // Los 48 equipos de Q&Q Medical cargados en `equipos`, por familia.
  const inventario = {
    'gases': ['ABL800', 'ABL90 FLEX', 'ABL9', 'ABL80 FLEX BASIC'],
    'aqt90': ['AQT90 FLEX'],
    'transcutaneo': ['TCM5 FLEX'],
    'quimica': ['BS-600M', 'BS-430', 'BS-240 PRO', 'BS-230'],
    'quimioluminiscencia': ['CL-6000i', 'CL-2600i', 'CL-1200i', 'CL-900i'],
    'hematologia': ['BC-780', 'BC-720', 'BC-6200', 'BC-5180', 'BC-5150',
        'BC-30', 'BC-10', 'CX-6000'],
    'coagulacion': ['C3510', 'C2000-4'],
    'microbiologia': ['FA-N240', 'AF-300/600', 'AP-100', 'TDR-Z200',
        'TDR-X 060', 'TDR-X 030'],
    'orina': ['EU-5600 Pro / 5300 Pro', 'UA-600/600T', 'UA-66'],
    'modular': ['CAL 6000', 'SAL 6000', 'M-680E'],
    'hemocue': ['HbA1c 501', 'WBC DIFF', 'Hb 201+', 'Hb 301', 'Plasma/Low Hb',
        'Glucose 201 RT'],
    'quimicaseca': ['SHA 200', 'SHA 100'],
    'inmunofluorescencia': ['AF 1200', 'AF 100C', 'AF 100S', 'AF 100'],
  };

  test('reconoce los 48 modelos de Q&Q Medical en su familia', () {
    var total = 0;
    inventario.forEach((familia, modelos) {
      for (final m in modelos) {
        expect(ChatbotBiomedico.equipoDe(m), familia, reason: m);
        total++;
      }
    });
    expect(total, 48);
  });

  test('el código del modelo funciona con o sin guion y espacio', () {
    for (final m in ['BC-6200', 'bc 6200', 'bc6200', 'Bc-6200']) {
      expect(ChatbotBiomedico.equipoDe(m), 'hematologia', reason: m);
    }
  });

  test('las tildes no impiden reconocer el equipo', () {
    expect(ChatbotBiomedico.equipoDe('ecógrafo'), 'ecografo');
    expect(ChatbotBiomedico.equipoDe('coagulación'), 'coagulacion');
    expect(ChatbotBiomedico.equipoDe('química seca'), 'quimicaseca');
    // "monitor transcutáneo" no debe confundirse con el monitor de signos.
    expect(ChatbotBiomedico.equipoDe('monitor transcutáneo'), 'transcutaneo');
    // "coagulador" sigue siendo el electrobisturí.
    expect(ChatbotBiomedico.equipoDe('coagulador'), 'electrobistu');
  });

  test('arreglo rápido responde las soluciones del equipo', () {
    final r = ChatbotBiomedico.responder('arreglar BC-6200');
    expect(r, contains('Arreglo rápido'));
    expect(r, contains('apertura'));
    expect(ChatbotBiomedico.responder('⚡ Arreglo rápido'),
        contains('Escribe el modelo'));
  });

  test('la lista incluye los equipos de laboratorio y los generales', () {
    final r = ChatbotBiomedico.responder('lista de equipos');
    expect(r, contains('Sistema HemoCue'));
    expect(r, contains('Ventilador Mecánico'));
  });
}
