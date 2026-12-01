import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'exportar.dart';

class RankItem {
  final String nombre;
  final int valor;
  const RankItem(this.nombre, this.valor);
}

/// Fila de incidencia para el anexo del PDF.
class FilaIncidencia {
  final DateTime fecha;
  final String equipo, area, tipo, estado, tecnico;
  const FilaIncidencia(this.fecha, this.equipo, this.area, this.tipo,
      this.estado, this.tecnico);
}

/// Indicadores generales (administrador y gerencia), calculados con los
/// datos reales de Firestore. Lo usan la pantalla de reportes y el PDF.
class ReporteGeneral {
  final DateTime generado;
  final int totalEquipos, fueraServicio, totalIncidencias, abiertas, resueltas;
  /// Horas promedio: de registrada a aceptada / duración del mantenimiento.
  final double? tiempoRespuesta, tiempoReparacion;
  final List<RankItem> biomedicos, equiposFallas, areas;
  final List<FilaIncidencia> incidencias;

  const ReporteGeneral({
    required this.generado,
    required this.totalEquipos,
    required this.fueraServicio,
    required this.totalIncidencias,
    required this.abiertas,
    required this.resueltas,
    required this.tiempoRespuesta,
    required this.tiempoReparacion,
    required this.biomedicos,
    required this.equiposFallas,
    required this.areas,
    required this.incidencias,
  });

  static const _cerradas = ['Resuelta', 'Cerrada', 'Rechazada'];

  static Future<ReporteGeneral> cargar() async {
    final db = FirebaseFirestore.instance;
    final r = await Future.wait([
      db.collection('equipos').get(),
      db.collection('incidencias').get(),
      db.collection('mantenimientos').get(),
      db.collection('usuarios').where('rol', isEqualTo: 'biomedico').get(),
    ]);
    final nombres = {
      for (final u in r[3].docs) u.id: (u.data()['nombre'] ?? u.id).toString(),
    };
    return calcular(
      equipos: r[0].docs.map((d) => d.data()).toList(),
      incidencias: r[1].docs.map((d) => d.data()).toList(),
      mantenimientos: r[2].docs.map((d) => d.data()).toList(),
      nombres: nombres,
    );
  }

  /// Cálculo puro (sin Firestore) para poder probarlo.
  static ReporteGeneral calcular({
    required List<Map<String, dynamic>> equipos,
    required List<Map<String, dynamic>> incidencias,
    required List<Map<String, dynamic>> mantenimientos,
    required Map<String, String> nombres,
    DateTime? ahora,
  }) {
    DateTime? fecha(Object? v) => v is Timestamp ? v.toDate() : null;
    String txt(Object? v, [String vacio = '']) {
      final s = (v ?? '').toString().trim();
      return s.isEmpty ? vacio : s;
    }

    final bios = <String, int>{}, fallas = <String, int>{}, areas = <String, int>{};
    var resueltas = 0, abiertas = 0;
    final respuestas = <double>[];
    final filas = <FilaIncidencia>[];

    for (final d in incidencias) {
      final estado = txt(d['estado'], 'Pendiente');
      if (estado == 'Resuelta' || estado == 'Cerrada') resueltas++;
      if (!_cerradas.contains(estado)) abiertas++;

      final tecnicoId = d['tecnicoId'] as String?;
      final tecnico = tecnicoId == null ? '' : (nombres[tecnicoId] ?? '');
      if (tecnico.isNotEmpty) bios[tecnico] = (bios[tecnico] ?? 0) + 1;

      final equipo = txt(d['equipoNombre'], 'Equipo');
      final area = txt(d['equipoArea'] ?? d['area'], 'Sin área');
      fallas[equipo] = (fallas[equipo] ?? 0) + 1;
      areas[area] = (areas[area] ?? 0) + 1;

      // Tiempo de respuesta: del registro al primer paso a "Asignada".
      final creada = fecha(d['fechaCreacion']);
      if (creada != null) {
        final hist = (d['historial'] as List<dynamic>? ?? [])
            .whereType<Map>()
            .where((h) => h['estado'] == 'Asignada')
            .map((h) => fecha(h['fecha']))
            .whereType<DateTime>()
            .toList()
          ..sort();
        if (hist.isNotEmpty && hist.first.isAfter(creada)) {
          respuestas.add(hist.first.difference(creada).inMinutes / 60);
        }
      }

      filas.add(FilaIncidencia(creada ?? DateTime(2000), equipo, area,
          txt(d['tipo'] ?? d['tipoIncidencia'], '-'), estado,
          tecnico.isEmpty ? (tecnicoId == null ? 'Sin asignar' : '-') : tecnico));
    }

    final reparaciones = <double>[];
    for (final m in mantenimientos) {
      final ini = fecha(m['horaInicio']), fin = fecha(m['horaFin']);
      if (ini != null && fin != null && fin.isAfter(ini)) {
        reparaciones.add(fin.difference(ini).inMinutes / 60);
      }
    }

    List<RankItem> top(Map<String, int> m) => (m.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
        .take(5)
        .map((e) => RankItem(e.key, e.value))
        .toList();
    double? prom(List<double> v) =>
        v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;

    filas.sort((a, b) => b.fecha.compareTo(a.fecha));
    return ReporteGeneral(
      generado: ahora ?? DateTime.now(),
      totalEquipos: equipos.length,
      fueraServicio:
          equipos.where((e) => e['estado'] == 'Fuera de servicio').length,
      totalIncidencias: incidencias.length,
      abiertas: abiertas,
      resueltas: resueltas,
      tiempoRespuesta: prom(respuestas),
      tiempoReparacion: prom(reparaciones),
      biomedicos: top(bios),
      equiposFallas: top(fallas),
      areas: top(areas),
      incidencias: filas,
    );
  }

  static String horas(double? h) => h == null ? 'Sin datos' : '${h.toStringAsFixed(1)} h';

  /// Tablas del reporte (las mismas para PDF y Excel).
  List<TablaReporte> tablas() {
    List<List<String>> rank(List<RankItem> l) =>
        [for (var i = 0; i < l.length; i++) ['${i + 1}', l[i].nombre, '${l[i].valor}']];
    return [
      TablaReporte('Indicadores principales', ['Indicador', 'Valor'], [
        ['Equipos registrados', '$totalEquipos'],
        ['Equipos fuera de servicio', '$fueraServicio'],
        ['Total de incidencias', '$totalIncidencias'],
        ['Incidencias abiertas', '$abiertas'],
        ['Incidencias resueltas', '$resueltas'],
        ['Tiempo promedio de respuesta', horas(tiempoRespuesta)],
        ['Tiempo promedio de reparación', horas(tiempoReparacion)],
      ]),
      TablaReporte('Biomédicos con mayor carga', ['#', 'Biomédico', 'Incidencias'],
          rank(biomedicos)),
      TablaReporte('Equipos con más fallas', ['#', 'Equipo', 'Fallas'],
          rank(equiposFallas)),
      TablaReporte('Áreas con más incidencias', ['#', 'Área', 'Casos'], rank(areas)),
      TablaReporte(
        'Detalle de incidencias (${incidencias.length})',
        ['Fecha', 'Equipo', 'Área', 'Tipo', 'Estado', 'Técnico'],
        [
          for (final i in incidencias)
            [Exportar.fecha(i.fecha), i.equipo, i.area, i.tipo, i.estado, i.tecnico],
        ],
      ),
    ];
  }

  static const titulo = 'MedControl - Reporte general';

  Future<Uint8List> pdf() => Exportar.pdf(titulo, generado, tablas());
  Uint8List excel() => Exportar.excel(titulo, generado, tablas());
}
