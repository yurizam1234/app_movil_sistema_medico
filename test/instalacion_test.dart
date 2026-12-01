import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proyect/models/instalacion.dart';

void main() {
  test('toJson → fromJson conserva los datos de la instalación', () {
    final fecha = DateTime(2026, 11, 10);
    final original = Instalacion(
      id: 'ins1',
      hospital: 'Hospital Viedma',
      servicio: 'Laboratorio clínico',
      equipo: 'Analizador automático de hematología BC-6200',
      marca: 'Mindray',
      modelo: 'BC-6200',
      serie: 'SN-123',
      fechaInstalacion: fecha,
      fotos: const ['firestore://fotos/abc'],
      estado: Instalacion.pendiente,
      registradoPor: 'uid-bio',
      registradoNombre: 'luiz enrrique',
    );

    final copia = Instalacion.fromJson('ins1', {
      ...original.toJson(),
      'fechaRegistro': Timestamp.fromDate(fecha),
    });

    expect(copia.hospital, 'Hospital Viedma');
    expect(copia.serie, 'SN-123');
    expect(copia.fechaInstalacion, fecha);
    expect(copia.fotos, ['firestore://fotos/abc']);
    expect(copia.estado, Instalacion.pendiente);
    expect(copia.motivoRechazo, isNull);
  });

  test('una instalación nueva siempre se registra como Pendiente', () {
    final i = Instalacion.fromJson('x', {'equipo': 'Monitor'});
    expect(i.estado, Instalacion.pendiente);
    expect(i.fotos, isEmpty);
  });
}
