import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../config/app_colors.dart';

// ═══════════════════════════════════════════════════════════════════════
//  MIS REPORTES — resumen de las solicitudes de la enfermera
// ═══════════════════════════════════════════════════════════════════════
class ReportesEnfermeraScreen extends StatelessWidget {
  const ReportesEnfermeraScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Mis Reportes',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('incidencias')
            .where('enfermeraId', isEqualTo: uid)
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return const _Mensaje(Icons.cloud_off_rounded,
                'No se pudieron cargar los reportes.');
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs.map((d) => d.data()).toList();
          if (docs.isEmpty) {
            return const _Mensaje(Icons.bar_chart_rounded,
                'Aún no registraste solicitudes.\nTus reportes aparecerán aquí.');
          }
          return _Contenido(_Resumen.de(docs));
        },
      ),
    );
  }
}

// ── Cálculo de indicadores ────────────────────────────────────────────
class _Resumen {
  int total = 0, pendientes = 0, enProceso = 0, resueltas = 0, ultimos30 = 0;
  Duration? promedioAtencion;
  final porTipo   = <String, int>{};
  final porEquipo = <String, int>{};

  static _Resumen de(List<Map<String, dynamic>> docs) {
    final r = _Resumen()..total = docs.length;
    final hace30 = DateTime.now().subtract(const Duration(days: 30));
    var suma = Duration.zero;
    var conTiempo = 0;

    for (final d in docs) {
      final estado = (d['estado'] ?? 'Pendiente').toString();
      final creada = (d['fechaCreacion'] as Timestamp?)?.toDate();
      final actual = (d['fechaActualizacion'] as Timestamp?)?.toDate();

      switch (estado) {
        case 'Pendiente':
          r.pendientes++;
        case 'Resuelta' || 'Cerrada' || 'Rechazada':
          r.resueltas++;
          // Tiempo desde que se registró hasta su último cambio (cierre).
          if (creada != null && actual != null && actual.isAfter(creada)) {
            suma += actual.difference(creada);
            conTiempo++;
          }
        default:
          r.enProceso++;
      }
      if (creada != null && creada.isAfter(hace30)) r.ultimos30++;

      final tipo   = (d['tipo'] ?? d['tipoIncidencia'] ?? 'Sin tipo').toString();
      final equipo = (d['equipoNombre'] ?? 'Equipo').toString();
      r.porTipo[tipo]     = (r.porTipo[tipo] ?? 0) + 1;
      r.porEquipo[equipo] = (r.porEquipo[equipo] ?? 0) + 1;
    }
    if (conTiempo > 0) {
      r.promedioAtencion =
          Duration(minutes: suma.inMinutes ~/ conTiempo);
    }
    return r;
  }
}

class _Contenido extends StatelessWidget {
  final _Resumen r;
  const _Contenido(this.r);

  String _formato(Duration d) {
    if (d.inDays >= 1) return '${d.inDays} d ${d.inHours % 24} h';
    if (d.inHours >= 1) return '${d.inHours} h ${d.inMinutes % 60} min';
    return '${d.inMinutes} min';
  }

  @override
  Widget build(BuildContext context) {
    final tasa = r.total == 0 ? 0 : (r.resueltas * 100 / r.total).round();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _Titulo('Resumen'),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.9,
          children: [
            _Kpi('Total registradas', '${r.total}', Icons.assignment_outlined,
                AppColors.primary),
            _Kpi('Pendientes', '${r.pendientes}', Icons.hourglass_empty,
                AppColors.pending),
            _Kpi('En proceso', '${r.enProceso}', Icons.autorenew_rounded,
                AppColors.inProcess),
            _Kpi('Resueltas', '${r.resueltas}', Icons.check_circle_outline,
                AppColors.resolved),
          ],
        ),
        const SizedBox(height: 16),
        _Tarjeta(
          child: Column(
            children: [
              _Fila('Tasa de resolución', '$tasa %'),
              _Fila(
                  'Tiempo promedio de atención',
                  r.promedioAtencion == null
                      ? 'Sin datos aún'
                      : _formato(r.promedioAtencion!)),
              _Fila('Registradas en los últimos 30 días', '${r.ultimos30}',
                  ultima: true),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _Titulo('Por tipo de falla'),
        _Barras(r.porTipo, AppColors.inProcess),
        const SizedBox(height: 20),
        const _Titulo('Equipos con más solicitudes'),
        _Barras(r.porEquipo, AppColors.assigned),
      ],
    );
  }
}

// ── Widgets ───────────────────────────────────────────────────────────
class _Titulo extends StatelessWidget {
  final String texto;
  const _Titulo(this.texto);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(texto,
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary)),
      );
}

class _Tarjeta extends StatelessWidget {
  final Widget child;
  const _Tarjeta({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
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
        child: child,
      );
}

class _Kpi extends StatelessWidget {
  final String label, valor;
  final IconData icon;
  final Color color;
  const _Kpi(this.label, this.valor, this.icon, this.color);

  @override
  Widget build(BuildContext context) => _Tarjeta(
        child: Row(
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(valor,
                      style: TextStyle(
                          color: color,
                          fontSize: 22,
                          fontWeight: FontWeight.bold)),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _Fila extends StatelessWidget {
  final String label, valor;
  final bool ultima;
  const _Fila(this.label, this.valor, {this.ultima = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: ultima
              ? null
              : const Border(bottom: BorderSide(color: AppColors.divider)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 13)),
            ),
            Text(valor,
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary)),
          ],
        ),
      );
}

/// Barras horizontales con los 5 valores más altos.
class _Barras extends StatelessWidget {
  final Map<String, int> datos;
  final Color color;
  const _Barras(this.datos, this.color);

  @override
  Widget build(BuildContext context) {
    final top = datos.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final max = top.isEmpty ? 1 : top.first.value;
    return _Tarjeta(
      child: Column(
        children: [
          for (final e in top.take(5))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 120,
                    child: Text(e.key,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12)),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: e.value / max,
                        minHeight: 12,
                        color: color,
                        backgroundColor: color.withValues(alpha: 0.12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${e.value}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Mensaje extends StatelessWidget {
  final IconData icon;
  final String texto;
  const _Mensaje(this.icon, this.texto);

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 72, color: Colors.grey.shade300),
              const SizedBox(height: 16),
              Text(texto,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 15)),
            ],
          ),
        ),
      );
}
