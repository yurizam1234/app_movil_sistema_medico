import 'package:cloud_firestore/cloud_firestore.dart';

// ── Historia del ciclo de vida de la incidencia ──────────────────────────
class HistorialItem {
  final DateTime fecha;
  final String descripcion;
  final String estado;
  final String? autor;

  const HistorialItem({
    required this.fecha,
    required this.descripcion,
    required this.estado,
    this.autor,
  });

  factory HistorialItem.fromJson(Map<String, dynamic> j) => HistorialItem(
        fecha: j['fecha'] != null
            ? (j['fecha'] as Timestamp).toDate()
            : DateTime.now(),
        descripcion: j['descripcion'] ?? '',
        estado: j['estado'] ?? '',
        autor: j['autor'],
      );

  Map<String, dynamic> toJson() => {
        'fecha': Timestamp.fromDate(fecha),
        'descripcion': descripcion,
        'estado': estado,
        if (autor != null) 'autor': autor,
      };
}

// ── Modelo principal ─────────────────────────────────────────────────────
class Incidencia {
  final String id;
  final String equipoId;
  final String equipoNombre;
  final String equipoMarca;
  final String equipoModelo;
  final String equipoSerie;
  final String equipoCodigoQR;
  final String area;
  final String tipoIncidencia;
  final String descripcion;
  final String estado; // Pendiente | Asignada | En Proceso | Resuelta
  final String? tecnicoId;
  final String? tecnicoNombre;
  final String solicitanteId;
  final String solicitanteNombre;
  final DateTime fechaCreacion;
  final List<String> fotografias;
  final List<HistorialItem> historial;
  final List<String> comentarios;

  const Incidencia({
    required this.id,
    required this.equipoId,
    required this.equipoNombre,
    required this.equipoMarca,
    required this.equipoModelo,
    required this.equipoSerie,
    required this.equipoCodigoQR,
    required this.area,
    required this.tipoIncidencia,
    required this.descripcion,
    required this.estado,
    this.tecnicoId,
    this.tecnicoNombre,
    required this.solicitanteId,
    required this.solicitanteNombre,
    required this.fechaCreacion,
    this.fotografias = const [],
    this.historial = const [],
    this.comentarios = const [],
  });

  bool get tieneTecnico => tecnicoId != null && tecnicoId!.isNotEmpty;

  // ── Firestore ──────────────────────────────────────────────────────────
  // Acepta tanto los nombres de este modelo como los que escribe
  // RegistrarIncidenciaEnfermeraScreen (enfermeraId, tipo, fotos, equipo{...}).
  factory Incidencia.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Incidencia.fromMap(doc.id, doc.data()!);

  factory Incidencia.fromMap(String id, Map<String, dynamic> j) {
    final equipo = Map<String, dynamic>.from(j['equipo'] as Map? ?? {});
    String str(String key, [String? alt, String? equipoKey]) =>
        (j[key] ?? (alt != null ? j[alt] : null) ??
                (equipoKey != null ? equipo[equipoKey] : null) ??
                '')
            .toString();
    final fecha = j['fechaCreacion'];

    return Incidencia(
      id: id,
      equipoId: str('equipoId', null, 'id'),
      equipoNombre: str('equipoNombre', null, 'nombre'),
      equipoMarca: str('equipoMarca', null, 'marca'),
      equipoModelo: str('equipoModelo', null, 'modelo'),
      equipoSerie: str('equipoSerie', null, 'serie'),
      equipoCodigoQR: str('equipoCodigoQR', null, 'codigoQR'),
      area: str('area', 'equipoArea', 'area'),
      tipoIncidencia: str('tipoIncidencia', 'tipo'),
      descripcion: str('descripcion'),
      estado: j['estado'] ?? 'Pendiente',
      tecnicoId: j['tecnicoId'],
      tecnicoNombre: j['tecnicoNombre'],
      solicitanteId: str('solicitanteId', 'enfermeraId'),
      solicitanteNombre: str('solicitanteNombre', 'enfermeraNombre'),
      fechaCreacion: fecha is Timestamp ? fecha.toDate() : DateTime.now(),
      fotografias: List<String>.from(j['fotografias'] ?? j['fotos'] ?? []),
      historial: (j['historial'] as List<dynamic>? ?? [])
          .map((h) => HistorialItem.fromJson(Map<String, dynamic>.from(h as Map)))
          .toList(),
      // DetalleOrdenScreen guarda cada comentario como mapa
      // {texto, autor, timestamp}; los antiguos eran texto plano.
      comentarios: (j['comentarios'] as List<dynamic>? ?? [])
          .map((c) => c is Map ? (c['texto'] ?? '').toString() : c.toString())
          .where((c) => c.isNotEmpty)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'equipoId': equipoId,
        'equipoNombre': equipoNombre,
        'equipoMarca': equipoMarca,
        'equipoModelo': equipoModelo,
        'equipoSerie': equipoSerie,
        'equipoCodigoQR': equipoCodigoQR,
        'area': area,
        'tipoIncidencia': tipoIncidencia,
        'descripcion': descripcion,
        'estado': estado,
        'tecnicoId': tecnicoId,
        'tecnicoNombre': tecnicoNombre,
        'solicitanteId': solicitanteId,
        'solicitanteNombre': solicitanteNombre,
        'fechaCreacion': Timestamp.fromDate(fechaCreacion),
        'fotografias': fotografias,
        'historial': historial.map((h) => h.toJson()).toList(),
        'comentarios': comentarios,
      };
}
