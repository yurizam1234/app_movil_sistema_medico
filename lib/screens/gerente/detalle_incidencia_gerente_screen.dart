import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../config/app_colors.dart';
import '../../models/incidencia.dart';
import '../../widgets/foto_remota.dart';
import '../../widgets/mantenimiento_card.dart';
import '../../widgets/status_chip.dart';

// ═══════════════════════════════════════════════════════════════════════
//  DETALLE DE INCIDENCIA — gerencia (solo lectura, en tiempo real)
// ═══════════════════════════════════════════════════════════════════════
class DetalleIncidenciaGerenteScreen extends StatefulWidget {
  final String incidenciaId;
  const DetalleIncidenciaGerenteScreen({super.key, required this.incidenciaId});

  @override
  State<DetalleIncidenciaGerenteScreen> createState() =>
      _DetalleIncidenciaGerenteScreenState();
}

class _DetalleIncidenciaGerenteScreenState
    extends State<DetalleIncidenciaGerenteScreen> {
  final _nombres = <String, String>{}; // uid → nombre

  Future<void> _cargarNombres(Iterable<String?> ids) async {
    for (final id in ids.whereType<String>().toSet()) {
      if (id.isEmpty || _nombres.containsKey(id)) continue;
      _nombres[id] = '';
      try {
        final d = await FirebaseFirestore.instance.collection('usuarios').doc(id).get();
        final n = (d.data()?['nombre'] ?? '').toString();
        if (mounted && n.isNotEmpty) setState(() => _nombres[id] = n);
      } catch (_) {}
    }
  }

  String _fecha(DateTime f) =>
      '${f.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}/${f.year} '
      '${f.hour.toString().padLeft(2, '0')}:${f.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('incidencias')
          .doc(widget.incidenciaId)
          .snapshots(),
      builder: (context, snap) {
        Incidencia? inc;
        if (snap.data?.exists ?? false) {
          try {
            inc = Incidencia.fromFirestore(snap.data!);
          } catch (_) {}
        }
        if (inc != null) {
          _cargarNombres([
            inc.tecnicoId,
            inc.solicitanteId,
            ...inc.historial.map((h) => h.autor),
          ]);
        }
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            title: Text(inc?.equipoNombre.isNotEmpty == true
                ? inc!.equipoNombre
                : 'Incidencia'),
          ),
          body: snap.hasError
              ? const Center(child: Text('No se pudo cargar la incidencia'))
              : inc == null
                  ? const Center(child: CircularProgressIndicator())
                  : _contenido(inc),
        );
      },
    );
  }

  Widget _contenido(Incidencia i) {
    final tecnico = i.tieneTecnico
        ? (_nombres[i.tecnicoId]?.isNotEmpty == true ? _nombres[i.tecnicoId]! : 'Asignado')
        : 'Sin asignar';
    final solicitante = _nombres[i.solicitanteId]?.isNotEmpty == true
        ? _nombres[i.solicitanteId]!
        : '—';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(children: [
          const Text('Estado:', style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(width: 8),
          StatusChip(estado: i.estado),
        ]),
        const SizedBox(height: 12),
        _Seccion('Equipo', [
          _Dato('Equipo', i.equipoNombre),
          _Dato('Marca / modelo',
              [i.equipoMarca, i.equipoModelo].where((s) => s.isNotEmpty).join(' · ')),
          _Dato('Serie', i.equipoSerie),
          _Dato('Área', i.area),
        ]),
        _Seccion('Incidencia', [
          _Dato('Tipo', i.tipoIncidencia),
          _Dato('Descripción', i.descripcion),
          _Dato('Reportada', _fecha(i.fechaCreacion)),
          _Dato('Solicitada por', solicitante),
          _Dato('Técnico', tecnico),
        ]),
        MantenimientosDeIncidencia(incidenciaId: i.id),
        if (i.fotografias.isNotEmpty)
          _Seccion('Fotos (${i.fotografias.length})', [
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                for (final f in i.fotografias)
                  ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: FotoRemota(f)),
              ],
            ),
          ]),
        if (i.comentarios.isNotEmpty)
          _Seccion('Observaciones del técnico',
              [for (final c in i.comentarios) _Dato('•', c)]),
        if (i.historial.isNotEmpty)
          _Seccion('Historial', [
            for (final h in i.historial)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 4, right: 8),
                      child: Icon(Icons.circle, size: 10, color: AppColors.primary),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(h.descripcion, style: const TextStyle(fontSize: 13.5)),
                          Text(
                            [
                              _fecha(h.fecha),
                              if (h.estado.isNotEmpty) h.estado,
                              if (_nombres[h.autor]?.isNotEmpty == true) _nombres[h.autor]!,
                            ].join(' · '),
                            style: const TextStyle(
                                color: AppColors.textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ]),
      ],
    );
  }
}

class _Seccion extends StatelessWidget {
  final String titulo;
  final List<Widget> hijos;
  const _Seccion(this.titulo, this.hijos);

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: AppColors.primary)),
            const SizedBox(height: 8),
            ...hijos,
          ],
        ),
      );
}

class _Dato extends StatelessWidget {
  final String label, valor;
  const _Dato(this.label, this.valor);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: label == '•' ? 16 : 120,
              child: Text(label,
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 13)),
            ),
            Expanded(
              child: Text(valor.isEmpty ? '—' : valor,
                  style: const TextStyle(fontSize: 13.5)),
            ),
          ],
        ),
      );
}
