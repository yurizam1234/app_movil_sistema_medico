import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Guarda las fotos en Firestore (colección `fotos`) mientras Firebase
/// Storage no esté activado, porque Storage exige el plan Blaze.
///
/// Cada foto va en su propio documento como `Blob`. En la incidencia, el
/// mantenimiento o el mensaje se guarda la referencia `firestore://fotos/{id}`
/// en el mismo campo donde antes iba la URL de Storage, así que las fotos
/// antiguas con URL `https://` se siguen mostrando igual.
class FotoService {
  FotoService._();

  static const prefijo = 'firestore://fotos/';

  /// Parámetros para `ImagePicker.pickImage`: dejan cada foto en ~50-150 KB.
  static const anchoMaximo = 800.0;
  static const calidad     = 60;

  /// Un documento de Firestore admite 1 MiB; se deja margen para los campos.
  static const _maxBytes = 900 * 1024;

  static final _cache = <String, Future<Uint8List?>>{};

  static bool esReferencia(String url) => url.startsWith(prefijo);

  /// Guarda la foto y devuelve la referencia para guardar en el registro.
  /// [contexto] es 'incidencias', 'mantenimientos' o 'chats'.
  static Future<String> subir(
    File archivo, {
    required String contexto,
    required String refId,
  }) async {
    final bytes = await archivo.readAsBytes();
    if (bytes.length > _maxBytes) {
      throw FirebaseException(
        plugin: 'fotos',
        code: 'foto-muy-grande',
        message: 'La foto es demasiado pesada. Toma otra con menos detalle '
            'o desde más lejos.',
      );
    }

    final doc = FirebaseFirestore.instance.collection('fotos').doc();
    await doc.set({
      'datos':     Blob(bytes),
      'bytes':     bytes.length,
      'contexto':  contexto,
      'refId':     refId,
      'subidoPor': FirebaseAuth.instance.currentUser!.uid,
      'fecha':     FieldValue.serverTimestamp(),
    });

    final ref = '$prefijo${doc.id}';
    _cache[ref] = Future.value(bytes);
    return ref;
  }

  /// Devuelve los bytes de una referencia `firestore://fotos/{id}`, o null
  /// si la foto no existe. El resultado queda en caché durante la sesión.
  static Future<Uint8List?> leer(String ref) =>
      _cache.putIfAbsent(ref, () async {
        final id  = ref.substring(prefijo.length);
        final doc = await FirebaseFirestore.instance
            .collection('fotos')
            .doc(id)
            .get();
        final datos = doc.data()?['datos'];
        return datos is Blob ? datos.bytes : null;
      });
}
