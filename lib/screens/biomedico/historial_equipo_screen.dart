import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../config/app_colors.dart';
import '../../widgets/mantenimiento_card.dart';

// ═══════════════════════════════════════════════════════════════════════
//  HISTORIAL DEL EQUIPO
// ═══════════════════════════════════════════════════════════════════════
class HistorialEquipoScreen extends StatelessWidget {
  final String equipoId;
  final String equipoNombre;
  final Map<String, dynamic>? equipoData;

  const HistorialEquipoScreen({
    super.key,
    required this.equipoId,
    this.equipoNombre = 'Equipo',
    this.equipoData,
  });

  /// Muestra la lista de equipos registrados y abre el historial del
  /// equipo elegido. Es el acceso desde el dashboard, que no tiene un
  /// equipo en contexto.
  static Future<void> seleccionarYAbrir(BuildContext context) async {
    final elegido = await showModalBottomSheet<
        QueryDocumentSnapshot<Map<String, dynamic>>>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const _SelectorEquipo(),
    );
    if (elegido == null || !context.mounted) return;
    final data = elegido.data();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HistorialEquipoScreen(
          equipoId: elegido.id,
          equipoNombre: (data['nombre'] ?? 'Equipo').toString(),
          equipoData: data,
        ),
      ),
    );
  }

  /// Equipos "Otro" (no registrados en inventario) no tienen historial.
  bool get _sinEquipoRegistrado => equipoId.isEmpty || equipoId == 'OTRO';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Historial del Equipo',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            Text(equipoNombre,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
                overflow: TextOverflow.ellipsis),
          ],
        ),
        elevation: 0,
      ),
      body: Column(
        children: [
          if (equipoData != null) _EquipoInfoCard(data: equipoData!),
          Expanded(
            child: _sinEquipoRegistrado
                ? _buildVacio(
                    Icons.link_off_outlined,
                    'Este equipo no está registrado en el inventario,\n'
                    'por lo que no tiene historial de mantenimientos.')
                : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    // Filtro + orden exigiría un índice compuesto: se
                    // ordena en el cliente.
                    stream: FirebaseFirestore.instance
                        .collection('mantenimientos')
                        .where('equipoId', isEqualTo: equipoId)
                        .snapshots(),
                    builder: (ctx, snap) {
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final docs = (snap.data?.docs ?? []).toList()
                        ..sort((a, b) {
                          final fa = a.data()['horaInicio'], fb = b.data()['horaInicio'];
                          if (fa is! Timestamp || fb is! Timestamp) return 0;
                          return fb.compareTo(fa);
                        });
                      if (snap.hasError) {
                        return _buildVacio(Icons.cloud_off_outlined,
                            'No se pudo cargar el historial.');
                      }
                      if (docs.isEmpty) {
                        return _buildVacio(Icons.history_toggle_off,
                            'Este equipo aún no tiene\nmantenimientos registrados.');
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        itemCount: docs.length,
                        itemBuilder: (_, i) =>
                            MantenimientoCard(data: docs[i].data()),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildVacio(IconData icon, String texto) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 64, color: Colors.grey.shade300),
              const SizedBox(height: 16),
              Text(texto,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 15, height: 1.5)),
            ],
          ),
        ),
      );
}

// ── Selector de equipo ────────────────────────────────────────────────
class _SelectorEquipo extends StatefulWidget {
  const _SelectorEquipo();

  @override
  State<_SelectorEquipo> createState() => _SelectorEquipoState();
}

class _SelectorEquipoState extends State<_SelectorEquipo> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.75,
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40, height: 4,
            decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2)),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Selecciona un equipo',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: AppColors.textPrimary)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              onChanged: (v) => setState(() => _query = v.toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Buscar por nombre, serie o área...',
                prefixIcon: const Icon(Icons.search,
                    color: AppColors.textSecondary),
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
              future: FirebaseFirestore.instance.collection('equipos').get(),
              builder: (ctx, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return const Center(
                      child: Text('No se pudieron cargar los equipos',
                          style: TextStyle(color: AppColors.textSecondary)));
                }
                final docs = (snap.data?.docs ?? []).where((d) {
                  if (_query.isEmpty) return true;
                  final e = d.data();
                  return [e['nombre'], e['serie'], e['area']]
                      .any((v) => (v ?? '').toString().toLowerCase().contains(_query));
                }).toList()
                  ..sort((a, b) => (a.data()['nombre'] ?? '')
                      .toString()
                      .compareTo((b.data()['nombre'] ?? '').toString()));

                if (docs.isEmpty) {
                  return const Center(
                      child: Text('No hay equipos que coincidan',
                          style: TextStyle(color: AppColors.textSecondary)));
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                  itemCount: docs.length,
                  itemBuilder: (_, i) {
                    final e = docs[i].data();
                    return ListTile(
                      leading: const Icon(Icons.medical_services_outlined,
                          color: AppColors.primary),
                      title: Text((e['nombre'] ?? 'Equipo').toString()),
                      subtitle: Text(
                          '${e['area'] ?? '—'} · Serie ${e['serie'] ?? '—'}',
                          style: const TextStyle(fontSize: 12)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pop(context, docs[i]),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Info del equipo ───────────────────────────────────────────────────
class _EquipoInfoCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _EquipoInfoCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final area   = data['area']   ?? data['equipoArea'] ?? '—';
    final serie  = data['serie']  ?? '—';
    final marca  = data['marca']  ?? '—';
    final estado = data['estado'] ?? '—';

    Color estadoColor = AppColors.resolved;
    if (estado == 'En mantenimiento')   estadoColor = AppColors.pending;
    if (estado == 'Fuera de servicio')  estadoColor = AppColors.error;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 6,
              offset: const Offset(0, 2))
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.medical_services_outlined,
                color: AppColors.primary, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$marca · S/N: $serie',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 3),
                Row(children: [
                  const Icon(Icons.location_on_outlined,
                      size: 12, color: AppColors.textSecondary),
                  const SizedBox(width: 3),
                  Text(area,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                ]),
              ],
            ),
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: estadoColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(estado,
                style: TextStyle(
                    color: estadoColor,
                    fontSize: 11,
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
