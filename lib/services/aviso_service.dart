import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'abrir_aviso.dart';

/// Muestra notificaciones del sistema con el tono predeterminado del
/// celular. Solo funciona mientras la app está abierta o en segundo plano:
/// los avisos con la app cerrada necesitan push (FCM) y un servidor.
///
/// Al tocar una notificación se abre el chat o la solicitud a la que se
/// refiere (ver [AbrirAviso]).
class AvisoService {
  AvisoService._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _listo = false;

  static const _detalles = NotificationDetails(
    android: AndroidNotificationDetails(
      'solicitudes',
      'Solicitudes y mensajes',
      channelDescription:
          'Solicitudes nuevas, cambios de estado y mensajes del chat',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true, // sin `sound`: usa el tono predeterminado del celular
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentSound: true, // tono predeterminado del iPhone
    ),
  );

  static bool get _soportado =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Inicializa el plugin, pide permiso de notificaciones y, si la app se
  /// abrió tocando una notificación, abre lo que corresponde.
  static Future<void> iniciar() async {
    if (_listo || !_soportado) return;
    await _plugin.initialize(
      const InitializationSettings(
        // Silueta blanca para la barra de estado (drawable-*/ic_notificacion).
        android: AndroidInitializationSettings('ic_notificacion'),
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: (r) =>
          AbrirAviso.desdePayload(r.payload),
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    _listo = true;

    final inicio = await _plugin.getNotificationAppLaunchDetails();
    if (inicio?.didNotificationLaunchApp ?? false) {
      AbrirAviso.desdePayload(inicio!.notificationResponse?.payload);
    }
  }

  /// [payload] se arma con [AbrirAviso.payload].
  static Future<void> mostrar(int id, String titulo, String cuerpo,
      {String? payload}) async {
    if (!_listo) return;
    await _plugin.show(id, titulo, cuerpo, _detalles, payload: payload);
  }
}
