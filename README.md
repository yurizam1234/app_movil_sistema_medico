# MedControl

Sistema de gestión de equipos médicos para hospitales. App Flutter multiplataforma con Firebase (Auth, Cloud Firestore y Storage).

El personal de enfermería reporta incidencias sobre equipos, los técnicos biomédicos las atienden y registran mantenimientos, los administradores gestionan usuarios y catálogos, y la gerencia consulta indicadores.

## Requisitos

- Flutter SDK compatible con Dart `^3.10.7`
- [Firebase CLI](https://firebase.google.com/docs/cli) y [FlutterFire CLI](https://firebase.google.com/docs/flutter/setup) para configurar y desplegar reglas
- Un proyecto de Firebase con **Authentication (email/contraseña)**, **Cloud Firestore** y **Storage** habilitados

## Puesta en marcha

```bash
flutter pub get
flutterfire configure          # solo si cambias de proyecto de Firebase
flutter run                    # dispositivo/emulador
flutter run -d chrome          # web
```

La app arranca en `SplashScreen`, que comprueba si hay una sesión activa y redirige al dashboard del rol del usuario.

## Roles

| Rol (`usuarios/{uid}.rol`) | Dashboard | Qué hace |
|---|---|---|
| `enfermera` | `/dashboard-enfermera` | Registra incidencias y consulta sus solicitudes |
| `biomedico` | `/dashboard-biomedico` | Atiende incidencias, registra mantenimientos y repuestos |
| `administrador` | `/dashboard-admin` | Gestiona usuarios, hospitales, áreas y equipos |
| `gerente` | `/dashboard-gerente` | Consulta indicadores, equipos críticos y personal técnico |

- El **registro público** crea siempre cuentas con rol `enfermera`.
- Los demás roles solo los asigna un administrador desde **Gestión de Usuarios**. Al crear un usuario ahí se crea la cuenta en Firebase Auth y se envía al usuario un correo para que defina su contraseña.
- Un usuario sin perfil en `usuarios/{uid}`, o con `estado: 'inactivo'`, no puede entrar.

### Primer administrador

Como nadie puede asignarse un rol a sí mismo desde la app, el primer administrador se crea a mano:

1. Registra una cuenta normal desde la app.
2. En la consola de Firebase → Firestore, abre `usuarios/{uid}` de esa cuenta y cambia `rol` a `administrador`.

## Reglas de seguridad

Las reglas están versionadas en el repositorio y registradas en `firebase.json`:

- `firestore.rules`: permisos por rol para cada colección.
- `storage.rules`: subida de imágenes (máx. 10 MB) para incidencias, mantenimientos y chats.

```bash
firebase deploy --only firestore:rules,storage
```

Vuelve a desplegarlas cada vez que cambien. Lo que esté desplegado en la consola y no esté en estos archivos se sobrescribe al desplegar.

## Colecciones de Firestore

| Colección | Contenido |
|---|---|
| `usuarios/{uid}` | Perfil y rol; el ID es el UID de Firebase Auth |
| `incidencias` | Reportes de enfermería (`enfermeraId`, `tecnicoId`, `estado`, …) |
| `chats/{incidenciaId}/mensajes` | Chat entre enfermería y biomédico por incidencia |
| `mantenimientos` | Registros de mantenimiento por equipo |
| `equipos`, `repuestos`, `hospitales`, `areas` | Catálogos |
| `notificaciones/{uid}/items` | Notificaciones por usuario |

## Pruebas

```bash
flutter test
flutter analyze
```

Las pruebas cubren la lógica de roles, el mapeo de incidencias desde Firestore y las pantallas que no dependen de Firebase al construirse.

## Estructura

```
lib/
├── main.dart            # Firebase.initializeApp + MaterialApp (initialRoute: splash)
├── config/              # rutas, roles, tema y colores
├── models/              # modelos con fromJson/fromFirestore
├── screens/             # una carpeta por módulo/rol
└── widgets/             # componentes reutilizables
```
