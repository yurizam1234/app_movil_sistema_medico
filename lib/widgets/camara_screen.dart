import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../config/app_colors.dart';
import '../services/foto_service.dart';

// ═══════════════════════════════════════════════════════════════════════
//  CÁMARA DENTRO DE LA APP
//  `image_picker` abre la cámara del sistema como otra app y, en teléfonos
//  con poca memoria, Android cierra MedControl mientras tanto (la app se
//  reinicia al volver). Esta pantalla toma la foto sin salir de MedControl.
// ═══════════════════════════════════════════════════════════════════════
class CamaraScreen extends StatefulWidget {
  const CamaraScreen({super.key});

  /// Punto de entrada único para obtener una foto en la app.
  /// - Cámara: pantalla propia ([CamaraScreen]), sin salir de la app.
  /// - Galería: selector del sistema (`image_picker`).
  /// Devuelve la foto ya reducida (ver [FotoService]) o null si se canceló.
  static Future<File?> obtenerFoto(
      BuildContext context, ImageSource source) async {
    if (source == ImageSource.camera) {
      return Navigator.of(context).push<File>(
        MaterialPageRoute(
            fullscreenDialog: true, builder: (_) => const CamaraScreen()),
      );
    }
    final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: FotoService.calidad,
        maxWidth: FotoService.anchoMaximo);
    return x == null ? null : File(x.path);
  }

  @override
  State<CamaraScreen> createState() => _CamaraScreenState();
}

class _CamaraScreenState extends State<CamaraScreen>
    with WidgetsBindingObserver {
  CameraController? _ctrl;
  List<CameraDescription> _camaras = const [];
  int _indice = 0;
  FlashMode _flash = FlashMode.off;

  String? _error;
  bool _capturando = false;
  File? _foto; // foto tomada, pendiente de confirmar

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _iniciar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ctrl?.dispose();
    super.dispose();
  }

  // Libera la cámara al salir a segundo plano y la recupera al volver.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _ctrl;
    if (state == AppLifecycleState.inactive) {
      if (c != null && c.value.isInitialized) {
        _ctrl = null;
        c.dispose();
        if (mounted) setState(() {});
      }
    } else if (state == AppLifecycleState.resumed && _ctrl == null) {
      _abrir(_indice);
    }
  }

  Future<void> _iniciar() async {
    try {
      _camaras = await availableCameras();
      if (_camaras.isEmpty) {
        setState(() => _error = 'Este dispositivo no tiene cámara.');
        return;
      }
      final trasera = _camaras
          .indexWhere((c) => c.lensDirection == CameraLensDirection.back);
      await _abrir(trasera < 0 ? 0 : trasera);
    } catch (e) {
      _mostrarError(e);
    }
  }

  Future<void> _abrir(int indice) async {
    final anterior = _ctrl;
    _ctrl = null;
    await anterior?.dispose();

    final c = CameraController(
      _camaras[indice],
      ResolutionPreset.high, // 720p: nítida y liviana para Firestore
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    try {
      await c.initialize();
      await c.setFlashMode(_flash).catchError((_) {});
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _ctrl   = c;
        _indice = indice;
        _error  = null;
      });
    } catch (e) {
      await c.dispose();
      _mostrarError(e);
    }
  }

  void _mostrarError(Object e) {
    if (!mounted) return;
    final denegado = e is CameraException &&
        e.code.toLowerCase().contains('denied');
    setState(() => _error = denegado
        ? 'MedControl no tiene permiso para usar la cámara.\n'
          'Actívalo en Ajustes > Aplicaciones > MedControl > Permisos.'
        : 'No se pudo abrir la cámara. Inténtalo de nuevo.');
  }

  Future<void> _capturar() async {
    final c = _ctrl;
    if (c == null || !c.value.isInitialized || _capturando) return;
    setState(() => _capturando = true);
    try {
      final x = await c.takePicture();
      final reducida = await compute(_reducir, x.path);
      if (!mounted) return;
      setState(() => _foto = File(reducida));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('No se pudo tomar la foto. Inténtalo de nuevo.'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _capturando = false);
    }
  }

  void _cambiarFlash() {
    final c = _ctrl;
    if (c == null) return;
    final siguiente = _flash == FlashMode.off
        ? FlashMode.auto
        : _flash == FlashMode.auto
            ? FlashMode.always
            : FlashMode.off;
    c.setFlashMode(siguiente).then((_) {
      if (mounted) setState(() => _flash = siguiente);
    }).catchError((_) {});
  }

  IconData get _iconoFlash => switch (_flash) {
        FlashMode.auto   => Icons.flash_auto_rounded,
        FlashMode.always => Icons.flash_on_rounded,
        _                => Icons.flash_off_rounded,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: _foto != null ? _vistaConfirmar() : _vistaCamara(),
      ),
    );
  }

  // ── Vista previa en vivo ───────────────────────────────────────────
  Widget _vistaCamara() {
    final c = _ctrl;
    return Column(
      children: [
        // Barra superior
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                tooltip: 'Cancelar',
              ),
              const Spacer(),
              if (c != null)
                IconButton(
                  onPressed: _cambiarFlash,
                  icon: Icon(_iconoFlash, color: Colors.white),
                  tooltip: 'Flash',
                ),
            ],
          ),
        ),

        // Imagen de la cámara
        Expanded(
          child: Center(
            child: _error != null
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 15, height: 1.4)),
                  )
                : c == null
                    ? const CircularProgressIndicator(color: Colors.white)
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: CameraPreview(c),
                      ),
          ),
        ),

        // Controles
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SizedBox(width: 48),
              GestureDetector(
                onTap: c == null ? null : _capturar,
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                  ),
                  padding: const EdgeInsets.all(5),
                  child: _capturando
                      ? const CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 3)
                      : Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: c == null ? Colors.white38 : Colors.white,
                          ),
                        ),
                ),
              ),
              SizedBox(
                width: 48,
                child: _camaras.length > 1 && c != null && !_capturando
                    ? IconButton(
                        onPressed: () =>
                            _abrir((_indice + 1) % _camaras.length),
                        icon: const Icon(Icons.cameraswitch_rounded,
                            color: Colors.white),
                        tooltip: 'Cambiar cámara',
                      )
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Confirmar la foto tomada ───────────────────────────────────────
  Widget _vistaConfirmar() {
    return Column(
      children: [
        Expanded(
          child: Center(
            child: Image.file(_foto!, fit: BoxFit.contain),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _foto = null),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Repetir'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pop(context, _foto),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Usar foto',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Endereza la foto según su EXIF, la reduce al ancho de [FotoService] y
/// la guarda en JPEG con la misma calidad que usa `image_picker`, para que
/// quepa en un documento de Firestore. Corre en un isolate aparte.
Future<String> _reducir(String ruta) async {
  final original = img.decodeImage(await File(ruta).readAsBytes());
  if (original == null) return ruta;
  var foto = img.bakeOrientation(original);
  if (foto.width > FotoService.anchoMaximo) {
    foto = img.copyResize(foto, width: FotoService.anchoMaximo.toInt());
  }
  final salida = '${ruta.substring(0, ruta.lastIndexOf('.'))}_mc.jpg';
  await File(salida)
      .writeAsBytes(img.encodeJpg(foto, quality: FotoService.calidad));
  return salida;
}
