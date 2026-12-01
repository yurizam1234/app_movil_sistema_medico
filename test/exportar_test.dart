import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:proyect/services/exportar.dart';

void main() {
  final fecha = DateTime(2026, 11, 15);
  const tablas = [
    TablaReporte('Resumen', ['Indicador', 'Valor'], [
      ['Tiempo promedio de reparación', '1 h 30 min'],
      ['Área; con punto y coma', 'dice "hola"'],
    ]),
  ];

  test('el Excel lleva BOM UTF-8, separador ; y escapa comillas', () {
    final bytes = Exportar.excel('Reporte', fecha, tablas);
    expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]); // tildes bien en Excel
    final texto = utf8.decode(bytes.sublist(3));
    expect(texto, contains('Generado;15/11/2026'));
    expect(texto, contains('Indicador;Valor'));
    expect(texto, contains('Tiempo promedio de reparación;1 h 30 min'));
    expect(texto, contains('"Área; con punto y coma";"dice ""hola"""'));
  });

  test('el PDF se genera con tablas y tildes', () async {
    final bytes = await Exportar.pdf('Reporte — prueba', fecha, tablas);
    expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
  });

  test('nombre de archivo con fecha', () {
    expect(Exportar.nombreArchivo('Mis_reportes', fecha, 'csv'),
        'Mis_reportes_2026-11-15.csv');
  });
}
