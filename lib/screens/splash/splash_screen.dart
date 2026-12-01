import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../config/app_colors.dart';
import '../../config/roles.dart';
import '../../config/routes.dart';
import '../../services/borrador_incidencia.dart';

// ═══════════════════════════════════════════════════════════════════════
//  SPLASH SCREEN — MEDCONTROL
// ═══════════════════════════════════════════════════════════════════════
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

// Debe verse igual que el arranque nativo (android/app/src/main/res/
// values-v31/styles.xml e ios/Runner/Base.lproj/LaunchScreen.storyboard):
// mismo fondo y la moneda de 160 dp centrada, para que no haya una segunda
// pantalla distinta mientras se revisa la sesión.
class _SplashScreenState extends State<SplashScreen> {
  static const _logo = AssetImage('assets/images/logo1.png');
  bool _iniciado = false;

  @override
  void initState() {
    super.initState();
    // El arranque nativo sigue visible hasta que el logo esté decodificado:
    // así la transición no muestra un cuadro sin imagen.
    WidgetsBinding.instance.deferFirstFrame();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_iniciado) return;
    _iniciado = true;
    precacheImage(_logo, context).whenComplete(() {
      WidgetsBinding.instance.allowFirstFrame();
      _checkAuth();
    });
  }

  // ── Verificar sesión activa y redirigir por rol ─────────────────────
  // Sin espera fija: se entra en cuanto se conoce la sesión.
  Future<void> _checkAuth() async {
    if (!mounted) return;

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      Navigator.pushReplacementNamed(context, AppRoutes.login);
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(user.uid)
          .get();

      if (!mounted) return;

      if (!Roles.perfilActivo(doc.data())) {
        await FirebaseAuth.instance.signOut();
        if (mounted) Navigator.pushReplacementNamed(context, AppRoutes.login);
        return;
      }

      final rol = Roles.dePerfil(doc.data());

      // Si Android cerró la app mientras la enfermera tomaba una foto,
      // se vuelve al formulario de incidencia que estaba llenando.
      final hayBorrador = rol == Roles.enfermera &&
          await BorradorIncidencia.existe(user.uid);
      if (!mounted) return;

      final nav = Navigator.of(context);
      nav.pushReplacementNamed(Roles.dashboardRoute(rol));
      if (hayBorrador) {
        nav.pushNamed(AppRoutes.enfRegistrar,
            arguments: {'restaurarBorrador': true});
      }
    } catch (_) {
      if (mounted) {
        Navigator.pushReplacementNamed(context, AppRoutes.login);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.logoFondo,
      body: Center(
        child: Image(
          image: _logo,
          width: 160,
          height: 160,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}
