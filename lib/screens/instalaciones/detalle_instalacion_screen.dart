import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../config/app_colors.dart';
import '../../config/firebase_errors.dart';
import '../../models/instalacion.dart';
import '../../services/notificacion_service.dart';
import '../../widgets/foto_remota.dart';
import '../../widgets/status_chip.dart';
import 'instalaciones_screen.dart';
import 'registrar_instalacion_screen.dart';

// ═══════════════════════════════════════════════════════════════════════
//  DETALLE DE INSTALACIÓN — el administrador aprueba o rechaza; el
//  biomédico corrige las suyas rechazadas; la enfermera solo consulta.
// ═══════════════════════════════════════════════════════════════════════
class DetalleInstalacionScreen extends StatefulWidget {
  final String instalacionId;
  final ModoInstalaciones modo;
  const DetalleInstalacionScreen(
      {super.key, required this.instalacionId, required this.modo});

  @override
  State<DetalleInstalacionScreen> createState() =>
      _DetalleInstalacionScreenState();
}

class _DetalleInstalacionScreenState extends State<DetalleInstalacionScreen> {
  bool _procesando = false;

  DocumentReference<Map<String, dynamic>> get _ref => FirebaseFirestore
      .instance
      .collection('instalaciones')
      .doc(widget.instalacionId);

  Future<void> _revisar(Instalacion inst, bool aprobar) async {
    String? motivo;
    if (!aprobar) {
      motivo = await _pedirMotivo();
      if (motivo == null) return;
    }
    setState(() => _procesando = true);
    try {
      final nombre = await NotificacionService.miNombre();
      await _ref.update({
        'estado': aprobar ? Instalacion.aprobada : Instalacion.rechazada,
        'revisadoPor': FirebaseAuth.instance.currentUser!.uid,
        'revisadoNombre': nombre,
        'fechaRevision': FieldValue.serverTimestamp(),
        'motivoRechazo': motivo,
      });
      await NotificacionService.enviar(
        uid: inst.registradoPor,
        titulo: aprobar
            ? 'Instalación aprobada: ${inst.equipo}'
            : 'Instalación rechazada: ${inst.equipo}',
        cuerpo: aprobar
            ? '${inst.hospital} — ${inst.servicio}'
            : 'Motivo: $motivo. Corrígela y vuelve a enviarla.',
        tipo: 'instalacion',
        instalacionId: inst.id,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(aprobar ? 'Instalación aprobada' : 'Instalación rechazada'),
        backgroundColor: aprobar ? AppColors.resolved : AppColors.error,
        behavior: SnackBarBehavior.floating,
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(mensajeErrorFirebase(e)),
            behavior: SnackBarBehavior.floating));
      }
    }
    if (mounted) setState(() => _procesando = false);
  }

  Future<String?> _pedirMotivo() {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rechazar instalación'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
              hintText: 'Motivo (se le enviará al biomédico)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                Navigator.pop(ctx, ctrl.text.trim());
              }
            },
            child: const Text('Rechazar'),
          ),
        ],
      ),
    );
  }

  void _verFoto(String url) => showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          insetPadding: const EdgeInsets.all(12),
          child: InteractiveViewer(child: FotoRemota(url, fit: BoxFit.contain)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _ref.snapshots(),
      builder: (context, snap) {
        final doc = snap.data;
        final inst = (doc != null && doc.exists) ? Instalacion.fromFirestore(doc) : null;
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            title: Text(inst?.equipo ?? 'Instalación',
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          body: snap.hasError
              ? const Center(child: Text('No se pudo cargar la instalación'))
              : inst == null
                  ? const Center(child: CircularProgressIndicator())
                  : _contenido(inst),
          bottomNavigationBar: inst == null ? null : _acciones(inst),
        );
      },
    );
  }

  Widget _contenido(Instalacion i) {
    String f(DateTime? d) => d == null
        ? '—'
        : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.modo != ModoInstalaciones.enfermera)
          Row(children: [
            const Text('Estado:',
                style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(width: 8),
            StatusChip(estado: i.estado),
          ]),
        if (i.estado == Instalacion.rechazada &&
            (i.motivoRechazo ?? '').isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text('Motivo del rechazo: ${i.motivoRechazo}'),
          ),
        ],
        const SizedBox(height: 12),
        _Seccion('Equipo', [
          _Dato('Equipo', i.equipo),
          _Dato('Marca', i.marca),
          _Dato('Modelo', i.modelo),
          _Dato('Número de serie', i.serie),
        ]),
        _Seccion('Instalación', [
          _Dato('Hospital', i.hospital),
          _Dato('Servicio / área', i.servicio),
          _Dato('Fecha de instalación', f(i.fechaInstalacion)),
          if (i.observaciones.isNotEmpty) _Dato('Observaciones', i.observaciones),
        ]),
        _Seccion('Fotos (${i.fotos.length})', [
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              for (final url in i.fotos)
                GestureDetector(
                  onTap: () => _verFoto(url),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: FotoRemota(url),
                  ),
                ),
            ],
          ),
        ]),
        _Seccion('Registro', [
          _Dato('Registrada por', i.registradoNombre),
          _Dato('Fecha de registro', f(i.fechaRegistro)),
          if (i.revisadoNombre != null) ...[
            _Dato(i.estado == Instalacion.aprobada ? 'Aprobada por' : 'Revisada por',
                i.revisadoNombre!),
            _Dato('Fecha de revisión', f(i.fechaRevision)),
          ],
        ]),
      ],
    );
  }

  Widget? _acciones(Instalacion i) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    Widget barra(List<Widget> botones) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(children: botones),
          ),
        );

    if (widget.modo == ModoInstalaciones.admin &&
        i.estado == Instalacion.pendiente) {
      return barra([
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _procesando ? null : () => _revisar(i, false),
            style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
                padding: const EdgeInsets.symmetric(vertical: 14)),
            icon: const Icon(Icons.close),
            label: const Text('Rechazar'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            onPressed: _procesando ? null : () => _revisar(i, true),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.resolved,
                padding: const EdgeInsets.symmetric(vertical: 14)),
            icon: const Icon(Icons.check),
            label: const Text('Aprobar'),
          ),
        ),
      ]);
    }

    if (widget.modo == ModoInstalaciones.biomedico &&
        i.estado == Instalacion.rechazada &&
        i.registradoPor == uid) {
      return barra([
        Expanded(
          child: FilledButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => RegistrarInstalacionScreen(existente: i)),
            ),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14)),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Corregir y reenviar'),
          ),
        ),
      ]);
    }
    return null;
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
              width: 130,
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
