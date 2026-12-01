import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../config/app_colors.dart';
import '../../widgets/chatbot_avatar.dart';
import '../../config/routes.dart';
import '../../models/user_model.dart';
import '../../services/abrir_aviso.dart';
import '../../services/aviso_service.dart';
import '../../widgets/status_chip.dart';
import '../biomedico/notificaciones_screen.dart';
import 'perfil_screen.dart';

// ═══════════════════════════════════════════════════════════════════════
//  DASHBOARD PRINCIPAL — MÓDULO ENFERMERA
// ═══════════════════════════════════════════════════════════════════════
class DashboardEnfermeraScreen extends StatefulWidget {
  const DashboardEnfermeraScreen({super.key});

  @override
  State<DashboardEnfermeraScreen> createState() =>
      _DashboardEnfermeraScreenState();
}

class _DashboardEnfermeraScreenState extends State<DashboardEnfermeraScreen> {
  int _selectedIndex = 0;
  UserModel? _usuario;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  // Contadores reales de las solicitudes de esta enfermera.
  int _pendientes = 0, _enProceso = 0, _resueltas = 0;
  int _noLeidas = 0;
  final _subs = <StreamSubscription>[];
  // Avisos ya vistos; solo suenan los que llegan con la app abierta.
  final _avisosVistos = <String>{};
  bool _primeraCargaAvisos = true;

  @override
  void initState() {
    super.initState();
    _cargarUsuario();
    AvisoService.iniciar();
    _escuchar();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  void _escuchar() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final db = FirebaseFirestore.instance;
    _subs.addAll([
      db
          .collection('incidencias')
          .where('enfermeraId', isEqualTo: uid)
          .snapshots()
          .listen((s) {
        var p = 0, e = 0, r = 0;
        for (final d in s.docs) {
          switch (d.data()['estado']) {
            case 'Pendiente':
              p++;
            case 'Resuelta' || 'Cerrada' || 'Rechazada':
              r++;
            default:
              e++; // Asignada, En Proceso, En diagnóstico, Esperando repuesto
          }
        }
        if (mounted) {
          setState(() {
            _pendientes = p;
            _enProceso  = e;
            _resueltas  = r;
          });
        }
      }, onError: (_) {}),
      db
          .collection('notificaciones')
          .doc(uid)
          .collection('items')
          .where('leido', isEqualTo: false)
          .snapshots()
          .listen((s) {
        if (mounted) setState(() => _noLeidas = s.size);
        _sonarAvisosNuevos(s);
      }, onError: (_) {}),
    ]);
  }

  /// Notificación del sistema con el tono del celular por cada aviso nuevo
  /// (solicitud aceptada, cambio de estado, mensaje del técnico...).
  void _sonarAvisosNuevos(QuerySnapshot<Map<String, dynamic>> s) {
    if (_primeraCargaAvisos) {
      _primeraCargaAvisos = false;
      _avisosVistos.addAll(s.docs.map((d) => d.id));
      return;
    }
    for (final c in s.docChanges) {
      if (c.type != DocumentChangeType.added ||
          !_avisosVistos.add(c.doc.id)) {
        continue;
      }
      final d = c.doc.data() ?? {};
      AvisoService.mostrar(c.doc.id.hashCode,
          (d['titulo'] ?? 'MedControl').toString(),
          (d['cuerpo'] ?? '').toString(),
          payload: AbrirAviso.payload(
            incidenciaId: d['incidenciaId'] as String?,
            tipo: d['tipo'] as String?,
            avisoId: c.doc.id,
            instalacionId: d['instalacionId'] as String?,
          ));
    }
  }

  Future<void> _cargarUsuario() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(uid)
          .get();
      if (doc.exists && mounted) {
        setState(() => _usuario = UserModel.fromFirestore(doc));
      }
    } catch (_) {}
  }

  List<Widget> get _tabs => [
        _HomeTab(
          onGoToEquipos: () => setState(() => _selectedIndex = 1),
          onVerNotificaciones: () => setState(() => _selectedIndex = 2),
          usuario: _usuario,
          onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
          pendientes: _pendientes,
          enProceso: _enProceso,
          resueltas: _resueltas,
          noLeidas: _noLeidas,
        ),
        const _EquiposTab(),
        const NotificacionesScreen(),
        const PerfilEnfermeraScreen(),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildDrawer(context),
      body: IndexedStack(index: _selectedIndex, children: _tabs),
      // Asistente: botón flotante fijo (como en el panel del biomédico).
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton.extended(
              onPressed: () =>
                  Navigator.pushNamed(context, AppRoutes.enfChatbot),
              backgroundColor: AppColors.accent,
              elevation: 4,
              // Fondo blanco para que la burbuja se vea sobre el verde.
              icon: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                    color: Colors.white, shape: BoxShape.circle),
                child: const ChatbotAvatar(size: 22),
              ),
              label: const Text('ChatBot',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (i) => setState(() => _selectedIndex = i),
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primary.withOpacity(0.12),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppColors.primary),
            label: 'Inicio',
          ),
          const NavigationDestination(
            icon: Icon(Icons.medical_services_outlined),
            selectedIcon:
                Icon(Icons.medical_services, color: AppColors.primary),
            label: 'Equipos',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _noLeidas > 0,
              label: Text(_noLeidas > 9 ? '9+' : '$_noLeidas'),
              child: const Icon(Icons.notifications_outlined),
            ),
            selectedIcon:
                const Icon(Icons.notifications, color: AppColors.primary),
            label: 'Notificaciones',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: AppColors.primary),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }

  // ── Drawer ─────────────────────────────────────────────────────────
  Widget _buildDrawer(BuildContext context) {
    final nombre   = _usuario?.nombre   ?? 'Enfermera';
    final cargo    = _usuario?.cargo    ?? 'Enfermera';
    final hospital = _usuario?.hospital ?? 'Q&Q Medical Ltda.';

    return Drawer(
      child: Column(
        children: [
          // Header del drawer
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primary, AppColors.primaryLight],
              ),
            ),
            accountName: Text(
              nombre,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            accountEmail: Text(cargo),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.white.withOpacity(0.2),
              child: Text(
                nombre.isNotEmpty ? nombre[0].toUpperCase() : 'E',
                style: const TextStyle(
                    fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
            otherAccountsPictures: [
              Tooltip(
                message: hospital,
                child: const CircleAvatar(
                  backgroundColor: Colors.white24,
                  child: Icon(Icons.local_hospital_outlined,
                      color: Colors.white, size: 18),
                ),
              ),
            ],
          ),

          // Opciones desplazables: con muchas opciones o letra grande
          // no empujan "Cerrar sesión" fuera de la pantalla.
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                // Sección: Módulo Enfermera
                _DrawerSection('Módulo Enfermera'),
                _DrawerItem(Icons.home_outlined, 'Panel Principal', () {
                  Navigator.pop(context);
                  setState(() => _selectedIndex = 0);
                }),
                _DrawerItem(Icons.edit_note_outlined, 'Registrar Incidencia', () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, AppRoutes.enfRegistrar);
                }),
                _DrawerItem(Icons.assignment_outlined, 'Mis Solicitudes', () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, AppRoutes.enfSolicitudes);
                }),
                _DrawerItem(Icons.qr_code_scanner_outlined, 'Escanear Equipo', () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, AppRoutes.enfScan);
                }),
                _DrawerItem(Icons.smart_toy_outlined, 'ChatBot Asistente', () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, AppRoutes.enfChatbot);
                }),
                _DrawerItem(Icons.medical_services_outlined, 'Equipos', () {
                  Navigator.pop(context);
                  setState(() => _selectedIndex = 1);
                }),
                _DrawerItem(Icons.notifications_outlined, 'Notificaciones', () {
                  Navigator.pop(context);
                  setState(() => _selectedIndex = 2);
                }),

                _DrawerItem(Icons.home_repair_service_outlined, 'Instalaciones', () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, AppRoutes.enfInstalaciones);
                }),

                const Divider(),

                // Sección: Cuenta
                _DrawerSection('Cuenta'),
                _DrawerItem(Icons.person_outline, 'Mi Perfil', () {
                  Navigator.pop(context);
                  setState(() => _selectedIndex = 3);
                }),
              ],
            ),
          ),

          // Cerrar sesión
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  Navigator.pop(context);
                  await FirebaseAuth.instance.signOut();
                  if (context.mounted) {
                    Navigator.pushNamedAndRemoveUntil(
                        context, AppRoutes.login, (_) => false);
                  }
                },
                icon: const Icon(Icons.logout, color: AppColors.error, size: 18),
                label: const Text('Cerrar sesión',
                    style: TextStyle(color: AppColors.error)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.error),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              'MedControl v1.0',
              style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerSection extends StatelessWidget {
  final String title;
  const _DrawerSection(this.title);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(
          title.toUpperCase(),
          style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppColors.textSecondary,
              letterSpacing: 1),
        ),
      );
}

class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _DrawerItem(this.icon, this.label, this.onTap);

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon, color: AppColors.primary, size: 22),
        title: Text(label,
            style: const TextStyle(
                fontSize: 14, color: AppColors.textPrimary)),
        onTap: onTap,
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      );
}

// ═══════════════════════════════════════════════════════════════════════
//  TAB 0 — INICIO
// ═══════════════════════════════════════════════════════════════════════
class _HomeTab extends StatelessWidget {
  final VoidCallback onGoToEquipos;
  final VoidCallback onVerNotificaciones;
  final VoidCallback onMenuTap;
  final UserModel? usuario;
  final int pendientes, enProceso, resueltas, noLeidas;

  const _HomeTab({
    required this.onGoToEquipos,
    required this.onVerNotificaciones,
    required this.onMenuTap,
    required this.pendientes,
    required this.enProceso,
    required this.resueltas,
    required this.noLeidas,
    this.usuario,
  });

  static const _actions = [
    {
      'icon': Icons.edit_note,
      'label': 'Registrar\nIncidencia',
      'color': 0xFFF59E0B,
      'route': AppRoutes.enfRegistrar,
    },
    {
      'icon': Icons.assignment_outlined,
      'label': 'Mis\nSolicitudes',
      'color': 0xFF3B82F6,
      'route': AppRoutes.enfSolicitudes,
    },
    {
      'icon': Icons.qr_code_scanner,
      'label': 'Escanear\nEquipo',
      'color': 0xFF8B5CF6,
      'route': AppRoutes.enfScan,
    },
    {
      'icon': Icons.bar_chart_rounded,
      'label': 'Mis\nReportes',
      'color': 0xFF10B981,
      'route': AppRoutes.enfReportes,
    },
  ];

  @override
  Widget build(BuildContext context) {
    final nombre = usuario?.nombre ?? FirebaseAuth.instance.currentUser?.displayName ?? 'Enfermera';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _buildHeader(context, nombre)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle('Acceso rápido'),
                  const SizedBox(height: 14),
                  _buildGrid(context),
                  const SizedBox(height: 24),
                  _sectionTitle('Mis estadísticas'),
                  const SizedBox(height: 14),
                  _buildStats(),
                  // Espacio para que el botón flotante no tape el contenido.
                  const SizedBox(height: 88),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Header con gradiente ────────────────────────────────────────────
  Widget _buildHeader(BuildContext context, String nombre) {
    final cargo    = usuario?.cargo    ?? 'Enfermera';
    final hospital = usuario?.hospital ?? 'Q&Q Medical Ltda.';
    final inicial  = nombre.isNotEmpty ? nombre[0].toUpperCase() : 'E';

    return Container(
      padding: EdgeInsets.fromLTRB(
          20, MediaQuery.of(context).padding.top + 12, 20, 28),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryLight],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: Row(
        children: [
          // Botón de menú (hamburguesa → Drawer)
          GestureDetector(
            onTap: onMenuTap,
            child: Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.4)),
              ),
              child: usuario?.photoUrl.isNotEmpty == true
                  ? ClipOval(
                      child: Image.network(usuario!.photoUrl,
                          fit: BoxFit.cover))
                  : Center(
                      child: Text(
                        inicial,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hola, $nombre',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$cargo · $hospital',
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined,
                    color: Colors.white, size: 26),
                tooltip: 'Notificaciones',
                onPressed: onVerNotificaciones,
              ),
              if (noLeidas > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    constraints:
                        const BoxConstraints(minWidth: 18, minHeight: 18),
                    decoration: BoxDecoration(
                      color: AppColors.error,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: Text(noLeidas > 9 ? '9+' : '$noLeidas',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Grid de acciones rápidas ────────────────────────────────────────
  Widget _buildGrid(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.35,
      ),
      itemCount: _actions.length,
      itemBuilder: (context, i) {
        final a = _actions[i];
        final color = Color(a['color'] as int);
        return _ActionCard(
          icon: a['icon'] as IconData,
          label: a['label'] as String,
          color: color,
          onTap: () {
            final route = a['route'] as String?;
            if (route != null) {
              Navigator.pushNamed(context, route);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                      '${(a['label'] as String).replaceAll('\n', ' ')} — próximamente disponible'),
                  backgroundColor: AppColors.primary,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              );
            }
          },
        );
      },
    );
  }

  // ── Estadísticas ────────────────────────────────────────────────────
  Widget _buildStats() {
    return Row(
      children: [
        Expanded(
            child: _StatTile('$pendientes', 'Pendientes', AppColors.pending)),
        const SizedBox(width: 10),
        Expanded(
            child: _StatTile('$enProceso', 'En Proceso', AppColors.inProcess)),
        const SizedBox(width: 10),
        Expanded(
            child: _StatTile('$resueltas', 'Resueltas', AppColors.resolved)),
      ],
    );
  }

  Widget _sectionTitle(String t) => Text(
        t,
        style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary),
      );
}

// ─── Tarjeta de acción rápida ─────────────────────────────────────────
class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionCard(
      {required this.icon,
      required this.label,
      required this.color,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 10,
                offset: const Offset(0, 3))
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                  color: color.withOpacity(0.12), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: AppColors.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Tile de estadística ──────────────────────────────────────────────
class _StatTile extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _StatTile(this.value, this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  color: color,
                  fontSize: 28,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 11)),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  TAB 1 — EQUIPOS
// ═══════════════════════════════════════════════════════════════════════
class _EquiposTab extends StatefulWidget {
  const _EquiposTab();

  @override
  State<_EquiposTab> createState() => _EquiposTabState();
}

class _EquiposTabState extends State<_EquiposTab> {
  final _search = TextEditingController();
  String _query = '';

  // Equipos registrados por el administrador (colección `equipos`).
  final _stream = FirebaseFirestore.instance
      .collection('equipos')
      .orderBy('nombre')
      .snapshots();

  List<Map<String, String>> _filtrar(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final q = _query.toLowerCase();
    return docs
        .map((d) => {
              'nombre': (d.data()['nombre'] ?? 'Equipo').toString(),
              'area':   (d.data()['area'] ?? '—').toString(),
              'estado': (d.data()['estado'] ?? 'Operativo').toString(),
            })
        .where((e) =>
            q.isEmpty ||
            e['nombre']!.toLowerCase().contains(q) ||
            e['area']!.toLowerCase().contains(q))
        .toList();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Equipos Médicos'),
        automaticallyImplyLeading: false,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Buscar equipo o área...',
                prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        })
                    : null,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) {
                  return const Center(
                      child: Text('No se pudieron cargar los equipos',
                          style: TextStyle(color: AppColors.textSecondary)));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final items = _filtrar(snap.data!.docs);
                if (items.isEmpty) {
                  return Center(
                      child: Text(
                          _query.isEmpty
                              ? 'No hay equipos registrados'
                              : 'Sin resultados para "$_query"',
                          style: const TextStyle(
                              color: AppColors.textSecondary)));
                }
                return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final e = items[i];
                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 8,
                          offset: const Offset(0, 2))
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.medical_services,
                            color: AppColors.primary),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e['nombre']!,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 14)),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                const Icon(Icons.location_on_outlined,
                                    size: 12,
                                    color: AppColors.textSecondary),
                                const SizedBox(width: 3),
                                Text(e['area']!,
                                    style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      StatusChip(estado: e['estado']!, small: true),
                    ],
                  ),
                );
              },
            );
              },
            ),
          ),
        ],
      ),
    );
  }
}
