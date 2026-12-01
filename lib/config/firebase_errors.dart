import 'package:firebase_core/firebase_core.dart';

/// Traduce los errores de Firebase más comunes a un mensaje para el usuario.
String mensajeErrorFirebase(Object e) {
  if (e is FirebaseException) {
    switch (e.code) {
      // Storage responde así cuando el bucket del proyecto no está creado.
      case 'object-not-found':
      case 'bucket-not-found':
      case 'project-not-found':
        return 'No se pudo subir la foto: el almacenamiento de imágenes '
            'no está activado en Firebase. Avisa al administrador.';
      case 'unauthorized':
      case 'permission-denied':
        return 'No tienes permiso para realizar esta acción.';
      case 'unavailable':
      case 'retry-limit-exceeded':
        return 'Sin conexión con el servidor. Inténtalo de nuevo.';
    }
    return e.message ?? 'Error inesperado (${e.code}).';
  }
  return 'Error inesperado: $e';
}
