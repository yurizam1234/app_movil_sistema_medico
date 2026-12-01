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
import 'historial_equipo_screen.dart';
import 'mis_asignaciones_screen.dart';

// ═══════════════════════════════════════════════════════════════════════
//  DASHBOARD BIOMÉDICO — Con BottomNavigationBar
// ═══════════════════════════════════════════════════════════════════════
class DashboardBiomedicoScreen extends StatefulWidget {
  const DashboardBiomedicoScreen({super.key});

  @override
  State<DashboardBiomedicoScreen> createState() =>
      _DashboardBiomedicoScreenState();
}

class _DashboardBiomedicoScreenState extends State<DashboardBiomedicoScreen> {
  int _tab = 0;
  UserModel? _usuario;
  int _nuevas       = 0; // Pendientes sin técnico asignado
  int _activas      = 0; // Asignadas a mí y aún no resueltas
  int _resueltas    = 0;
  int _totalEquipos = 0;
  int _noLeidas     = 0;
  String? _error;
  final _subs = <StreamSubscription>[];
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  // Solicitudes nuevas ya vistas; solo suenan las que llegan después.
  final _avisadas = <String>{};
  bool _primeraCarga = true;
  bool _primeraCargaNotif = true;

  // Mismos estados que la pestaña "Activas" de Mis Asignaciones.
  static const _estadosActivos = [
    'Asignada', 'En Proceso', 'En diagnóstico', 'Esperando repuesto',
  ];

  @override
  void initState() {
    super.initState();
    AvisoService.iniciar();
    _escuchar();
    _cargarDatos();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  void _mostrarError(Object _) {
    if (!mounted) return;
    setState(() => _error =
        'No se pudieron cargar los datos. Revisa tu conexión.');
  }

  // ── Contadores en tiempo real ───────────────────────────────────────
  void _escuchar() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    final uid = _uid;
    if (uid == null) return;
    final db = FirebaseFirestore.instance;

    _subs.addAll([
      db
          .collection('incidencias')
          .where('estado', isEqualTo: 'Pendiente')
          .where('tecnicoId', isNull: true)
          .snapshots()
          .listen((s) {
        if (mounted) setState(() => _nuevas = s.size);
        _avisarNuevas(s);
      }, onError: _mostrarError),
      db
          .collection('incidencias')
          .where('tecnicoId', isEqualTo: uid)
          .where('estado', whereIn: _estadosActivos)
          .snapshots()
          .listen((s) {
        if (mounted) setState(() => _activas = s.size);
        // Si una activa pasó a resuelta, el total de resueltas cambió.
        _contarResueltas();
      }, onError: _mostrarError),
      db
          .collection('notificaciones')
          .doc(uid)
          .collection('items')
          .where('leido', isEqualTo: false)
          .snapshots()
          .listen((s) {
        if (mounted) setState(() => _noLeidas = s.size);
        _avisarNotificaciones(s);
      }, onError: _mostrarError),
    ]);
  }

  /// Suena por los avisos nuevos (mensajes de enfermería, etc.). Los de
  /// tipo 'asignacion' ya sonaron por [_avisarNuevas].
  void _avisarNotificaciones(QuerySnapshot<Map<String, dynamic>> s) {
    if (_primeraCargaNotif) {
      _primeraCargaNotif = false;
      _avisadas.addAll(s.docs.map((d) => d.id));
      return;
    }
    for (final c in s.docChanges) {
      final d = c.doc.data() ?? {};
      if (c.type != DocumentChangeType.added ||
          d['tipo'] == 'asignacion' ||
          !_avisadas.add(c.doc.id)) {
        continue;
      }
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

  /// Suena una notificación por cada solicitud nueva que llega mientras la
  /// app está abierta. Las que ya existían al entrar no suenan.
  void _avisarNuevas(QuerySnapshot<Map<String, dynamic>> s) {
    if (_primeraCarga) {
      _primeraCarga = false;
      _avisadas.addAll(s.docs.map((d) => d.id));
      return;
    }
    for (final c in s.docChanges) {
      if (c.type != DocumentChangeType.added || !_avisadas.add(c.doc.id)) {
        continue;
      }
      final d      = c.doc.data() ?? {};
      final equipo = (d['equipoNombre'] ?? 'Equipo').toString();
      final tipo   = (d['tipo'] ?? '').toString();
      final area   = (d['equipoArea'] ?? '').toString();
      AvisoService.mostrar(
        c.doc.id.hashCode,
        'Nueva solicitud: $equipo',
        [tipo, area].where((t) => t.isNotEmpty).join(' — '),
        payload: AbrirAviso.payload(
            incidenciaId: c.doc.id, tipo: 'asignacion'),
      );
    }
  }

  Future<void> _contarResueltas() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final r = await FirebaseFirestore.instance
          .collection('incidencias')
          .where('tecnicoId', isEqualTo: uid)
          .where('estado', whereIn: ['Resuelta', 'Cerrada'])
          .count()
          .get();
      if (mounted) setState(() => _resueltas = r.count ?? 0);
    } catch (e) {
      _mostrarError(e);
    }
  }

  // ── Perfil y totales (se recargan al deslizar hacia abajo) ──────────
  Future<void> _cargarDatos() async {
    final uid = _uid;
    if (uid == null) return;
    final db = FirebaseFirestore.instance;
    try {
      final userFut    = db.collection('usuarios').doc(uid).get();
      final equiposFut = db.collection('equipos').count().get();
      final resFut     = _contarResueltas();
      final userDoc = await userFut;
      final equipos = await equiposFut;
      await resFut;
      if (!mounted) return;
      setState(() {
        if (userDoc.exists) _usuario = UserModel.fromFirestore(userDoc);
        _totalEquipos = equipos.count ?? 0;
      });
    } catch (e) {
      _mostrarError(e);
    }
  }

  Future<void> _recargar() async {
    setState(() => _error = null);
    _escuchar();
    await _cargarDatos();
  }

  Future<void> _cerrarSesion(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Seguro que quieres cerrar sesión?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cerrar sesión',
                  style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (ok != true) return;
    await FirebaseAuth.instance.signOut();
    if (context.mounted) {
      Navigator.pushNamedAndRemoveUntil(
          context, AppRoutes.login, (_) => false);
    }
  }

  // ── Bottom nav ──────────────────────────────────────────────────────
  void _onTabTap(int i) {
    if (i == 0) { setState(() => _tab = 0); return; }
    if (i == 1) { setState(() => _tab = 1); return; }
    if (i == 2) {
      Navigator.pushNamed(context, AppRoutes.bioNotificaciones);
      return;
    }
    if (i == 3) {
      Navigator.pushNamed(context, AppRoutes.bioPerfil);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final nombre   = _usuario?.nombre   ?? 'Biomédico';
    final cargo    = _usuario?.cargo    ?? 'Especialista Biomédico';
    final hospital = _usuario?.hospital ?? 'Q&Q Medical Ltda.';
    final inicial  = nombre.isNotEmpty ? nombre[0].toUpperCase() : 'B';

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: _buildDrawer(context),
      body: IndexedStack(
        index: _tab,
        children: [
          // ── Tab 0: Inicio ──
          _InicioTab(
            usuario:      _usuario,
            nombre:       nombre,
            cargo:        cargo,
            hospital:     hospital,
            inicial:      inicial,
            nuevas:       _nuevas,
            activas:      _activas,
            resueltas:    _resueltas,
            totalEquipos: _totalEquipos,
            error:        _error,
            scaffoldKey:  _scaffoldKey,
            onRefresh:    _recargar,
          ),
          // ── Tab 1: Equipos ──
          _EquiposTab(),
        ],
      ),
      // ── Bottom Navigation Bar ────────────────────────────────────────
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab > 1 ? 0 : _tab,
        onTap: _onTabTap,
        type: BottomNavigationBarType.fixed,
        selectedItemColor:   AppColors.primary,
        unselectedItemColor: AppColors.textSecondary,
        selectedLabelStyle:  const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
        unselectedLabelStyle:const TextStyle(fontSize: 11),
        elevation: 12,
        backgroundColor: Colors.white,
        items: [
          const BottomNavigationBarItem(
            icon:       Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home_rounded),
            label:      'Inicio',
          ),
          const BottomNavigationBarItem(
            icon:       Icon(Icons.medical_services_outlined),
            activeIcon: Icon(Icons.medical_services_rounded),
            label:      'Equipos',
          ),
          BottomNavigationBarItem(
            icon: Badge(
              isLabelVisible: _noLeidas > 0,
              label: Text(_noLeidas > 9 ? '9+' : '$_noLeidas'),
              backgroundColor: AppColors.error,
              child: const Icon(Icons.notifications_outlined),
            ),
            activeIcon: const Icon(Icons.notifications_rounded),
            label:      'Notificaciones',
          ),
          const BottomNavigationBarItem(
            icon:       Icon(Icons.person_outline_rounded),
            activeIcon: Icon(Icons.person_rounded),
            label:      'Perfil',
          ),
        ],
      ),
      // ── FAB Chatbot ─────────────────────────────────────────────────
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              onPressed: () =>
                  Navigator.pushNamed(context, AppRoutes.bioChatbot),
              backgroundColor: AppColors.primary,
              elevation: 4,
              icon: const ChatbotAvatar(size: 26),
              label: const Text('ChatBot',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            )
          : null,
    );
  }

  // ── Drawer ─────────────────────────────────────────────────────────
  Widget _buildDrawer(BuildContext context) {
    final nombre  = _usuario?.nombre ?? 'Biomédico';
    final cargo   = _usuario?.cargo  ?? 'Especialista';
    final inicial = nombre.isNotEmpty ? nombre[0].toUpperCase() : 'B';

    return Drawer(
      child: Column(
        children: [
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryLight]),
            ),
            accountName: Text(nombre,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            accountEmail: Text(cargo),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              child: _FotoOInicial(
                photoUrl: _usuario?.photoUrl ?? '',
                inicial: inicial,
                fontSize: 28,
              ),
            ),
          ),
          // Opciones desplazables: con muchas opciones o letra grande
          // no empujan "Cerrar sesión" fuera de la pantalla.
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _DItem(Icons.inbox_outlined,        'Solicitudes',       AppRoutes.bioSolicitudes,    context),
                _DItem(Icons.assignment_outlined,   'Mis Asignaciones',  AppRoutes.bioAsignaciones,   context),
                ListTile(
                  leading: const Icon(Icons.history_outlined, color: AppColors.primary, size: 22),
                  title: const Text('Historial Equipos',
                      style: TextStyle(fontSize: 14, color: AppColors.textPrimary)),
                  onTap: () {
                    Navigator.pop(context);
                    HistorialEquipoScreen.seleccionarYAbrir(context);
                  },
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                ),
                _DItem(Icons.inventory_2_outlined,  'Inventario',        AppRoutes.bioInventario,     context),
                _DItem(Icons.home_repair_service_outlined, 'Instalaciones', AppRoutes.bioInstalaciones, context),
                _DItem(Icons.bar_chart_rounded,     'Reportes',          AppRoutes.bioReportes,       context),
                _DItem(Icons.notifications_outlined,'Notificaciones',    AppRoutes.bioNotificaciones, context),
                _DItem(Icons.smart_toy_outlined,    'ChatBot Equipos',   AppRoutes.bioChatbot,        context),
                _DItem(Icons.chat_bubble_outline,   'Chat Enfermería',   AppRoutes.bioChat,           context),
                _DItem(Icons.person_outline,        'Mi Perfil',         AppRoutes.bioPerfil,         context),
                const Divider(),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _cerrarSesion(this.context);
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
            child: Text('MedControl v1.0',
                style: TextStyle(color: Colors.grey.shade400, fontSize: 11)),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  TAB 0 — INICIO
// ═══════════════════════════════════════════════════════════════════════
class _InicioTab extends StatelessWidget {
  final UserModel? usuario;
  final String nombre, cargo, hospital, inicial;
  final int nuevas, activas, resueltas, totalEquipos;
  final String? error;
  final GlobalKey<ScaffoldState> scaffoldKey;
  final Future<void> Function() onRefresh;

  const _InicioTab({
    required this.usuario,    required this.nombre,
    required this.cargo,      required this.hospital,
    required this.inicial,    required this.nuevas,
    required this.activas,    required this.resueltas,
    required this.totalEquipos, required this.error,
    required this.scaffoldKey,required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: onRefresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // ── Header ─────────────────────────────────────────────
            SliverToBoxAdapter(child: _buildHeader(context)),

            // ── Error de carga ──────────────────────────────────────
            if (error != null)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverToBoxAdapter(child: _buildError()),
              ),

            // ── Acciones rápidas ────────────────────────────────────
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 100),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Acciones rápidas',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary)),
                    const SizedBox(height: 16),

                    // ── 4 tarjetas principales ─────────────────────
                    GridView.count(
                      shrinkWrap: true,
                      // Sin esto hereda el margen de la barra de estado.
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: 1.25,
                      children: [
                        _AccionCard(
                          icon:  Icons.assignment_outlined,
                          label: 'Mis Asignaciones',
                          color: AppColors.primary,
                          badge: activas > 0 ? '$activas' : null,
                          onTap: () => Navigator.pushNamed(
                              context, AppRoutes.bioAsignaciones),
                        ),
                        _AccionCard(
                          icon:  Icons.check_circle_outline,
                          label: 'Incidencias Atendidas',
                          color: AppColors.resolved,
                          badge: resueltas > 0 ? '$resueltas' : null,
                          // Abre Mis Asignaciones en la pestaña Completadas.
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const MisAsignacionesScreen(
                                    tabInicial: 2)),
                          ),
                        ),
                        _AccionCard(
                          icon:  Icons.history_outlined,
                          label: 'Historial de Equipos',
                          color: AppColors.accent,
                          onTap: () =>
                              HistorialEquipoScreen.seleccionarYAbrir(context),
                        ),
                        _AccionCard(
                          icon:  Icons.bar_chart_rounded,
                          label: 'Reportes',
                          color: AppColors.info,
                          onTap: () => Navigator.pushNamed(
                              context, AppRoutes.bioReportes),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // ── Accesos secundarios ────────────────────────
                    const Text('Más módulos',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary)),
                    const SizedBox(height: 12),

                    _SecundarioTile(Icons.home_repair_service_outlined, 'Instalaciones',      AppColors.inProcess,    () => Navigator.pushNamed(context, AppRoutes.bioInstalaciones)),
                    const SizedBox(height: 8),
                    _SecundarioTile(Icons.inventory_2_outlined,  'Inventario de Repuestos',   AppColors.error,        () => Navigator.pushNamed(context, AppRoutes.bioInventario)),
                    const SizedBox(height: 8),
                    _SecundarioTile(Icons.chat_bubble_outline,   'Chat con Enfermería',        AppColors.accent,       () => Navigator.pushNamed(context, AppRoutes.bioChat)),
                    const SizedBox(height: 8),
                    _SecundarioTile(Icons.inbox_outlined,        'Solicitudes recibidas',      AppColors.assigned,     () => Navigator.pushNamed(context, AppRoutes.bioSolicitudes),
                        badge: nuevas > 0 ? '$nuevas nueva${nuevas > 1 ? 's' : ''}' : null),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  Widget _buildHeader(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(
            20, MediaQuery.of(context).padding.top + 12, 20, 28),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.primary, AppColors.primaryLight],
          ),
          borderRadius: BorderRadius.only(
            bottomLeft:  Radius.circular(32),
            bottomRight: Radius.circular(32),
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: () => scaffoldKey.currentState?.openDrawer(),
                  child: Container(
                    width: 56, height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.4), width: 2),
                    ),
                    child: _FotoOInicial(
                      photoUrl: usuario?.photoUrl ?? '',
                      inicial: inicial,
                      fontSize: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Hola, $nombre',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      Text(hospital.isEmpty ? cargo : '$cargo · $hospital',
                          style: const TextStyle(
                              color: Colors.white60, fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                // Solicitudes nuevas que nadie ha tomado todavía.
                if (nuevas > 0)
                  GestureDetector(
                    onTap: () => Navigator.pushNamed(
                        context, AppRoutes.bioSolicitudes),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$nuevas nueva${nuevas > 1 ? 's' : ''}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                _QuickStat('Activas',    '$activas',      Icons.assignment_outlined),
                const SizedBox(width: 10),
                _QuickStat('Resueltas',  '$resueltas',    Icons.check_circle_outline),
                const SizedBox(width: 10),
                _QuickStat('Equipos',    '$totalEquipos', Icons.medical_services_outlined),
              ],
            ),
          ],
        ),
      );

  Widget _buildError() => Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.cloud_off_rounded,
                color: AppColors.error, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(error!,
                  style: const TextStyle(
                      color: AppColors.textPrimary, fontSize: 13)),
            ),
            TextButton(
              onPressed: onRefresh,
              child: const Text('Reintentar',
                  style: TextStyle(
                      color: AppColors.error, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
}

// ═══════════════════════════════════════════════════════════════════════
//  TAB 1 — EQUIPOS
// ═══════════════════════════════════════════════════════════════════════
class _EquiposTab extends StatefulWidget {
  @override
  State<_EquiposTab> createState() => _EquiposTabState();
}

class _EquiposTabState extends State<_EquiposTab> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() { _searchCtrl.dispose(); super.dispose(); }

  Color _colorEstado(String e) {
    switch (e.toLowerCase()) {
      case 'operativo':         return AppColors.resolved;
      case 'en mantenimiento':  return AppColors.pending;
      case 'fuera de servicio': return AppColors.error;
      default:                  return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          // Header simple
          Container(
            padding: EdgeInsets.fromLTRB(
                16, MediaQuery.of(context).padding.top + 16, 16, 16),
            decoration: const BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.only(
                bottomLeft:  Radius.circular(24),
                bottomRight: Radius.circular(24),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Equipos Médicos',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v.toLowerCase()),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Buscar equipo...',
                    hintStyle: const TextStyle(color: Colors.white54),
                    prefixIcon: const Icon(Icons.search, color: Colors.white70),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.15),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(
                        vertical: 12, horizontal: 16),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('equipos')
                  .orderBy('nombre')
                  .snapshots(),
              builder: (ctx, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = (snap.data?.docs ?? []).where((d) {
                  final n = (d.data()['nombre'] ?? '').toString().toLowerCase();
                  final a = (d.data()['area']   ?? '').toString().toLowerCase();
                  return _query.isEmpty || n.contains(_query) || a.contains(_query);
                }).toList();

                if (docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.medical_services_outlined,
                            size: 72, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        Text(
                          _query.isEmpty
                              ? 'No hay equipos registrados'
                              : 'Sin resultados para "$_query"',
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 15),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  itemCount: docs.length,
                  itemBuilder: (_, i) {
                    final d      = docs[i].data();
                    final nombre = d['nombre']  as String? ?? 'Equipo';
                    final area   = d['area']    as String? ?? '—';
                    final estado = d['estado']  as String? ?? 'Operativo';
                    final tipo   = d['tipo']    as String? ?? '';
                    final color  = _colorEstado(estado);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 6,
                              offset: const Offset(0, 2))
                        ],
                      ),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => HistorialEquipoScreen(
                              equipoId:     docs[i].id,
                              equipoNombre: nombre,
                              equipoData:   d,
                            ),
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        leading: Container(
                          width: 44, height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                              Icons.medical_services_outlined,
                              color: AppColors.primary, size: 22),
                        ),
                        title: Text(nombre,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: AppColors.textPrimary)),
                        subtitle: Text(
                          '${tipo.isNotEmpty ? '$tipo · ' : ''}$area',
                          style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(estado,
                              style: TextStyle(
                                  color: color,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      );
}

// ═══════════════════════════════════════════════════════════════════════
//  WIDGETS COMPARTIDOS
// ═══════════════════════════════════════════════════════════════════════

class _AccionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final String? badge;
  final VoidCallback onTap;
  const _AccionCard({
    required this.icon, required this.label,
    required this.color, required this.onTap, this.badge,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                  color: color.withValues(alpha: 0.15),
                  blurRadius: 12,
                  offset: const Offset(0, 4))
            ],
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 46, height: 46,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(icon, color: color, size: 24),
                    ),
                    Text(label,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AppColors.textPrimary,
                            height: 1.3)),
                  ],
                ),
              ),
              if (badge != null)
                Positioned(
                  top: 10, right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(badge!,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
            ],
          ),
        ),
      );
}

class _SecundarioTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final String? badge;
  const _SecundarioTile(this.icon, this.label, this.color, this.onTap,
      {this.badge});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 6,
                  offset: const Offset(0, 2))
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 38, height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(label,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: AppColors.textPrimary)),
              ),
              if (badge != null)
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.error,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(badge!,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold)),
                ),
              const Icon(Icons.arrow_forward_ios_rounded,
                  size: 14, color: AppColors.textSecondary),
            ],
          ),
        ),
      );
}

class _QuickStat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const _QuickStat(this.label, this.value, this.icon);

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white70, size: 18),
              const SizedBox(height: 4),
              Text(value,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15)),
              Text(label,
                  style: const TextStyle(
                      color: Colors.white60, fontSize: 10)),
            ],
          ),
        ),
      );
}

/// Foto de perfil; si no hay URL o la imagen falla, muestra la inicial.
class _FotoOInicial extends StatelessWidget {
  final String photoUrl, inicial;
  final double fontSize;
  const _FotoOInicial(
      {required this.photoUrl, required this.inicial, required this.fontSize});

  @override
  Widget build(BuildContext context) {
    final letra = Center(
      child: Text(inicial,
          style: TextStyle(
              color: Colors.white,
              fontSize: fontSize,
              fontWeight: FontWeight.bold)),
    );
    if (photoUrl.isEmpty) return letra;
    return ClipOval(
      child: Image.network(photoUrl,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => letra),
    );
  }
}

class _DItem extends StatelessWidget {
  final IconData icon;
  final String label, route;
  final BuildContext parentCtx;
  const _DItem(this.icon, this.label, this.route, this.parentCtx);

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon, color: AppColors.primary, size: 22),
        title: Text(label,
            style: const TextStyle(fontSize: 14, color: AppColors.textPrimary)),
        onTap: () {
          Navigator.pop(context);
          Navigator.pushNamed(parentCtx, route);
        },
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      );
}
