import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../config/roles.dart';
import '../config/routes.dart';
import '../models/incidencia.dart';
import '../screens/biomedico/chat_enfermeria_screen.dart';
import '../screens/biomedico/detalle_orden_screen.dart';
import '../screens/enfermera/detalle_solicitud_screen.dart';
import '../screens/gerente/detalle_incidencia_gerente_screen.dart';
import '../screens/instalaciones/detalle_instalacion_screen.dart';
import '../screens/instalaciones/instalaciones_screen.dart';

/// Abre lo que corresponde a un aviso, tanto desde la notificación del
/// celular como desde la lista de Notificaciones:
///  • tipo 'mensaje' → el chat de esa solicitud;
///  • tipo 'instalacion' → el detalle de la instalación;
///  • cualquier otro → la solicitud (detalle de la enfermera que la registró,
///    detalle de solo lectura del gerente u orden de trabajo del biomédico).
class AbrirAviso {
  AbrirAviso._();

  /// Datos que viajan dentro de la notificación del sistema.
  static String payload({
    String? incidenciaId,
    String? tipo,
    String? avisoId,
    String? instalacionId,
  }) =>
      jsonEncode(
          {'i': incidenciaId, 't': tipo, 'n': avisoId, 's': instalacionId});

  /// Al tocar una notificación del sistema.
  static Future<void> desdePayload(String? payload) async {
    if (payload == null || payload.isEmpty) return;
    try {
      final d = jsonDecode(payload) as Map<String, dynamic>;
      final nav = AppRoutes.navigatorKey.currentState;
      if (nav == null) return;
      await abrir(
        nav,
        incidenciaId: d['i'] as String?,
        tipo: d['t'] as String?,
        avisoId: d['n'] as String?,
        instalacionId: d['s'] as String?,
      );
    } catch (_) {}
  }

  static Future<void> abrir(
    NavigatorState nav, {
    required String? incidenciaId,
    required String? tipo,
    String? avisoId,
    String? instalacionId,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final db = FirebaseFirestore.instance;

    if (avisoId != null && avisoId.isNotEmpty) {
      db
          .collection('notificaciones')
          .doc(uid)
          .collection('items')
          .doc(avisoId)
          .update({'leido': true})
          .catchError((_) {});
    }
    final rol = Roles.dePerfil(
        (await db.collection('usuarios').doc(uid).get()).data());

    if (tipo == 'instalacion' && instalacionId != null) {
      final modo = switch (rol) {
        Roles.administrador => ModoInstalaciones.admin,
        Roles.enfermera     => ModoInstalaciones.enfermera,
        _                   => ModoInstalaciones.biomedico,
      };
      await nav.push(MaterialPageRoute(
          builder: (_) => DetalleInstalacionScreen(
              instalacionId: instalacionId, modo: modo)));
      return;
    }
    if (incidenciaId == null || incidenciaId.isEmpty) return;

    final doc = await db.collection('incidencias').doc(incidenciaId).get();
    final data = doc.data();
    if (data == null) return;

    final Widget pantalla;
    if (rol == Roles.gerente) {
      // La gerencia solo consulta: nunca la orden de trabajo con acciones.
      pantalla = DetalleIncidenciaGerenteScreen(incidenciaId: incidenciaId);
    } else if (tipo == 'mensaje') {
      pantalla = ChatEnfermeriaScreen(
        incidenciaId: incidenciaId,
        titulo: 'Chat — ${data['equipoNombre'] ?? 'Solicitud'}',
      );
    } else if (data['enfermeraId'] == uid) {
      pantalla = DetalleSolicitudEnfermeraScreen(
          incidencia: Incidencia.fromFirestore(doc));
    } else {
      pantalla = DetalleOrdenScreen(incidenciaId: incidenciaId, data: data);
    }
    await nav.push(MaterialPageRoute(builder: (_) => pantalla));
  }
}
