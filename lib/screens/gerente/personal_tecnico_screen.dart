import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../config/app_colors.dart';
import '../../config/roles.dart';

// ═══════════════════════════════════════════════════════════════════════
//  PERSONAL TÉCNICO — biomédicos y su carga de trabajo
// ═══════════════════════════════════════════════════════════════════════
class PersonalTecnicoScreen extends StatelessWidget {
  const PersonalTecnicoScreen({super.key});

  static const _estadosActivos = [
    'Asignada', 'En Proceso', 'En diagnóstico', 'Esperando repuesto',
  ];

  Future<List<_Tecnico>> _cargar() async {
    final db  = FirebaseFirestore.instance;
    final res = await Future.wait([
      db.collection('usuarios').where('rol', isEqualTo: Roles.biomedico).get(),
      db.collection('incidencias').get(),
    ]);

    final activas = <String, int>{};
    final resueltas = <String, int>{};
    for (final d in res[1].docs) {
      final tec = d.data()['tecnicoId'] as String?;
      if (tec == null || tec.isEmpty) continue;
      final estado = d.data()['estado'];
      if (_estadosActivos.contains(estado)) {
        activas[tec] = (activas[tec] ?? 0) + 1;
      } else if (estado == 'Resuelta' || estado == 'Cerrada') {
        resueltas[tec] = (resueltas[tec] ?? 0) + 1;
      }
    }

    return res[0].docs.map((d) {
      final u = d.data();
      return _Tecnico(
        nombre:    (u['nombre'] ?? 'Sin nombre').toString(),
        email:     (u['email'] ?? u['correo'] ?? '—').toString(),
        activo:    Roles.perfilActivo(u),
        activas:   activas[d.id] ?? 0,
        resueltas: resueltas[d.id] ?? 0,
      );
    }).toList()
      ..sort((a, b) => b.activas.compareTo(a.activas));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Personal técnico'),
      ),
      body: FutureBuilder<List<_Tecnico>>(
        future: _cargar(),
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(
                child: Text('No se pudo cargar el personal',
                    style: TextStyle(color: AppColors.textSecondary)));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final tecnicos = snap.data!;
          if (tecnicos.isEmpty) {
            return const Center(
                child: Text('No hay biomédicos registrados',
                    style: TextStyle(color: AppColors.textSecondary)));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: tecnicos.length,
            itemBuilder: (_, i) {
              final t = tecnicos[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.primary.withOpacity(0.1),
                    child: Text(
                        t.nombre.isNotEmpty ? t.nombre[0].toUpperCase() : 'B',
                        style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold)),
                  ),
                  title: Text(t.nombre,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                      '${t.email}${t.activo ? '' : ' · Inactivo'}',
                      style: const TextStyle(fontSize: 12)),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('${t.activas} activas',
                          style: const TextStyle(
                              color: AppColors.pending,
                              fontWeight: FontWeight.bold,
                              fontSize: 12)),
                      Text('${t.resueltas} resueltas',
                          style: const TextStyle(
                              color: AppColors.resolved, fontSize: 12)),
                    ],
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

class _Tecnico {
  final String nombre, email;
  final bool activo;
  final int activas, resueltas;
  const _Tecnico({
    required this.nombre,
    required this.email,
    required this.activo,
    required this.activas,
    required this.resueltas,
  });
}
