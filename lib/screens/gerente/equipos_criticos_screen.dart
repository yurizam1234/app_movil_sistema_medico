import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../config/app_colors.dart';
import '../biomedico/historial_equipo_screen.dart';

// ═══════════════════════════════════════════════════════════════════════
//  EQUIPOS — por defecto solo los que no están operativos (críticos);
//  con soloCriticos: false muestra el inventario completo.
// ═══════════════════════════════════════════════════════════════════════
class EquiposCriticosScreen extends StatelessWidget {
  final bool soloCriticos;
  const EquiposCriticosScreen({super.key, this.soloCriticos = true});

  static const estadosCriticos = [
    'Fuera de servicio', 'En reparación', 'En mantenimiento',
  ];

  Color _color(String estado) {
    if (estado == 'Fuera de servicio') return AppColors.error;
    if (estadosCriticos.contains(estado)) return AppColors.pending;
    return AppColors.resolved;
  }

  // Críticos primero (en el orden de estadosCriticos), luego por nombre.
  int _prioridad(Map<String, dynamic> e) {
    final i = estadosCriticos.indexOf((e['estado'] ?? '').toString());
    return i < 0 ? estadosCriticos.length : i;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: Text(soloCriticos ? 'Equipos críticos' : 'Inventario de equipos'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: soloCriticos
            ? FirebaseFirestore.instance
                .collection('equipos')
                .where('estado', whereIn: estadosCriticos)
                .snapshots()
            : FirebaseFirestore.instance.collection('equipos').snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(
                child: Text('No se pudieron cargar los equipos',
                    style: TextStyle(color: AppColors.textSecondary)));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs.toList()
            ..sort((a, b) {
              final p = _prioridad(a.data()).compareTo(_prioridad(b.data()));
              if (p != 0) return p;
              return (a.data()['nombre'] ?? '')
                  .toString()
                  .compareTo((b.data()['nombre'] ?? '').toString());
            });

          if (docs.isEmpty && !soloCriticos) {
            return const Center(
                child: Text('No hay equipos registrados',
                    style: TextStyle(color: AppColors.textSecondary)));
          }
          if (docs.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified_outlined, size: 64, color: AppColors.resolved),
                  SizedBox(height: 12),
                  Text('Todos los equipos están operativos',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 15)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (_, i) {
              final e      = docs[i].data();
              final estado = (e['estado'] ?? '').toString();
              final color  = _color(estado);
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  leading: Icon(Icons.medical_services_outlined, color: color),
                  title: Text((e['nombre'] ?? 'Equipo').toString(),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                      '${e['area'] ?? '—'} · Serie ${e['serie'] ?? '—'}',
                      style: const TextStyle(fontSize: 12)),
                  trailing: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(estado,
                        style: TextStyle(
                            color: color,
                            fontSize: 11,
                            fontWeight: FontWeight.bold)),
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => HistorialEquipoScreen(
                        equipoId: docs[i].id,
                        equipoNombre: (e['nombre'] ?? 'Equipo').toString(),
                        equipoData: e,
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
