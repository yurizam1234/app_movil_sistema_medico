import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../config/app_colors.dart';
import '../../models/incidencia.dart';
import '../../widgets/status_chip.dart';
import 'detalle_incidencia_gerente_screen.dart';

// ═══════════════════════════════════════════════════════════════════════
//  INCIDENCIAS — vista de gerencia (solo lectura, todas las áreas)
// ═══════════════════════════════════════════════════════════════════════
class IncidenciasGerenteScreen extends StatefulWidget {
  /// Filtro con el que abre (p. ej. 'Abiertas' desde el resumen).
  final String filtroInicial;
  const IncidenciasGerenteScreen({super.key, this.filtroInicial = 'Todas'});

  @override
  State<IncidenciasGerenteScreen> createState() =>
      _IncidenciasGerenteScreenState();
}

class _IncidenciasGerenteScreenState extends State<IncidenciasGerenteScreen> {
  static const _estados = [
    'Todas', 'Abiertas', 'Pendiente', 'Asignada', 'En Proceso', 'Resueltas',
  ];
  static const _cerradas = ['Resuelta', 'Cerrada', 'Rechazada'];

  // 'Abiertas' = todo lo no cerrado; 'Resueltas' = Resuelta o Cerrada.
  static bool _pasa(String filtro, String estado) => switch (filtro) {
        'Todas'     => true,
        'Abiertas'  => !_cerradas.contains(estado),
        'Resueltas' => estado == 'Resuelta' || estado == 'Cerrada',
        'Pendientes' => estado == 'Pendiente' || estado == 'Asignada',
        _           => estado == filtro,
      };

  late String _filtro = widget.filtroInicial;
  // Si se abre con un filtro que no está en la lista (p. ej. 'Pendientes'
  // desde el panel del administrador), se agrega como opción más.
  late final List<String> _chips = _estados.contains(widget.filtroInicial)
      ? _estados
      : [..._estados.take(2), widget.filtroInicial, ..._estados.skip(2)];
  String _query  = '';

  // Se ordena en el cliente para no depender de un índice.
  final Stream<List<Incidencia>> _stream = FirebaseFirestore.instance
      .collection('incidencias')
      .snapshots()
      .map((s) => s.docs.map(Incidencia.fromFirestore).toList()
        ..sort((a, b) => b.fechaCreacion.compareTo(a.fechaCreacion)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Incidencias'),
      ),
      body: StreamBuilder<List<Incidencia>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(
                child: Text('No se pudieron cargar las incidencias',
                    style: TextStyle(color: AppColors.textSecondary)));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final todas = snap.data!;
          final q = _query.toLowerCase();
          final lista = todas.where((i) {
            final okEstado = _pasa(_filtro, i.estado);
            final okQuery = q.isEmpty ||
                i.equipoNombre.toLowerCase().contains(q) ||
                i.area.toLowerCase().contains(q) ||
                i.tipoIncidencia.toLowerCase().contains(q);
            return okEstado && okQuery;
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Buscar por equipo, área o tipo...',
                    prefixIcon: const Icon(Icons.search,
                        color: AppColors.textSecondary),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              SizedBox(
                height: 52,
                child: ListView.separated(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  scrollDirection: Axis.horizontal,
                  itemCount: _chips.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final e = _chips[i];
                    final n = todas.where((x) => _pasa(e, x.estado)).length;
                    return ChoiceChip(
                      label: Text('$e ($n)'),
                      selected: _filtro == e,
                      selectedColor: AppColors.primary,
                      labelStyle: TextStyle(
                          color: _filtro == e
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontSize: 12),
                      onSelected: (_) => setState(() => _filtro = e),
                    );
                  },
                ),
              ),
              Expanded(
                child: lista.isEmpty
                    ? const Center(
                        child: Text('No hay incidencias con este filtro',
                            style: TextStyle(color: AppColors.textSecondary)))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: lista.length,
                        itemBuilder: (_, i) => _Tarjeta(inc: lista[i]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  final Incidencia inc;
  const _Tarjeta({required this.inc});

  String _fecha(DateTime f) =>
      '${f.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}/${f.year}';

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: ListTile(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) =>
                    DetalleIncidenciaGerenteScreen(incidenciaId: inc.id)),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          title: Text(inc.equipoNombre.isEmpty ? 'Equipo' : inc.equipoNombre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          subtitle: Text(
              '${inc.tipoIncidencia.isEmpty ? 'Incidencia' : inc.tipoIncidencia}'
              ' · ${inc.area.isEmpty ? '—' : inc.area} · ${_fecha(inc.fechaCreacion)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12)),
          trailing: StatusChip(estado: inc.estado, small: true),
        ),
      );
}
