import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proyect/services/reporte_general.dart';

void main() {
  final t0 = DateTime(2026, 11, 10, 8);
  Timestamp ts(DateTime d) => Timestamp.fromDate(d);

  ReporteGeneral reporte() => ReporteGeneral.calcular(
        equipos: [
          {'nombre': 'BC-6200', 'estado': 'Operativo'},
          {'nombre': 'ABL90', 'estado': 'Fuera de servicio'},
        ],
        incidencias: [
          {
            'equipoNombre': 'BC-6200',
            'equipoArea': 'Laboratorio clínico',
            'tipo': 'Falla eléctrica',
            'estado': 'Resuelta',
            'tecnicoId': 'bio1',
            'fechaCreacion': ts(t0),
            'historial': [
              {'estado': 'Pendiente', 'fecha': ts(t0)},
              {'estado': 'Asignada', 'fecha': ts(t0.add(const Duration(hours: 2)))},
            ],
          },
          {
            'equipoNombre': 'ABL90',
            'equipoArea': 'UCI',
            'estado': 'Pendiente',
            'tecnicoId': null,
            'fechaCreacion': ts(t0.add(const Duration(days: 1))),
          },
        ],
        mantenimientos: [
          {
            'horaInicio': ts(t0),
            'horaFin': ts(t0.add(const Duration(hours: 3))),
          },
        ],
        nombres: {'bio1': 'luiz enrrique'},
        ahora: t0,
      );

  test('calcula los indicadores con datos reales', () {
    final r = reporte();
    expect(r.totalEquipos, 2);
    expect(r.fueraServicio, 1);
    expect(r.totalIncidencias, 2);
    expect(r.abiertas, 1);
    expect(r.resueltas, 1);
    expect(r.tiempoRespuesta, 2.0);  // registrada → aceptada
    expect(r.tiempoReparacion, 3.0); // duración del mantenimiento
    expect(r.biomedicos.single.nombre, 'luiz enrrique');
    expect(r.incidencias.first.equipo, 'ABL90'); // más reciente primero
    expect(r.incidencias.first.tecnico, 'Sin asignar');
  });

  test('sin datos no inventa tiempos', () {
    final r = ReporteGeneral.calcular(
        equipos: [], incidencias: [], mantenimientos: [], nombres: {});
    expect(r.tiempoRespuesta, isNull);
    expect(ReporteGeneral.horas(r.tiempoRespuesta), 'Sin datos');
  });

  test('genera un PDF válido (con tildes)', () async {
    final bytes = await reporte().pdf();
    expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });
}
