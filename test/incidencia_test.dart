import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proyect/models/incidencia.dart';

void main() {
  test('lee el formato que escribe RegistrarIncidenciaEnfermeraScreen', () {
    final fecha = DateTime(2026, 9, 1, 10, 30);
    final inc = Incidencia.fromMap('abc123', {
      'equipoId': 'eq1',
      'equipoNombre': 'Monitor Mindray',
      'equipoArea': 'UCI',
      'equipo': {
        'id': 'eq1',
        'nombre': 'Monitor Mindray',
        'marca': 'Mindray',
        'modelo': 'MEC-1200',
        'serie': 'SN-1',
        'area': 'UCI',
      },
      'tipo': 'Avería',
      'descripcion': 'No enciende',
      'estado': 'Pendiente',
      'enfermeraId': 'uid-enf',
      'tecnicoId': null,
      'fotos': ['https://example.com/a.jpg'],
      'fechaCreacion': Timestamp.fromDate(fecha),
      'historial': [
        {
          'fecha': Timestamp.fromDate(fecha),
          'descripcion': 'Incidencia registrada por enfermera',
          'estado': 'Pendiente',
          'autor': 'uid-enf',
        }
      ],
    });

    expect(inc.id, 'abc123');
    expect(inc.equipoNombre, 'Monitor Mindray');
    expect(inc.equipoMarca, 'Mindray');
    expect(inc.equipoSerie, 'SN-1');
    expect(inc.area, 'UCI');
    expect(inc.tipoIncidencia, 'Avería');
    expect(inc.solicitanteId, 'uid-enf');
    expect(inc.fotografias, ['https://example.com/a.jpg']);
    expect(inc.fechaCreacion, fecha);
    expect(inc.tieneTecnico, isFalse);
    expect(inc.historial.single.estado, 'Pendiente');
  });

  test('toJson → fromMap conserva los datos', () {
    final original = Incidencia(
      id: 'x',
      equipoId: 'eq2',
      equipoNombre: 'Bomba Baxter',
      equipoMarca: 'Baxter',
      equipoModelo: 'AS50',
      equipoSerie: 'SN-2',
      equipoCodigoQR: 'QR-2',
      area: 'Pediatría',
      tipoIncidencia: 'Calibración',
      descripcion: 'Requiere calibración',
      estado: 'Asignada',
      tecnicoId: 'tec1',
      tecnicoNombre: 'Ing. Rojas',
      solicitanteId: 'enf1',
      solicitanteNombre: 'Enf. García',
      fechaCreacion: DateTime(2026, 8, 15),
    );

    final copia = Incidencia.fromMap('x', original.toJson());
    expect(copia.equipoCodigoQR, 'QR-2');
    expect(copia.area, 'Pediatría');
    expect(copia.tipoIncidencia, 'Calibración');
    expect(copia.tecnicoNombre, 'Ing. Rojas');
    expect(copia.tieneTecnico, isTrue);
    expect(copia.fechaCreacion, original.fechaCreacion);
  });

  test('lee los comentarios que guarda DetalleOrdenScreen', () {
    final fecha = Timestamp.fromDate(DateTime(2026, 11, 14));
    final inc = Incidencia.fromMap('c1', {
      'equipoNombre': 'Monitor de Signos Vitales',
      'estado': 'Resuelta',
      'enfermeraId': 'uid-enf',
      'fechaCreacion': fecha,
      'comentarios': [
        {'texto': 'Se cambió el cable', 'autor': 'uid-bio', 'timestamp': fecha},
        'Comentario antiguo',
      ],
      'historial': [
        {'fecha': fecha, 'descripcion': 'Nota', 'estado': null, 'autor': 'uid-bio'},
      ],
    });

    expect(inc.comentarios, ['Se cambió el cable', 'Comentario antiguo']);
    expect(inc.historial.single.estado, '');
  });
}
