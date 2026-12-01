import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../config/app_colors.dart';
import '../services/foto_service.dart';

/// Muestra una foto guardada en Firestore (`firestore://fotos/{id}`) o en
/// una URL normal (`https://`, fotos antiguas de Storage).
class FotoRemota extends StatelessWidget {
  final String url;
  final double? width, height;
  final BoxFit fit;

  const FotoRemota(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    if (!FotoService.esReferencia(url)) {
      return Image.network(url,
          width: width,
          height: height,
          fit: fit,
          loadingBuilder: (_, child, progress) =>
              progress == null ? child : _cargando(),
          errorBuilder: (_, _, _) => _error());
    }

    return FutureBuilder<Uint8List?>(
      future: FotoService.leer(url),
      builder: (_, snap) {
        if (snap.connectionState != ConnectionState.done) return _cargando();
        final bytes = snap.data;
        if (snap.hasError || bytes == null) return _error();
        return Image.memory(bytes,
            width: width,
            height: height,
            fit: fit,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => _error());
      },
    );
  }

  Widget _cargando() => Container(
        width: width,
        height: height ?? 150,
        color: AppColors.background,
        alignment: Alignment.center,
        child: const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2)),
      );

  Widget _error() => Container(
        width: width,
        height: height,
        color: AppColors.divider,
        alignment: Alignment.center,
        child: const Icon(Icons.broken_image_outlined,
            color: AppColors.textSecondary),
      );
}
