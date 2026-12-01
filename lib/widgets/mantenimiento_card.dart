import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../config/app_colors.dart';
import 'foto_remota.dart';

/// Mantenimientos registrados para una incidencia, para mostrarlos dentro
/// del detalle de la solicitud (enfermera, biomédico y gerencia).
/// No muestra nada si la incidencia aún no tiene mantenimientos.
class MantenimientosDeIncidencia extends StatelessWidget {
  final String incidenciaId;
  const MantenimientosDeIncidencia({super.key, required this.incidenciaId});

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        // Un solo filtro y orden en el cliente: no necesita índice.
        stream: FirebaseFirestore.instance
            .collection('mantenimientos')
            .where('incidenciaId', isEqualTo: incidenciaId)
            .snapshots(),
        builder: (context, snap) {
          final docs = (snap.data?.docs ?? []).map((d) => d.data()).toList()
            ..sort((a, b) => _fecha(b['horaInicio'])
                .compareTo(_fecha(a['horaInicio'])));
          if (docs.isEmpty) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8, top: 4),
                child: Row(children: [
                  const Icon(Icons.build_circle_outlined,
                      color: AppColors.primary, size: 20),
                  const SizedBox(width: 6),
                  Text(
                      docs.length == 1
                          ? 'Mantenimiento realizado'
                          : 'Mantenimientos realizados (${docs.length})',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppColors.textPrimary)),
                ]),
              ),
              for (var i = 0; i < docs.length; i++)
                // El más reciente abierto: es lo que viene a leer quien toca
                // el aviso de "Mantenimiento registrado".
                MantenimientoCard(data: docs[i], expandido: i == 0),
            ],
          );
        },
      );

  static DateTime _fecha(Object? v) =>
      v is Timestamp ? v.toDate() : DateTime(2000);
}

/// Tarjeta con todo lo que registró el biomédico en un mantenimiento.
class MantenimientoCard extends StatefulWidget {
  final Map<String, dynamic> data;
  final bool expandido;
  const MantenimientoCard({super.key, required this.data, this.expandido = false});

  @override
  State<MantenimientoCard> createState() => _MantenimientoCardState();
}

class _MantenimientoCardState extends State<MantenimientoCard> {
  late bool _expandido = widget.expandido;
  static final _nombres = <String, Future<String>>{}; // biomedicoId → nombre

  Future<String> _tecnico(String uid) => _nombres.putIfAbsent(uid, () async {
        try {
          final d = await FirebaseFirestore.instance
              .collection('usuarios')
              .doc(uid)
              .get();
          return (d.data()?['nombre'] ?? '—').toString();
        } catch (_) {
          return '—';
        }
      });

  static String _hora(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  static String _dia(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String _duracion(DateTime ini, DateTime fin) {
    final m = fin.difference(ini).inMinutes;
    if (m <= 0) return '';
    return m >= 60 ? ' (${m ~/ 60} h ${m % 60} min)' : ' ($m min)';
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final tipo = (d['tipo'] ?? 'Correctivo').toString();
    final colorTipo = tipo == 'Preventivo' ? AppColors.accent : AppColors.pending;
    final estadoFin = (d['estadoFinal'] ?? '—').toString();
    final colorEstado =
        estadoFin == 'Operativo' ? AppColors.resolved : AppColors.error;
    final ini = (d['horaInicio'] as Timestamp?)?.toDate();
    final fin = (d['horaFin'] as Timestamp?)?.toDate();
    final cuando = ini == null
        ? '—'
        : '${_dia(ini)}  ${_hora(ini)}${fin == null ? '' : ' – ${_hora(fin)}${_duracion(ini, fin)}'}';
    final tecnicoId = (d['biomedicoId'] ?? '').toString();
    String txt(String k) => (d[k] ?? '').toString().trim();
    final repuestos = (d['repuestosUsados'] as List<dynamic>? ?? []).whereType<Map>();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expandido = !_expandido),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  _Etiqueta(tipo, colorTipo),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(cuando,
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary)),
                        if (tecnicoId.isNotEmpty)
                          FutureBuilder<String>(
                            future: _tecnico(tecnicoId),
                            builder: (_, s) => Text('Técnico: ${s.data ?? '…'}',
                                style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary)),
                          ),
                      ],
                    ),
                  ),
                  _Etiqueta(estadoFin, colorEstado),
                  Icon(_expandido ? Icons.expand_less : Icons.expand_more,
                      color: AppColors.textSecondary),
                ],
              ),
            ),
          ),
          if (_expandido) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Bloque('Diagnóstico técnico', txt('diagnostico')),
                  _Bloque('Acciones realizadas', txt('accionesRealizadas')),
                  _Bloque('Observaciones', txt('observaciones')),
                  if (repuestos.isNotEmpty) ...[
                    const _Sub('Repuestos utilizados'),
                    for (final r in repuestos)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(children: [
                          const Icon(Icons.circle, size: 6, color: AppColors.textSecondary),
                          const SizedBox(width: 6),
                          Expanded(
                              child: Text((r['nombre'] ?? '').toString(),
                                  style: const TextStyle(fontSize: 13))),
                          Text('x${r['cantidad'] ?? 1}',
                              style: const TextStyle(
                                  fontSize: 12, color: AppColors.textSecondary)),
                        ]),
                      ),
                    const SizedBox(height: 12),
                  ],
                  _Fotos('Antes', d['fotosAntes']),
                  _Fotos('Durante', d['fotosDurante']),
                  _Fotos('Después', d['fotosDespues']),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  final String texto;
  final Color color;
  const _Etiqueta(this.texto, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(texto,
            style: TextStyle(
                color: color, fontSize: 11.5, fontWeight: FontWeight.bold)),
      );
}

class _Sub extends StatelessWidget {
  final String texto;
  const _Sub(this.texto);

  @override
  Widget build(BuildContext context) => Text(texto,
      style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 13,
          color: AppColors.textSecondary));
}

class _Bloque extends StatelessWidget {
  final String titulo, texto;
  const _Bloque(this.titulo, this.texto);

  @override
  Widget build(BuildContext context) {
    if (texto.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Sub(titulo),
          const SizedBox(height: 4),
          Text(texto,
              style: const TextStyle(
                  fontSize: 13.5, height: 1.4, color: AppColors.textPrimary)),
        ],
      ),
    );
  }
}

class _Fotos extends StatelessWidget {
  final String titulo;
  final Object? urls;
  const _Fotos(this.titulo, this.urls);

  @override
  Widget build(BuildContext context) {
    final lista = (urls as List<dynamic>? ?? []).map((u) => u.toString()).toList();
    if (lista.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Sub('Fotos — $titulo'),
          const SizedBox(height: 8),
          SizedBox(
            height: 84,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: lista.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (_) => Dialog(
                    insetPadding: const EdgeInsets.all(12),
                    child: InteractiveViewer(
                        child: FotoRemota(lista[i], fit: BoxFit.contain)),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: FotoRemota(lista[i], width: 84, height: 84),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
