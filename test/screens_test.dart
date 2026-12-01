import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proyect/screens/development/development_screen.dart';
import 'package:proyect/screens/login/register_screen.dart';

// Estas pantallas no tocan Firebase al construirse, así que se pueden
// probar sin inicializar Firebase.
void main() {
  // Tamaño de un teléfono típico (las pantallas están diseñadas en vertical).
  void usarTamanoTelefono(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('el registro público no permite elegir rol', (tester) async {
    usarTamanoTelefono(tester);
    await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));

    expect(find.text('Crear cuenta'), findsWidgets);
    expect(find.text('Administrador'), findsNothing);
    expect(find.text('Biomédico'), findsNothing);
    expect(find.textContaining('perfil de Enfermería'), findsOneWidget);
  });

  testWidgets('el menú de desarrollo muestra los cuatro módulos', (tester) async {
    usarTamanoTelefono(tester);
    await tester.pumpWidget(const MaterialApp(home: DevelopmentScreen()));

    for (final modulo in ['Administrador', 'Biomédico', 'Enfermera', 'Gerente']) {
      expect(find.text(modulo), findsOneWidget, reason: modulo);
    }
  });
}
