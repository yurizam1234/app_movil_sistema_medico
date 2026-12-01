# MedControl — Flutter App

Sistema de Gestión de Equipos Médicos. App Flutter multiplataforma con Firebase.

## Stack
- **Flutter** SDK ^3.10.7 — Material Design
- **Firebase Auth** ^5.6.2 — autenticación por email/password
- **Cloud Firestore** ^5.6.11 — base de datos
- **firebase_core** ^3.15.2
- **firebase_storage** ^12.4.6 — fotos de incidencias, mantenimientos y chats
- **image_picker**, **mobile_scanner**, **qr_flutter** — fotos y códigos QR de equipos

## Estructura del proyecto

```
lib/
├── main.dart                  # Entry point — Firebase.initializeApp + MaterialApp (initialRoute: splash)
├── firebase_options.dart      # Generado por FlutterFire CLI
├── config/
│   ├── routes.dart            # AppRoutes — todas las rutas nombradas
│   ├── roles.dart             # Roles — constantes, normalización y dashboard por rol
│   ├── app_theme.dart         # AppTheme.lightTheme
│   ├── colors.dart / app_colors.dart
│   └── theme.dart
├── models/                    # user, user_model, equipo, incidencia, mantenimiento,
│                              #   repuesto, orden_servicio, evento, area
├── screens/
│   ├── splash/                # SplashScreen — revisa sesión y enruta por rol
│   ├── login/                 # LoginScreen, RegisterScreen (registro público = enfermera)
│   ├── admin/                 # Dashboard + Gestión de usuarios/hospitales/áreas/equipos,
│   │                          #   Reportes, Notificaciones
│   ├── biomedico/             # Dashboard + Solicitudes, Asignaciones, DetalleOrden,
│   │                          #   RegistroMantenimiento, HistorialEquipo, Repuestos,
│   │                          #   Reportes, Notificaciones, Chats, ChatBot, Perfil
│   ├── enfermera/             # Dashboard + RegistrarIncidencia, Solicitudes (Firestore),
│   │                          #   DetalleSolicitud, Scan, ChatBot, Historial, Perfil
│   ├── gerente/               # Dashboard + EquiposCriticos, PersonalTecnico
│   ├── development/           # DevelopmentScreen — menú dev (solo builds no release)
│   ├── home/ inventario/ ordenes/ incidencias/ agenda/ recorrido/   # módulos globales
└── widgets/                   # custom_textfield, custom_button, info_card, status_chip,
                               #   photo_gallery, action_button
```

## Roles de usuario
| Rol (`usuarios/{uid}.rol`) | Dashboard | Ruta |
|-----|-----------|------|
| `administrador` | DashboardAdminScreen | `/dashboard-admin` |
| `biomedico` | DashboardBiomedicoScreen | `/dashboard-biomedico` |
| `enfermera` | DashboardEnfermeraScreen | `/dashboard-enfermera` |
| `gerente` | DashboardGerenteScreen | `/dashboard-gerente` |

- Login y splash leen `usuarios/{uid}` y enrutan con `Roles.dashboardRoute`. Solo se usa el campo `rol`; `cargo` es texto libre y **no** otorga permisos.
- Sin perfil o con `estado: 'inactivo'` → se cierra la sesión.
- El registro público siempre crea `rol: 'enfermera'`. Los demás roles los asigna un administrador en `GestionUsuariosScreen`, que crea la cuenta de Auth (instancia secundaria de Firebase) y guarda el perfil con el UID como ID.
- Los permisos reales los imponen `firestore.rules` y `storage.rules` (versionados, `firebase deploy --only firestore:rules,storage`). Si agregas una colección o una escritura nueva, actualiza las reglas.

## Rutas nombradas (AppRoutes)
```dart
'/splash'              → SplashScreen          ← initialRoute
'/'                    → LoginScreen
'/register'            → RegisterScreen
'/dashboard-*'         → un dashboard por rol (admin, biomedico, enfermera, gerente)
'/admin/*'             → usuarios, hospitales, areas, equipos, reportes, notificaciones
'/enfermera/*'         → chatbot, registrar, solicitudes, perfil, scan
'/biomedico/*'         → solicitudes, mis-asignaciones, inventario, reportes,
                         notificaciones, chat, chatbot, perfil
'/home', '/inventario', '/ordenes', '/recorrido', '/agenda', '/incidencia', '/solicitudes'
'/development'         → DevelopmentScreen (solo si !kReleaseMode)
```

Pantallas que necesitan una incidencia o equipo concreto (`RegistroMantenimientoScreen`, `HistorialEquipoScreen`) **no** tienen ruta nombrada: se abren con `MaterialPageRoute` desde `DetalleOrdenScreen`, o con `HistorialEquipoScreen.seleccionarYAbrir(context)` cuando no hay equipo en contexto.

## Assets
```
assets/images/
├── hospital_banner.avif
├── logo_medcontrol.jpg
├── medico.webp
└── equipos.jpg
```

## Colores principales
- Azul primario: `Color(0xFF0D2D6C)`
- Fondo claro: `Color(0xFFF5F7FA)`
- Teal (enfermera): `Colors.teal`

## Convenciones de código
- Widgets `StatelessWidget` por defecto; `StatefulWidget` solo cuando hay estado local
- Navegación por rutas nombradas (`pushNamed`) para pantallas globales; `MaterialPageRoute` para sub-pantallas de un módulo
- Modelos tienen `fromJson` factory; los que se escriben en Firestore también tienen `toJson`
- Color primario definido en `config/app_colors.dart` (usar constantes, no literales hex directos)

## Slash Commands personalizados (Skills)

| Comando | Descripción |
|---------|-------------|
| `/flutter-design` | Analiza la pantalla abierta y aplica Material Design 3 + UX médico |
| `/ui-review` | Revisión estructurada con checklist y puntuación /10 por categoría |
| `/ux-patterns` | Patrones UX listos para MedControl (formularios, listas, navegación multi-rol) |
| `/redesign` | Rediseño completo de una pantalla con MD3 y ThemeData correcto |

Definidos en `.claude/commands/`.

## Comandos Flutter
```bash
flutter run                        # correr en dispositivo/emulador
flutter run -d chrome              # correr en web
flutter pub get                    # instalar dependencias
flutter build apk                  # compilar Android
flutterfire configure              # reconfigurar Firebase
```

## Pruebas
```bash
flutter test      # test/roles_test.dart, incidencia_test.dart, screens_test.dart
flutter analyze
```
Las pruebas no inicializan Firebase: prueba lógica pura (`Roles`, `Incidencia.fromMap`) o pantallas que no usan Firebase al construirse.

## Pendientes conocidos
- Eliminar un usuario desde Gestión de Usuarios borra solo su perfil; la cuenta de Firebase Auth se elimina desde la consola (o con una Cloud Function con Admin SDK).
- Varios dashboards y reportes aún tienen datos de respaldo hardcodeados cuando Firestore falla (p. ej. `ReportesAdminScreen`, `ReportesScreen`).
- `lib/screens/incidencias/` y `lib/screens/enfermera/` duplican registro/solicitudes; el flujo real de enfermería es el de `enfermera/`.
