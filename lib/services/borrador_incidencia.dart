import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Borrador del formulario "Registrar incidencia" (enfermera).
///
/// Al tomar una foto, Android abre la cámara como otra app y, en teléfonos
/// con poca memoria, cierra MedControl mientras tanto. Al volver, la app
/// arranca de cero y se perdería lo escrito. Por eso, justo antes de abrir
/// la cámara o la galería se guarda aquí el formulario; si la app se
/// reinicia, el splash lo detecta y reabre el formulario con estos datos.
///
/// Se guarda en un archivo JSON en la carpeta temporal de la app (no hace
/// falta ningún paquete extra) y caduca a las 2 horas.
class BorradorIncidencia {
  BorradorIncidencia._();

  static const _caducidad = Duration(hours: 2);

  static File get _archivo =>
      File('${Directory.systemTemp.path}/borrador_incidencia.json');

  static Future<void> guardar(String uid, Map<String, dynamic> datos) async {
    try {
      final json = jsonEncode({
        'uid':   uid,
        'fecha': DateTime.now().toIso8601String(),
        'datos': _serializable(datos),
      });
      await _archivo.writeAsString(json, flush: true);
    } catch (_) {}
  }

  /// Datos del borrador de [uid], o null si no hay uno vigente.
  static Future<Map<String, dynamic>?> leer(String uid) async {
    try {
      if (!await _archivo.exists()) return null;
      final json = jsonDecode(await _archivo.readAsString());
      if (json is! Map || json['uid'] != uid) return null;
      final fecha = DateTime.tryParse('${json['fecha']}');
      if (fecha == null || DateTime.now().difference(fecha) > _caducidad) {
        await borrar();
        return null;
      }
      final datos = json['datos'];
      return datos is Map ? Map<String, dynamic>.from(datos) : null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> existe(String uid) async => await leer(uid) != null;

  static Future<void> borrar() async {
    try {
      if (await _archivo.exists()) await _archivo.delete();
    } catch (_) {}
  }

  /// Convierte lo que no es JSON (p. ej. `Timestamp` de Firestore) a texto.
  static dynamic _serializable(dynamic v) {
    if (v == null || v is String || v is num || v is bool) return v;
    if (v is Timestamp) return v.toDate().toIso8601String();
    if (v is DateTime) return v.toIso8601String();
    if (v is Map) {
      return v.map((k, val) => MapEntry('$k', _serializable(val)));
    }
    if (v is Iterable) return v.map(_serializable).toList();
    return v.toString();
  }
}
