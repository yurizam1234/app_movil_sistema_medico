import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import '../../config/app_colors.dart';
import '../../config/firebase_errors.dart';
import '../../config/roles.dart';
import '../../models/instalacion.dart';
import '../../services/foto_service.dart';
import '../../widgets/camara_screen.dart';
import '../../services/notificacion_service.dart';
import '../../widgets/foto_remota.dart';

// ═══════════════════════════════════════════════════════════════════════
//  REGISTRAR INSTALACIÓN — biomédico. Con [existente] corrige una
//  instalación rechazada y la reenvía a aprobación.
// ═══════════════════════════════════════════════════════════════════════
class RegistrarInstalacionScreen extends StatefulWidget {
  final Instalacion? existente;
  const RegistrarInstalacionScreen({super.key, this.existente});

  @override
  State<RegistrarInstalacionScreen> createState() =>
      _RegistrarInstalacionScreenState();
}

class _RegistrarInstalacionScreenState
    extends State<RegistrarInstalacionScreen> {
  final _formKey  = GlobalKey<FormState>();
  final _hospital = TextEditingController();
  final _servicio = TextEditingController();
  final _equipo   = TextEditingController();
  final _marca    = TextEditingController();
  final _modelo   = TextEditingController();
  final _serie    = TextEditingController();
  final _obs      = TextEditingController();

  DateTime? _fecha;
  final List<File> _fotosNuevas = [];
  final List<String> _fotosGuardadas = []; // al corregir una rechazada
  bool _guardando = false;

  // Sugerencias para hospital y servicio (catálogos del administrador).
  List<String> _hospitales = [];
  List<String> _servicios  = [];

  bool get _corrigiendo => widget.existente != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existente;
    if (e != null) {
      _hospital.text = e.hospital;
      _servicio.text = e.servicio;
      _equipo.text   = e.equipo;
      _marca.text    = e.marca;
      _modelo.text   = e.modelo;
      _serie.text    = e.serie;
      _obs.text      = e.observaciones;
      _fecha         = e.fechaInstalacion;
      _fotosGuardadas.addAll(e.fotos);
    }
    _cargarSugerencias();
  }

  @override
  void dispose() {
    for (final c in [_hospital, _servicio, _equipo, _marca, _modelo, _serie, _obs]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cargarSugerencias() async {
    final db = FirebaseFirestore.instance;
    Future<List<String>> nombres(String col) async {
      try {
        final s = await db.collection(col).get();
        return s.docs
            .map((d) => (d.data()['nombre'] ?? '').toString())
            .where((n) => n.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
      } catch (_) {
        return [];
      }
    }

    final r = await Future.wait([nombres('hospitales'), nombres('areas')]);
    if (mounted) setState(() { _hospitales = r[0]; _servicios = r[1]; });
  }

  // ── Fotos ───────────────────────────────────────────────────────────
  Future<void> _agregarFoto() async {
    final origen = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(children: [
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: const Text('Tomar foto'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Elegir de galería'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (origen == null) return;
    if (!mounted) return;
    final foto = await CamaraScreen.obtenerFoto(context, origen);
    if (foto != null && mounted) setState(() => _fotosNuevas.add(foto));
  }

  // ── Elegir equipo del inventario (rellena equipo, marca y modelo) ───
  Future<void> _elegirDelInventario() async {
    final elegido = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const _SelectorInventario(),
    );
    if (elegido == null) return;
    setState(() {
      _equipo.text = (elegido['nombre'] ?? '').toString();
      _marca.text  = (elegido['marca'] ?? '').toString();
      _modelo.text = (elegido['modelo'] ?? '').toString();
    });
  }

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final f = await showDatePicker(
      context: context,
      initialDate: _fecha ?? hoy,
      firstDate: DateTime(hoy.year - 10),
      lastDate: hoy, // una instalación no puede ser futura
      helpText: 'Fecha de instalación',
    );
    if (f != null) setState(() => _fecha = f);
  }

  // ── Guardar ─────────────────────────────────────────────────────────
  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    if (_fecha == null) {
      _snack('Selecciona la fecha de instalación');
      return;
    }
    if (_fotosNuevas.isEmpty && _fotosGuardadas.isEmpty) {
      _snack('Agrega al menos una foto de la instalación');
      return;
    }

    setState(() => _guardando = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final db  = FirebaseFirestore.instance;
      final ref = _corrigiendo
          ? db.collection('instalaciones').doc(widget.existente!.id)
          : db.collection('instalaciones').doc();

      final urls = [..._fotosGuardadas];
      for (final f in _fotosNuevas) {
        urls.add(await FotoService.subir(f,
            contexto: 'instalaciones', refId: ref.id));
      }

      final nombre = await NotificacionService.miNombre();
      final datos = Instalacion(
        id: ref.id,
        hospital: _hospital.text.trim(),
        servicio: _servicio.text.trim(),
        equipo: _equipo.text.trim(),
        marca: _marca.text.trim(),
        modelo: _modelo.text.trim(),
        serie: _serie.text.trim(),
        fechaInstalacion: _fecha!,
        fotos: urls,
        observaciones: _obs.text.trim(),
        estado: Instalacion.pendiente,
        registradoPor: uid,
        registradoNombre: nombre,
      ).toJson();

      if (_corrigiendo) {
        await ref.update({
          ...datos,
          'motivoRechazo': null,
          'fechaReenvio': FieldValue.serverTimestamp(),
        });
      } else {
        await ref.set({...datos, 'fechaRegistro': FieldValue.serverTimestamp()});
      }

      await _avisarAdministradores(ref.id, nombre);

      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_corrigiendo
            ? 'Instalación corregida y reenviada a aprobación'
            : 'Instalación registrada. Queda pendiente de aprobación.'),
        backgroundColor: AppColors.resolved,
        behavior: SnackBarBehavior.floating,
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      _snack(mensajeErrorFirebase(e));
    }
  }

  Future<void> _avisarAdministradores(String id, String nombre) async {
    try {
      final admins = await FirebaseFirestore.instance
          .collection('usuarios')
          .where('rol', isEqualTo: Roles.administrador)
          .get();
      for (final a in admins.docs) {
        await NotificacionService.enviar(
          uid: a.id,
          titulo: _corrigiendo
              ? 'Instalación corregida: ${_equipo.text.trim()}'
              : 'Instalación por aprobar: ${_equipo.text.trim()}',
          cuerpo: '$nombre · ${_hospital.text.trim()} — ${_servicio.text.trim()}',
          tipo: 'instalacion',
          instalacionId: id,
        );
      }
    } catch (_) {}
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

  // ── UI ──────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: Text(_corrigiendo ? 'Corregir instalación' : 'Nueva instalación',
            style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            if (_corrigiendo && (widget.existente!.motivoRechazo ?? '').isNotEmpty)
              _Aviso('Motivo del rechazo: ${widget.existente!.motivoRechazo}'),

            const _Titulo('Ubicación'),
            _Sugerido(_hospital, 'Hospital', Icons.local_hospital_outlined, _hospitales),
            _Sugerido(_servicio, 'Servicio / área', Icons.apartment_outlined, _servicios),

            const _Titulo('Equipo'),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _elegirDelInventario,
                icon: const Icon(Icons.inventory_2_outlined, size: 18),
                label: const Text('Elegir del inventario'),
              ),
            ),
            _Campo(_equipo, 'Equipo', Icons.medical_services_outlined),
            _Campo(_marca, 'Marca', Icons.business_outlined),
            _Campo(_modelo, 'Modelo', Icons.category_outlined),
            _Campo(_serie, 'Número de serie', Icons.qr_code_2_outlined),

            const _Titulo('Fecha de instalación'),
            InkWell(
              onTap: _elegirFecha,
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: _deco('Fecha', Icons.event_outlined),
                child: Text(
                  _fecha == null ? 'Seleccionar fecha' : _formato(_fecha!),
                  style: TextStyle(
                      color: _fecha == null
                          ? AppColors.textLight
                          : AppColors.textPrimary),
                ),
              ),
            ),

            const _Titulo('Fotos de la instalación'),
            SizedBox(
              height: 96,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (var i = 0; i < _fotosGuardadas.length; i++)
                    _Miniatura(
                      child: FotoRemota(_fotosGuardadas[i], width: 88, height: 88),
                      onQuitar: () => setState(() => _fotosGuardadas.removeAt(i)),
                    ),
                  for (var i = 0; i < _fotosNuevas.length; i++)
                    _Miniatura(
                      child: Image.file(_fotosNuevas[i],
                          width: 88, height: 88, fit: BoxFit.cover),
                      onQuitar: () => setState(() => _fotosNuevas.removeAt(i)),
                    ),
                  GestureDetector(
                    onTap: _agregarFoto,
                    child: Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: const Icon(Icons.add_a_photo_outlined,
                          color: AppColors.primary),
                    ),
                  ),
                ],
              ),
            ),

            const _Titulo('Observaciones (opcional)'),
            TextFormField(
              controller: _obs,
              maxLines: 3,
              decoration: _deco('Detalles de la instalación', Icons.notes_outlined),
            ),

            const SizedBox(height: 24),
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                onPressed: _guardando ? null : _guardar,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                icon: _guardando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_outlined),
                label: Text(_corrigiendo
                    ? 'Reenviar a aprobación'
                    : 'Registrar y enviar a aprobación'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formato(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

InputDecoration _deco(String label, IconData icon) => InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: AppColors.textSecondary),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.divider)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.divider)),
    );

String? _requerido(String? v) =>
    (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null;

class _Titulo extends StatelessWidget {
  final String texto;
  const _Titulo(this.texto);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
        child: Text(texto,
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: AppColors.textPrimary)),
      );
}

class _Campo extends StatelessWidget {
  final TextEditingController ctrl;
  final String label;
  final IconData icon;
  const _Campo(this.ctrl, this.label, this.icon);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextFormField(
          controller: ctrl,
          validator: _requerido,
          textCapitalization: TextCapitalization.sentences,
          decoration: _deco(label, icon),
        ),
      );
}

/// Campo de texto libre con sugerencias de los catálogos del administrador.
class _Sugerido extends StatefulWidget {
  final TextEditingController ctrl;
  final String label;
  final IconData icon;
  final List<String> opciones;
  const _Sugerido(this.ctrl, this.label, this.icon, this.opciones);

  @override
  State<_Sugerido> createState() => _SugeridoState();
}

class _SugeridoState extends State<_Sugerido> {
  final _foco = FocusNode();

  @override
  void dispose() {
    _foco.dispose();
    super.dispose();
  }

  String get label => widget.label;
  IconData get icon => widget.icon;
  List<String> get opciones => widget.opciones;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: RawAutocomplete<String>(
          textEditingController: widget.ctrl,
          focusNode: _foco,
          optionsBuilder: (v) => opciones.where((o) =>
              v.text.isNotEmpty &&
              o.toLowerCase().contains(v.text.toLowerCase())),
          fieldViewBuilder: (context, c, focus, _) => TextFormField(
            controller: c,
            focusNode: focus,
            validator: _requerido,
            textCapitalization: TextCapitalization.sentences,
            decoration: _deco(label, icon),
          ),
          optionsViewBuilder: (context, elegir, opciones) => Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200, maxWidth: 320),
                child: ListView(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  children: [
                    for (final o in opciones)
                      ListTile(dense: true, title: Text(o), onTap: () => elegir(o)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class _Miniatura extends StatelessWidget {
  final Widget child;
  final VoidCallback onQuitar;
  const _Miniatura({required this.child, required this.onQuitar});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Stack(
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(12), child: child),
            Positioned(
              top: 2,
              right: 2,
              child: GestureDetector(
                onTap: onQuitar,
                child: const CircleAvatar(
                  radius: 11,
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.close, size: 14, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      );
}

class _Aviso extends StatelessWidget {
  final String texto;
  const _Aviso(this.texto);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.info_outline, color: AppColors.error, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(texto, style: const TextStyle(fontSize: 13))),
          ],
        ),
      );
}

/// Lista de equipos del inventario para rellenar el formulario.
class _SelectorInventario extends StatefulWidget {
  const _SelectorInventario();

  @override
  State<_SelectorInventario> createState() => _SelectorInventarioState();
}

class _SelectorInventarioState extends State<_SelectorInventario> {
  String _q = '';

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.92,
        builder: (ctx, scroll) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                onChanged: (v) => setState(() => _q = v.toLowerCase()),
                decoration: _deco('Buscar equipo, marca o modelo', Icons.search),
              ),
            ),
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('equipos')
                    .orderBy('nombre')
                    .snapshots(),
                builder: (_, snap) {
                  if (!snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final docs = snap.data!.docs.where((d) {
                    final t = '${d.data()['nombre']} ${d.data()['marca']} '
                            '${d.data()['modelo']}'
                        .toLowerCase();
                    return _q.isEmpty || t.contains(_q);
                  }).toList();
                  if (docs.isEmpty) {
                    return const Center(child: Text('Sin equipos'));
                  }
                  return ListView.builder(
                    controller: scroll,
                    itemCount: docs.length,
                    itemBuilder: (_, i) {
                      final d = docs[i].data();
                      return ListTile(
                        leading: const Icon(Icons.medical_services_outlined,
                            color: AppColors.primary),
                        title: Text((d['nombre'] ?? '').toString()),
                        subtitle: Text('${d['marca'] ?? ''} · ${d['modelo'] ?? ''}'),
                        onTap: () => Navigator.pop(context, d),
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
