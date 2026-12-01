import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Crea avisos en `notificaciones/{uid}/items` para que la enfermera y el
/// biomédico se enteren de lo que pasa con una incidencia.
///
/// Los errores se ignoran: el aviso nunca debe impedir la acción principal.
class NotificacionService {
  NotificacionService._();

  static Future<void> enviar({
    required String uid,
    required String titulo,
    required String cuerpo,
    required String tipo, // asignacion | estado | mensaje | observacion | mantenimiento | instalacion
    String? incidenciaId,
    String? instalacionId,
  }) async {
    if (uid.isEmpty || uid == FirebaseAuth.instance.currentUser?.uid) return;
    try {
      await FirebaseFirestore.instance
          .collection('notificaciones')
          .doc(uid)
          .collection('items')
          .add({
        'titulo':       titulo,
        'cuerpo':       cuerpo,
        'tipo':         tipo,
        'incidenciaId': incidenciaId,
        'instalacionId': instalacionId,
        'leido':        false,
        'timestamp':    FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  /// Avisa a la enfermera que registró la incidencia.
  static Future<void> aEnfermera(
    String incidenciaId, {
    required String titulo,
    required String cuerpo,
    required String tipo,
  }) =>
      _aParticipante(incidenciaId, 'enfermeraId', titulo, cuerpo, tipo);

  /// Avisa al biomédico asignado a la incidencia (si tiene).
  static Future<void> aTecnico(
    String incidenciaId, {
    required String titulo,
    required String cuerpo,
    required String tipo,
  }) =>
      _aParticipante(incidenciaId, 'tecnicoId', titulo, cuerpo, tipo);

  static Future<void> _aParticipante(String incidenciaId, String campo,
      String titulo, String cuerpo, String tipo) async {
    try {
      final inc = await FirebaseFirestore.instance
          .collection('incidencias')
          .doc(incidenciaId)
          .get();
      final uid = inc.data()?[campo] as String?;
      if (uid == null) return;
      await enviar(
        uid: uid,
        titulo: titulo,
        cuerpo: cuerpo,
        tipo: tipo,
        incidenciaId: incidenciaId,
      );
    } catch (_) {}
  }

  /// Avisa a todos los gerentes activos (incidencias críticas, etc.).
  static Future<void> aGerencia({
    required String titulo,
    required String cuerpo,
    required String tipo,
    String? incidenciaId,
  }) async {
    try {
      final gerentes = await FirebaseFirestore.instance
          .collection('usuarios')
          .where('rol', isEqualTo: 'gerente')
          .get();
      for (final g in gerentes.docs) {
        if (g.data()['estado'] == 'inactivo' || g.data()['activo'] == false) {
          continue;
        }
        await enviar(
          uid: g.id,
          titulo: titulo,
          cuerpo: cuerpo,
          tipo: tipo,
          incidenciaId: incidenciaId,
        );
      }
    } catch (_) {}
  }

  /// Nombre del usuario actual según su perfil, para firmar los avisos.
  static Future<String> miNombre() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 'El técnico';
    try {
      final doc = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(uid)
          .get();
      final nombre = (doc.data()?['nombre'] ?? '').toString();
      return nombre.isEmpty ? 'El técnico' : nombre;
    } catch (_) {
      return 'El técnico';
    }
  }
}
