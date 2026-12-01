import 'package:cloud_firestore/cloud_firestore.dart';

/// Instalación de un equipo en un hospital, registrada por un biomédico y
/// aprobada o rechazada por un administrador (colección `instalaciones`).
class Instalacion {
  static const pendiente = 'Pendiente';
  static const aprobada  = 'Aprobada';
  static const rechazada = 'Rechazada';

  final String id;
  final String hospital;
  final String servicio;
  final String equipo;
  final String marca;
  final String modelo;
  final String serie;
  final DateTime fechaInstalacion;
  final List<String> fotos;
  final String observaciones;
  final String estado;
  final String registradoPor;
  final String registradoNombre;
  final DateTime? fechaRegistro;
  final String? revisadoPor;
  final String? revisadoNombre;
  final DateTime? fechaRevision;
  final String? motivoRechazo;

  const Instalacion({
    required this.id,
    required this.hospital,
    required this.servicio,
    required this.equipo,
    required this.marca,
    required this.modelo,
    required this.serie,
    required this.fechaInstalacion,
    required this.fotos,
    required this.estado,
    required this.registradoPor,
    this.observaciones = '',
    this.registradoNombre = '',
    this.fechaRegistro,
    this.revisadoPor,
    this.revisadoNombre,
    this.fechaRevision,
    this.motivoRechazo,
  });

  factory Instalacion.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Instalacion.fromJson(doc.id, doc.data()!);

  factory Instalacion.fromJson(String id, Map<String, dynamic> j) {
    DateTime? fecha(Object? v) => v is Timestamp ? v.toDate() : null;
    return Instalacion(
      id: id,
      hospital: (j['hospital'] ?? '').toString(),
      servicio: (j['servicio'] ?? '').toString(),
      equipo: (j['equipo'] ?? '').toString(),
      marca: (j['marca'] ?? '').toString(),
      modelo: (j['modelo'] ?? '').toString(),
      serie: (j['serie'] ?? '').toString(),
      fechaInstalacion: fecha(j['fechaInstalacion']) ?? DateTime.now(),
      fotos: (j['fotos'] as List<dynamic>? ?? []).map((f) => f.toString()).toList(),
      observaciones: (j['observaciones'] ?? '').toString(),
      estado: (j['estado'] ?? pendiente).toString(),
      registradoPor: (j['registradoPor'] ?? '').toString(),
      registradoNombre: (j['registradoNombre'] ?? '').toString(),
      fechaRegistro: fecha(j['fechaRegistro']),
      revisadoPor: j['revisadoPor'] as String?,
      revisadoNombre: j['revisadoNombre'] as String?,
      fechaRevision: fecha(j['fechaRevision']),
      motivoRechazo: j['motivoRechazo'] as String?,
    );
  }

  /// Campos que escribe el biomédico al registrar o corregir.
  Map<String, dynamic> toJson() => {
        'hospital': hospital,
        'servicio': servicio,
        'equipo': equipo,
        'marca': marca,
        'modelo': modelo,
        'serie': serie,
        'fechaInstalacion': Timestamp.fromDate(fechaInstalacion),
        'fotos': fotos,
        'observaciones': observaciones,
        'estado': estado,
        'registradoPor': registradoPor,
        'registradoNombre': registradoNombre,
      };
}
