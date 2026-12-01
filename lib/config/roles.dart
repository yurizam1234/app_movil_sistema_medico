import 'routes.dart';

// ═══════════════════════════════════════════════════════════════════════
//  ROLES DE USUARIO
//  El rol vive en `usuarios/{uid}.rol`. Solo un administrador puede
//  asignarlo o cambiarlo (ver firestore.rules); el registro público
//  siempre crea cuentas con [Roles.enfermera].
// ═══════════════════════════════════════════════════════════════════════
class Roles {
  static const administrador = 'administrador';
  static const biomedico     = 'biomedico';
  static const enfermera     = 'enfermera';
  static const gerente       = 'gerente';

  /// Rol asignado a toda cuenta creada desde el registro público.
  static const porDefecto = enfermera;

  static const todos = [administrador, biomedico, enfermera, gerente];

  static const labels = {
    administrador: 'Administrador',
    biomedico:     'Biomédico',
    enfermera:     'Enfermera',
    gerente:       'Gerente',
  };

  static String label(String rol) => labels[normalizar(rol)] ?? 'Enfermera';

  /// Normaliza valores antiguos ("Biomédico", "Administrador", etc.).
  static String normalizar(String? rol) {
    final r = (rol ?? '').toLowerCase().trim();
    if (r.contains('admin'))                              return administrador;
    if (r.contains('biomedico') || r.contains('biomédico')) return biomedico;
    if (r.contains('gerente'))                            return gerente;
    return enfermera;
  }

  /// Lee el rol de un perfil de Firestore. Solo se usa el campo `rol`:
  /// `cargo` es texto libre editable por el usuario y no otorga permisos.
  static String dePerfil(Map<String, dynamic>? data) =>
      normalizar(data?['rol'] as String?);

  /// Un perfil habilita el acceso si existe y no fue desactivado por un
  /// administrador (`estado: 'inactivo'` o `activo: false`).
  static bool perfilActivo(Map<String, dynamic>? data) =>
      data != null && data['estado'] != 'inactivo' && data['activo'] != false;

  static String dashboardRoute(String rol) {
    switch (normalizar(rol)) {
      case administrador: return AppRoutes.dashboardAdmin;
      case biomedico:     return AppRoutes.dashboardBiomedico;
      case gerente:       return AppRoutes.dashboardGerente;
      default:            return AppRoutes.dashboardEnfermera;
    }
  }
}
