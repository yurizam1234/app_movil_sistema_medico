import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../config/app_colors.dart';
import '../../config/firebase_errors.dart';
import '../../config/roles.dart';
import '../../models/incidencia.dart';
import '../../services/borrador_incidencia.dart';
import '../../services/foto_service.dart';
import '../../widgets/camara_screen.dart';

// ═══════════════════════════════════════════════════════════════════════
//  REGISTRAR INCIDENCIA — MÓDULO ENFERMERA
// ═══════════════════════════════════════════════════════════════════════
class RegistrarIncidenciaEnfermeraScreen extends StatefulWidget {
  const RegistrarIncidenciaEnfermeraScreen({super.key});

  @override
  State<RegistrarIncidenciaEnfermeraScreen> createState() =>
      _RegistrarIncidenciaEnfermeraScreenState();
}

class _RegistrarIncidenciaEnfermeraScreenState
    extends State<RegistrarIncidenciaEnfermeraScreen> {
  final _formKey  = GlobalKey<FormState>();
  final _descCtrl = TextEditingController();

  // ── Equipo seleccionado ─────────────────────────────────────────────
  Map<String, dynamic>? _equipoSeleccionado;
  bool _usarOtroEquipo = false;

  /// Equipo leído con el escáner QR (null si se entró sin escanear).
  Map<String, dynamic>? _equipoEscaneado;

  // Campos de "Otro equipo"
  final _otroNombreCtrl    = TextEditingController();
  final _otroCategoriaCtrl = TextEditingController();
  final _otroMarcaCtrl     = TextEditingController();
  final _otroModeloCtrl    = TextEditingController();
  final _otroSerieCtrl     = TextEditingController();
  final _otroAreaCtrl      = TextEditingController();
  final _otroObsCtrl       = TextEditingController();

  // ── Tipo de incidencia ──────────────────────────────────────────────
  static const _tipos = [
    'Falla eléctrica',
    'Falla mecánica',
    'Error de software',
    'Calibración',
    'Daño físico',
    'Mantenimiento preventivo',
    'Solicitud de revisión',
    'Otro',
  ];
  String? _tipoSeleccionado;
  final _otroTipoCtrl = TextEditingController();

  // ── Fotos ───────────────────────────────────────────────────────────
  final List<File> _fotos = [];
  final _picker = ImagePicker();
  static const _maxFotos = 4;

  // ── Estado de envío ─────────────────────────────────────────────────
  bool _enviando   = false;
  bool _argsLoaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    if (args != null && !_argsLoaded) {
      _argsLoaded = true;
      if (args['restaurarBorrador'] == true) {
        _restaurarBorrador();
        return;
      }
      final escaneado = args['equipoPreseleccionado'];
      if (escaneado is Map) {
        // Equipo verificado por QR: ya no se piden sus datos.
        final eq = Map<String, dynamic>.from(escaneado);
        setState(() {
          _equipoEscaneado    = eq;
          _equipoSeleccionado = eq;
          _usarOtroEquipo     = false;
        });
      } else if (args['usarOtroEquipo'] == true) {
        // Equipo escaneado que no está en el sistema: se adelanta el nombre
        // leído del QR (si lo hay) y se llenan los demás datos.
        final sugerido = (args['nombreSugerido'] ?? '').toString();
        if (sugerido.isNotEmpty) _otroNombreCtrl.text = sugerido;
        // Si el QR traía la ficha del equipo, se autocompleta el resto.
        final datos = args['datosQr'];
        if (datos is Map) {
          void llenar(TextEditingController c, String k) {
            final v = (datos[k] ?? '').toString().trim();
            if (v.isNotEmpty) c.text = v;
          }
          llenar(_otroNombreCtrl,    'nombre');
          llenar(_otroCategoriaCtrl, 'categoria');
          llenar(_otroMarcaCtrl,     'marca');
          llenar(_otroModeloCtrl,    'modelo');
          llenar(_otroSerieCtrl,     'serie');
          llenar(_otroAreaCtrl,      'area');
          llenar(_otroObsCtrl,       'observaciones');
        }
        setState(() => _usarOtroEquipo = true);
      }
    }
  }

  // ── Borrador (por si Android cierra la app al abrir la cámara) ──────
  Map<String, dynamic> _datosBorrador() => {
        'equipoEscaneado':    _equipoEscaneado,
        'equipoSeleccionado': identical(_equipoSeleccionado, _equipoEscaneado)
            ? null
            : _equipoSeleccionado,
        'usarOtroEquipo':     _usarOtroEquipo,
        'otroNombre':         _otroNombreCtrl.text,
        'otroCategoria':      _otroCategoriaCtrl.text,
        'otroMarca':          _otroMarcaCtrl.text,
        'otroModelo':         _otroModeloCtrl.text,
        'otroSerie':          _otroSerieCtrl.text,
        'otroArea':           _otroAreaCtrl.text,
        'otroObs':            _otroObsCtrl.text,
        'tipo':               _tipoSeleccionado,
        'otroTipo':           _otroTipoCtrl.text,
        'descripcion':        _descCtrl.text,
        'fotos':              _fotos.map((f) => f.path).toList(),
      };

  Future<void> _guardarBorrador() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) await BorradorIncidencia.guardar(uid, _datosBorrador());
  }

  /// Reabre el formulario tal como estaba antes de que Android cerrara la
  /// app, y recupera la foto que se tomó en ese momento.
  Future<void> _restaurarBorrador() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final b = uid == null ? null : await BorradorIncidencia.leer(uid);
    await BorradorIncidencia.borrar();

    // Foto tomada mientras la app estaba cerrada (solo Android).
    final recuperadas = <File>[];
    if (Platform.isAndroid) {
      try {
        final lost = await _picker.retrieveLostData();
        for (final x in lost.files ?? const <XFile>[]) {
          recuperadas.add(File(x.path));
        }
      } catch (_) {}
    }

    if (!mounted || b == null) return;
    Map<String, dynamic>? mapa(dynamic v) =>
        v is Map ? Map<String, dynamic>.from(v) : null;
    String txt(String k) => (b[k] ?? '').toString();

    setState(() {
      _equipoEscaneado    = mapa(b['equipoEscaneado']);
      _equipoSeleccionado = mapa(b['equipoSeleccionado']) ?? _equipoEscaneado;
      _usarOtroEquipo     = b['usarOtroEquipo'] == true;
      if (_usarOtroEquipo) _equipoSeleccionado = null;
      _otroNombreCtrl.text    = txt('otroNombre');
      _otroCategoriaCtrl.text = txt('otroCategoria');
      _otroMarcaCtrl.text     = txt('otroMarca');
      _otroModeloCtrl.text    = txt('otroModelo');
      _otroSerieCtrl.text     = txt('otroSerie');
      _otroAreaCtrl.text      = txt('otroArea');
      _otroObsCtrl.text       = txt('otroObs');
      _tipoSeleccionado       = b['tipo'] as String?;
      _otroTipoCtrl.text      = txt('otroTipo');
      _descCtrl.text          = txt('descripcion');
      _fotos
        ..clear()
        ..addAll([
          for (final p in (b['fotos'] as List? ?? const []))
            if (File('$p').existsSync()) File('$p'),
        ]);
      for (final f in recuperadas) {
        if (_fotos.length < _maxFotos) _fotos.add(f);
      }
    });
  }

  /// Pasa a "Otro equipo". Si había un equipo escaneado, sus datos se
  /// copian al formulario para que solo se corrija lo que esté mal.
  void _activarOtroEquipo() {
    final eq = _equipoEscaneado;
    if (eq != null && _otroNombreCtrl.text.trim().isEmpty) {
      String v(String k) => (eq[k] ?? '').toString();
      _otroNombreCtrl.text    = v('nombre');
      _otroCategoriaCtrl.text = v('categoria');
      _otroMarcaCtrl.text     = v('marca');
      _otroModeloCtrl.text    = v('modelo');
      _otroSerieCtrl.text     = v('serie');
      _otroAreaCtrl.text      = v('area');
    }
    setState(() {
      _usarOtroEquipo     = true;
      _equipoSeleccionado = null;
    });
  }

  @override
  void dispose() {
    BorradorIncidencia.borrar();
    _descCtrl.dispose();
    _otroNombreCtrl.dispose();
    _otroCategoriaCtrl.dispose();
    _otroMarcaCtrl.dispose();
    _otroModeloCtrl.dispose();
    _otroSerieCtrl.dispose();
    _otroAreaCtrl.dispose();
    _otroObsCtrl.dispose();
    _otroTipoCtrl.dispose();
    super.dispose();
  }

  // ── Agregar foto ────────────────────────────────────────────────────
  void _agregarFoto() {
    if (_fotos.length >= _maxFotos) {
      _snack('Máximo $_maxFotos fotos permitidas');
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const CircleAvatar(
                  backgroundColor: AppColors.primary,
                  child: Icon(Icons.camera_alt_rounded, color: Colors.white)),
              title: const Text('Tomar foto'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const CircleAvatar(
                  backgroundColor: AppColors.accent,
                  child: Icon(Icons.photo_library_rounded, color: Colors.white)),
              title: const Text('Elegir de galería'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    // La cámara es una pantalla propia (no sale de la app). La galería sí
    // es otra app: por si Android cierra MedControl mientras tanto, se
    // guarda un borrador para volver al formulario con todo lo escrito.
    final esGaleria = source == ImageSource.gallery;
    if (esGaleria) await _guardarBorrador();
    File? foto;
    try {
      foto = await CamaraScreen.obtenerFoto(context, source);
    } catch (_) {
      if (mounted) _snack('No se pudo abrir la galería.');
    } finally {
      if (esGaleria) await BorradorIncidencia.borrar();
    }
    if (foto == null || !mounted) return;
    setState(() => _fotos.add(foto!));
  }

  // ── Subir fotos (Firestore, ver FotoService) ────────────────────────
  Future<List<String>> _subirFotos(String incidenciaId) async {
    final urls = <String>[];
    for (final f in _fotos) {
      urls.add(await FotoService.subir(f,
          contexto: 'incidencias', refId: incidenciaId));
    }
    return urls;
  }

  // ── Guardar en Firestore ────────────────────────────────────────────
  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_usarOtroEquipo && _equipoSeleccionado == null) {
      _snack('Selecciona un equipo o elige "Otro equipo"');
      return;
    }
    if (_tipoSeleccionado == null) {
      _snack('Selecciona el tipo de incidencia');
      return;
    }

    setState(() => _enviando = true);

    try {
      final uid  = FirebaseAuth.instance.currentUser!.uid;
      final tipo = _tipoSeleccionado == 'Otro'
          ? _otroTipoCtrl.text.trim()
          : _tipoSeleccionado!;

      final equipoData = _usarOtroEquipo
          ? {
              'id':        'OTRO',
              'nombre':    _otroNombreCtrl.text.trim(),
              'categoria': _otroCategoriaCtrl.text.trim(),
              'marca':     _otroMarcaCtrl.text.trim(),
              'modelo':    _otroModeloCtrl.text.trim(),
              'serie':     _otroSerieCtrl.text.trim(),
              'area':      _otroAreaCtrl.text.trim(),
              'esOtro':    true,
            }
          : _equipoSeleccionado!;

      final docRef = FirebaseFirestore.instance.collection('incidencias').doc();
      final id     = docRef.id;
      final urls   = _fotos.isNotEmpty ? await _subirFotos(id) : <String>[];
      final ahora  = DateTime.now();

      await docRef.set({
        'equipoId':           equipoData['id'],
        'equipoNombre':       equipoData['nombre'],
        'equipoArea':         equipoData['area'] ?? '',
        'equipo':             equipoData,
        'tipo':               tipo,
        'descripcion':        _descCtrl.text.trim(),
        'observaciones':      _usarOtroEquipo ? _otroObsCtrl.text.trim() : '',
        'estado':             'Pendiente',
        'enfermeraId':        uid,
        'tecnicoId':          null,
        'fotos':              urls,
        'fechaCreacion':      Timestamp.fromDate(ahora),
        'fechaActualizacion': Timestamp.fromDate(ahora),
        'historial': [
          HistorialItem(
            fecha:       ahora,
            descripcion: 'Incidencia registrada por enfermera',
            estado:      'Pendiente',
            autor:       uid,
          ).toJson()
        ],
        'esOtroEquipo': _usarOtroEquipo,
      });

      await _notificarBiomedicos(
        incidenciaId: id,
        equipo: (equipoData['nombre'] ?? 'Equipo').toString(),
        area:   (equipoData['area'] ?? '').toString(),
        tipo:   tipo,
      );

      if (!mounted) return;
      setState(() => _enviando = false);
      _mostrarExito(id);
    } catch (e) {
      if (!mounted) return;
      setState(() => _enviando = false);
      _snack(mensajeErrorFirebase(e));
    }
  }

  /// Crea una notificación para cada biomédico activo. Si falla, la
  /// incidencia ya quedó guardada, así que no se interrumpe el registro.
  Future<void> _notificarBiomedicos({
    required String incidenciaId,
    required String equipo,
    required String area,
    required String tipo,
  }) async {
    try {
      final db = FirebaseFirestore.instance;
      // Biomédicos (para atenderla) y gerencia (para seguimiento).
      final destinatarios = await db
          .collection('usuarios')
          .where('rol', whereIn: [Roles.biomedico, Roles.gerente])
          .get();
      final batch = db.batch();
      for (final u in destinatarios.docs) {
        final data = u.data();
        if (data['estado'] == 'inactivo' || data['activo'] == false) continue;
        final esGerente = data['rol'] == Roles.gerente;
        batch.set(
          db.collection('notificaciones').doc(u.id).collection('items').doc(),
          {
            'titulo':       esGerente
                ? 'Incidencia registrada: $equipo'
                : 'Nueva solicitud: $equipo',
            'cuerpo':       '$tipo${area.isNotEmpty ? ' — $area' : ''}',
            'tipo':         esGerente ? 'incidencia' : 'asignacion',
            'incidenciaId': incidenciaId,
            'leido':        false,
            'timestamp':    FieldValue.serverTimestamp(),
          },
        );
      }
      await batch.commit();
    } catch (_) {}
  }

  void _mostrarExito(String id) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72, height: 72,
              decoration: const BoxDecoration(
                  color: Color(0xFFECFDF5), shape: BoxShape.circle),
              child: const Icon(Icons.check_circle_rounded,
                  color: AppColors.resolved, size: 40),
            ),
            const SizedBox(height: 20),
            const Text('¡Incidencia registrada!',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 8),
            Text(
              'Folio: #${id.substring(0, 8).toUpperCase()}\nSe ha notificado al equipo de biomédica.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 14, height: 1.5),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Aceptar'),
            ),
          ),
        ],
      ),
    );
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.error,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));

  void _seleccionarEquipo() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _EquipoSelectorSheet(
        onSeleccionado: (eq) => setState(() {
          _equipoSeleccionado = eq;
          _usarOtroEquipo     = false;
        }),
        onOtroEquipo: _activarOtroEquipo,
      ),
    );
  }

  /// El equipo escaneado sigue siendo el elegido (no se cambió de equipo).
  bool get _equipoVerificado =>
      _equipoEscaneado != null &&
      !_usarOtroEquipo &&
      identical(_equipoSeleccionado, _equipoEscaneado);

  /// Número de sección: sin la sección "Equipo médico", las demás suben uno.
  int _n(int seccion) => _equipoVerificado ? seccion - 1 : seccion;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Registrar Incidencia',
            style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ── Equipo escaneado y verificado: solo su recuadro (el nombre
            //    no se repite) y, debajo, un botón discreto para cambiarlo ──
            if (_equipoVerificado) ...[
              _EquipoEscaneadoBanner(equipo: _equipoEscaneado!),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _seleccionarEquipo,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    textStyle: const TextStyle(fontSize: 12),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('¿Otro equipo médico?'),
                ),
              ),
            ] else ...[
              // ── 1. Equipo ─────────────────────────────────────────
              _SectionHeader('1. Equipo médico', Icons.medical_services_outlined),
              const SizedBox(height: 10),
              _EquipoSelector(
                equipoSeleccionado: _equipoSeleccionado,
                usarOtroEquipo:     _usarOtroEquipo,
                nombreOtroEquipo:   _otroNombreCtrl.text.trim(),
                onTap:              _seleccionarEquipo,
              ),
            ],

            if (_usarOtroEquipo) ...[
              const SizedBox(height: 14),
              _buildCard(
                child: Column(
                  children: [
                    _buildField(_otroNombreCtrl,    'Nombre del equipo *',         required: true,
                        onChanged: (_) => setState(() {})),
                    _buildField(_otroCategoriaCtrl, 'Categoría / Tipo',            required: false),
                    _buildField(_otroMarcaCtrl,     'Marca',                       required: false),
                    _buildField(_otroModeloCtrl,    'Modelo',                      required: false),
                    _buildField(_otroSerieCtrl,     'N.º de serie',                required: false),
                    _buildField(_otroAreaCtrl,      'Área / Servicio *',           required: true),
                    _buildField(_otroObsCtrl,       'Observaciones del equipo',
                        required: false, maxLines: 2),
                  ],
                ),
              ),
            ],

            SizedBox(height: _equipoVerificado ? 8 : 20),

            // ── 2. Tipo ─────────────────────────────────────────────
            _SectionHeader('${_n(2)}. Tipo de incidencia', Icons.category_outlined),
            const SizedBox(height: 10),
            _buildCard(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _tipos.map((t) => _TipoChip(
                  label:    t,
                  selected: _tipoSeleccionado == t,
                  onTap:    () => setState(() => _tipoSeleccionado = t),
                )).toList(),
              ),
            ),

            if (_tipoSeleccionado == 'Otro') ...[
              const SizedBox(height: 12),
              _buildCard(
                child: TextFormField(
                  controller: _otroTipoCtrl,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Describe el tipo de incidencia'
                      : null,
                  decoration:
                      _inputDeco('Especifica el tipo *', Icons.edit_outlined),
                ),
              ),
            ],

            const SizedBox(height: 20),

            // ── 3. Descripción ──────────────────────────────────────
            _SectionHeader('${_n(3)}. Descripción', Icons.description_outlined),
            const SizedBox(height: 10),
            _buildCard(
              child: TextFormField(
                controller: _descCtrl,
                maxLines: 4,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Describe la incidencia';
                  }
                  if (v.trim().length < 10) return 'Mínimo 10 caracteres';
                  return null;
                },
                decoration: _inputDeco(
                    'Describe el problema detalladamente...',
                    Icons.notes_rounded),
              ),
            ),

            const SizedBox(height: 20),

            // ── 4. Fotos ────────────────────────────────────────────
            _SectionHeader(
                '${_n(4)}. Fotos (${_fotos.length}/$_maxFotos)',
                Icons.photo_camera_outlined),
            const SizedBox(height: 10),
            _buildCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_fotos.isNotEmpty) ...[
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8),
                      itemCount: _fotos.length,
                      itemBuilder: (_, i) => Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.file(_fotos[i],
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.cover),
                          ),
                          Positioned(
                            top: 4, right: 4,
                            child: GestureDetector(
                              onTap: () =>
                                  setState(() => _fotos.removeAt(i)),
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                    color: AppColors.error,
                                    shape: BoxShape.circle),
                                child: const Icon(Icons.close,
                                    color: Colors.white, size: 14),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (_fotos.length < _maxFotos)
                    OutlinedButton.icon(
                      onPressed: _agregarFoto,
                      icon: const Icon(Icons.add_a_photo_outlined, size: 20),
                      label: const Text('Agregar foto'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side:
                            const BorderSide(color: AppColors.primary),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        minimumSize: const Size(double.infinity, 44),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // ── Botón enviar ────────────────────────────────────────
            SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: _enviando ? null : _guardar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  elevation: 3,
                ),
                child: _enviando
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20, height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.5, color: Colors.white),
                          ),
                          SizedBox(width: 12),
                          Text('Enviando...', style: TextStyle(fontSize: 16)),
                        ],
                      )
                    : const Text('Registrar Incidencia',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildCard({required Widget child}) => Card(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      );

  Widget _buildField(TextEditingController ctrl, String label,
      {required bool required, int maxLines = 1, ValueChanged<String>? onChanged}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: ctrl,
          maxLines: maxLines,
          onChanged: onChanged,
          validator: required
              ? (v) => (v == null || v.trim().isEmpty) ? 'Campo requerido' : null
              : null,
          decoration: _inputDeco(label, Icons.edit_outlined),
        ),
      );

  InputDecoration _inputDeco(String label, IconData icon) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: AppColors.textSecondary, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.divider, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        filled: true,
        fillColor: AppColors.background,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      );
}

// ══════════════════════════════════════════════════════════════════════
//  WIDGETS AUXILIARES
// ══════════════════════════════════════════════════════════════════════

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionHeader(this.title, this.icon);

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 8),
          Text(title,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary)),
        ],
      );
}

class _TipoChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _TipoChip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color:  selected ? AppColors.primary : Colors.white,
            border: Border.all(
                color: selected ? AppColors.primary : AppColors.divider,
                width: 1.5),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(label,
              style: TextStyle(
                  color: selected ? Colors.white : AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight:
                      selected ? FontWeight.bold : FontWeight.normal)),
        ),
      );
}

class _EquipoSelector extends StatelessWidget {
  final Map<String, dynamic>? equipoSeleccionado;
  final bool usarOtroEquipo;
  final String? nombreOtroEquipo;
  final VoidCallback onTap;
  const _EquipoSelector({
    required this.equipoSeleccionado,
    required this.usarOtroEquipo,
    required this.onTap,
    this.nombreOtroEquipo,
  });

  @override
  Widget build(BuildContext context) {
    if (usarOtroEquipo) {
      return GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.accent, width: 1.5),
          ),
          child: Row(
            children: [
              const Icon(Icons.device_unknown_outlined,
                  color: AppColors.accent, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Otro equipo (no registrado)',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                            fontSize: 15)),
                    if (nombreOtroEquipo != null &&
                        nombreOtroEquipo!.isNotEmpty)
                      Text(nombreOtroEquipo!,
                          style: const TextStyle(
                              color: AppColors.accent,
                              fontWeight: FontWeight.w600,
                              fontSize: 13)),
                    const Text('Completa o corrige los datos del equipo abajo',
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 12)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      );
    }

    if (equipoSeleccionado != null) {
      return GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.primary, width: 1.5),
          ),
          child: Row(
            children: [
              Container(
                width: 44, height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.medical_services_outlined,
                    color: AppColors.primary, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(equipoSeleccionado!['nombre'] ?? 'Equipo',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                            fontSize: 15)),
                    Text(
                      '${equipoSeleccionado!['marca'] ?? ''} · ${equipoSeleccionado!['area'] ?? equipoSeleccionado!['ubicacion'] ?? ''}',
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right,
                  color: AppColors.textSecondary),
            ],
          ),
        ),
      );
    }

    // Sin selección
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.divider, width: 1.5),
        ),
        child: const Row(
          children: [
            Icon(Icons.add_circle_outline, color: AppColors.primary, size: 28),
            SizedBox(width: 14),
            Expanded(
              child: Text('Seleccionar equipo médico',
                  style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 15)),
            ),
            Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

// ── Banner: equipo verificado por QR ────────────────────────────────
class _EquipoEscaneadoBanner extends StatelessWidget {
  final Map<String, dynamic> equipo;
  const _EquipoEscaneadoBanner({required this.equipo});

  @override
  Widget build(BuildContext context) {
    String v(String k) => (equipo[k] ?? '').toString().trim();
    final detalles = [
      if (v('marca').isNotEmpty)  v('marca'),
      if (v('modelo').isNotEmpty) v('modelo'),
      if (v('serie').isNotEmpty)  'Serie ${v('serie')}',
      if (v('area').isNotEmpty)   v('area'),
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.resolved, width: 1.5),
      ),
      child: Row(
        children: [
          const Icon(Icons.qr_code_scanner_rounded,
              color: AppColors.resolved, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Equipo escaneado',
                    style: TextStyle(
                        color: AppColors.resolved,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(v('nombre').isEmpty ? 'Equipo médico' : v('nombre'),
                    style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.bold)),
                if (detalles.isNotEmpty)
                  Text(detalles,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12)),
              ],
            ),
          ),
          const Icon(Icons.verified_rounded,
              color: AppColors.resolved, size: 22),
        ],
      ),
    );
  }
}

// ── Selector de equipo (BottomSheet) ────────────────────────────────
class _EquipoSelectorSheet extends StatefulWidget {
  final void Function(Map<String, dynamic>) onSeleccionado;
  final VoidCallback onOtroEquipo;
  const _EquipoSelectorSheet(
      {required this.onSeleccionado, required this.onOtroEquipo});

  @override
  State<_EquipoSelectorSheet> createState() => _EquipoSelectorSheetState();
}

class _EquipoSelectorSheetState extends State<_EquipoSelectorSheet> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      builder: (ctx, scrollCtrl) => Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40, height: 4,
            decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 16),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Seleccionar equipo',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) =>
                      setState(() => _query = v.toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Buscar equipo...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            })
                        : null,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: AppColors.background,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Opción "Otro equipo"
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ListTile(
              onTap: () {
                Navigator.pop(ctx);
                widget.onOtroEquipo();
              },
              tileColor: AppColors.accent.withOpacity(0.08),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              leading: const Icon(Icons.device_unknown_outlined,
                  color: AppColors.accent),
              title: const Text('Otro equipo (no registrado)',
                  style: TextStyle(
                      fontWeight: FontWeight.w600, color: AppColors.accent)),
              trailing: const Icon(Icons.arrow_forward_ios, size: 14),
            ),
          ),

          const SizedBox(height: 8),
          const Divider(indent: 20, endIndent: 20),

          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('equipos')
                  .orderBy('nombre')
                  .snapshots(),
              builder: (_, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snap.data?.docs ?? [];
                if (docs.isEmpty) {
                  // Sin equipos inventados: se usa "Otro equipo" mientras
                  // el administrador no registre el inventario.
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Aún no hay equipos registrados.\n'
                        'Cierra esta lista y usa la opción "Otro equipo", '
                        'o pide al administrador que registre el inventario.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  );
                }

                final filtrados = _query.isEmpty
                    ? docs
                    : docs.where((d) {
                        final data = d.data();
                        return (data['nombre'] ?? '')
                                .toString()
                                .toLowerCase()
                                .contains(_query) ||
                            (data['area'] ?? '')
                                .toString()
                                .toLowerCase()
                                .contains(_query);
                      }).toList();

                return ListView.builder(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 4),
                  itemCount: filtrados.length,
                  itemBuilder: (_, i) {
                    final data = Map<String, dynamic>.from(filtrados[i].data())
                      ..['id'] = filtrados[i].id;
                    return ListTile(
                      onTap: () {
                        Navigator.pop(ctx);
                        widget.onSeleccionado(data);
                      },
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFEEF2FF),
                        child: Icon(Icons.medical_services_outlined,
                            color: AppColors.primary, size: 20),
                      ),
                      title: Text(data['nombre'] ?? ''),
                      subtitle: Text(
                          '${data['marca'] ?? ''} · ${data['area'] ?? ''}',
                          style: const TextStyle(fontSize: 12)),
                      trailing:
                          const Icon(Icons.arrow_forward_ios, size: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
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
