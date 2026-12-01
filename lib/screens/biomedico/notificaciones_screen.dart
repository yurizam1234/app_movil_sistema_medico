import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../config/app_colors.dart';
import '../../services/abrir_aviso.dart';

// ═══════════════════════════════════════════════════════════════════════
//  NOTIFICACIONES
// ═══════════════════════════════════════════════════════════════════════
class NotificacionesScreen extends StatefulWidget {
  const NotificacionesScreen({super.key});

  @override
  State<NotificacionesScreen> createState() => _NotificacionesScreenState();
}

class _NotificacionesScreenState extends State<NotificacionesScreen> {
  final _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  Future<void> _marcarTodosLeidos() async {
    if (_uid.isEmpty) return;
    final snap = await FirebaseFirestore.instance
        .collection('notificaciones')
        .doc(_uid)
        .collection('items')
        .where('leido', isEqualTo: false)
        .get();
    for (final doc in snap.docs) {
      await doc.reference.update({'leido': true});
    }
  }

  /// Mensajes → abre el chat; demás avisos → abre la solicitud.
  Future<void> _abrir(String docId, Map<String, dynamic> aviso) async {
    try {
      await AbrirAviso.abrir(
        Navigator.of(context),
        incidenciaId: aviso['incidenciaId'] as String?,
        tipo: aviso['tipo'] as String?,
        avisoId: aviso['leido'] == true ? null : docId,
        instalacionId: aviso['instalacionId'] as String?,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('No se pudo abrir el aviso'),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Notificaciones',
            style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        actions: [
          TextButton.icon(
            onPressed: _marcarTodosLeidos,
            icon: const Icon(Icons.done_all, color: Colors.white, size: 18),
            label: const Text('Todas leídas',
                style: TextStyle(color: Colors.white, fontSize: 12)),
          ),
        ],
      ),
      body: _uid.isEmpty
          ? _buildMensaje(Icons.lock_outline, 'Inicia sesión para ver tus notificaciones')
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('notificaciones')
                  .doc(_uid)
                  .collection('items')
                  .orderBy('timestamp', descending: true)
                  .limit(50)
                  .snapshots(),
              builder: (ctx, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return _buildMensaje(Icons.cloud_off_rounded,
                      'No se pudieron cargar las notificaciones');
                }
                final docs = snap.data?.docs ?? [];
                if (docs.isEmpty) {
                  return _buildMensaje(Icons.notifications_none_rounded,
                      'No tienes notificaciones');
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: docs.length,
                  itemBuilder: (_, i) {
                    final data  = docs[i].data();
                    final leido = data['leido'] as bool? ?? false;
                    final ts    = data['timestamp'] as Timestamp?;
                    final hora  = ts != null ? _formatFecha(ts.toDate()) : '';
                    return _NotifTile(
                      titulo:    data['titulo']  ?? '',
                      cuerpo:    data['cuerpo']  ?? '',
                      tipo:      data['tipo']    ?? 'sistema',
                      leido:     leido,
                      horaTexto: hora,
                      onTap: () => _abrir(docs[i].id, data),
                    );
                  },
                );
              },
            ),
    );
  }

  Widget _buildMensaje(IconData icon, String texto) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 72, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(texto,
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 15)),
          ],
        ),
      );

  String _formatFecha(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 60) return 'Hace ${diff.inMinutes} min';
    if (diff.inHours < 24)   return 'Hace ${diff.inHours}h';
    if (diff.inDays == 1)    return 'Ayer ${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';
    return '${d.day.toString().padLeft(2,'0')}/${d.month.toString().padLeft(2,'0')}/${d.year}';
  }
}

// ── Tile de notificación ──────────────────────────────────────────────
class _NotifTile extends StatelessWidget {
  final String titulo, cuerpo, tipo, horaTexto;
  final bool leido;
  final VoidCallback? onTap;

  const _NotifTile({
    required this.titulo,
    required this.cuerpo,
    required this.tipo,
    required this.leido,
    required this.horaTexto,
    this.onTap,
  });

  IconData get _icon {
    switch (tipo) {
      case 'asignacion':    return Icons.assignment_turned_in_outlined;
      case 'mensaje':       return Icons.chat_bubble_outline;
      case 'observacion':   return Icons.comment_outlined;
      case 'instalacion':   return Icons.home_repair_service_outlined;
      case 'incidencia':    return Icons.report_outlined;
      case 'critico':       return Icons.warning_amber_rounded;
      case 'mantenimiento': return Icons.build_outlined;
      case 'estado':        return Icons.check_circle_outline;
      default:              return Icons.notifications_outlined;
    }
  }

  Color get _color {
    switch (tipo) {
      case 'asignacion':    return AppColors.primary;
      case 'mensaje':       return AppColors.accent;
      case 'observacion':   return AppColors.assigned;
      case 'instalacion':   return AppColors.inProcess;
      case 'incidencia':    return AppColors.pending;
      case 'critico':       return AppColors.error;
      case 'mantenimiento': return AppColors.pending;
      case 'estado':        return AppColors.resolved;
      default:              return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: leido
                ? Colors.transparent
                : AppColors.primary.withValues(alpha: 0.04),
            border: Border(
              bottom: BorderSide(color: AppColors.divider, width: 0.5),
              left: BorderSide(
                  color: leido ? Colors.transparent : _color,
                  width: 3),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(_icon, color: _color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(titulo,
                              style: TextStyle(
                                  fontWeight: leido
                                      ? FontWeight.normal
                                      : FontWeight.bold,
                                  fontSize: 14,
                                  color: AppColors.textPrimary)),
                        ),
                        if (!leido)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                                color: _color, shape: BoxShape.circle),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(cuerpo,
                        style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                            height: 1.4),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text(horaTexto,
                        style: const TextStyle(
                            color: AppColors.textLight, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
