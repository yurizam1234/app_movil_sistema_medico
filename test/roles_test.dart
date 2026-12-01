import 'package:flutter_test/flutter_test.dart';
import 'package:proyect/config/roles.dart';
import 'package:proyect/config/routes.dart';

void main() {
  group('Roles.normalizar', () {
    test('reconoce valores antiguos y con tilde', () {
      expect(Roles.normalizar('Administrador'), Roles.administrador);
      expect(Roles.normalizar('Biomédico'), Roles.biomedico);
      expect(Roles.normalizar('biomedico'), Roles.biomedico);
      expect(Roles.normalizar('Gerente'), Roles.gerente);
      expect(Roles.normalizar('enfermera'), Roles.enfermera);
    });

    test('valores vacíos o desconocidos caen en el rol de menor privilegio', () {
      expect(Roles.normalizar(null), Roles.enfermera);
      expect(Roles.normalizar(''), Roles.enfermera);
      expect(Roles.normalizar('superusuario'), Roles.enfermera);
    });
  });

  group('Roles.dePerfil', () {
    test('usa solo el campo rol, nunca cargo', () {
      // `cargo` es texto libre editable desde el perfil; no debe dar permisos.
      expect(Roles.dePerfil({'cargo': 'Administrador'}), Roles.enfermera);
      expect(
        Roles.dePerfil({'rol': 'biomedico', 'cargo': 'Administrador'}),
        Roles.biomedico,
      );
    });
  });

  group('Roles.perfilActivo', () {
    test('requiere perfil existente y no desactivado', () {
      expect(Roles.perfilActivo(null), isFalse);
      expect(Roles.perfilActivo({'rol': 'enfermera'}), isTrue);
      expect(Roles.perfilActivo({'estado': 'activo'}), isTrue);
      expect(Roles.perfilActivo({'estado': 'inactivo'}), isFalse);
      expect(Roles.perfilActivo({'activo': false}), isFalse);
    });
  });

  test('cada rol tiene un dashboard registrado', () {
    final routes = AppRoutes.routes;
    expect(Roles.dashboardRoute(Roles.administrador), AppRoutes.dashboardAdmin);
    expect(Roles.dashboardRoute(Roles.biomedico), AppRoutes.dashboardBiomedico);
    expect(Roles.dashboardRoute(Roles.enfermera), AppRoutes.dashboardEnfermera);
    expect(Roles.dashboardRoute(Roles.gerente), AppRoutes.dashboardGerente);
    for (final rol in Roles.todos) {
      expect(routes.containsKey(Roles.dashboardRoute(rol)), isTrue, reason: rol);
    }
  });

  test('el registro público crea cuentas de enfermería', () {
    expect(Roles.porDefecto, Roles.enfermera);
  });

  test('no hay rutas de mantenimiento/historial sin equipo', () {
    final routes = AppRoutes.routes.keys;
    expect(routes, isNot(contains('/biomedico/mantenimiento')));
    expect(routes, isNot(contains('/biomedico/historial')));
  });
}
