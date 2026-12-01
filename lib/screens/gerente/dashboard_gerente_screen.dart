import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../config/app_colors.dart';
import '../../config/routes.dart';
import '../../services/abrir_aviso.dart';
import '../../services/aviso_service.dart';
import '../../widgets/status_chip.dart';
import '../admin/reportes_admin_screen.dart';
import '../biomedico/notificaciones_screen.dart';
import 'detalle_incidencia_gerente_screen.dart';
import 'equipos_criticos_screen.dart';
import 'incidencias_gerente_screen.dart';
import 'personal_tecnico_screen.dart';

// ═══════════════════════════════════════════════════════════════════════
//  DASHBOARD GERENTE — MEDCONTROL
//  Vista de solo lectura: indicadores, equipos, incidencias y personal.
// ═══════════════════════════════════════════════════════════════════════
class DashboardGerenteScreen extends StatefulWidget {
  const DashboardGerenteScreen({super.key});

  @override
  State<DashboardGerenteScreen> createState() => _DashboardGerenteScreenState();
}

class _DashboardGerenteScreenState extends State<DashboardGerenteScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  static const _cerradas = ['Resuelta', 'Cerrada', 'Rechazada'];

  // Datos en tiempo real: cada colección se escucha por separado y el
  // resumen se recalcula cuando cualquiera cambia.
  String _nombre = 'Gerente', _hospital = '';
  List<QueryDocumentSnapshot<Map<String, dynamic>>>? _equipos, _incidencias;
  int? _biomedicos;
  int _noLeidas = 0;
  String? _error;
  final _subs = <StreamSubscription>[];
  final _avisosVistos = <String>{};
  bool _primeraCargaAvisos = true;

  @override
  void initState() {
    super.initState();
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
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    final db  = FirebaseFirestore.instance;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    void error(Object _) {
      if (mounted) setState(() => _error = 'No se pudo cargar la información.');
    }

    _subs.addAll([
      db.collection('usuarios').doc(uid).snapshots().listen((d) {
        if (!mounted) return;
        setState(() {
          _nombre   = (d.data()?['nombre'] ?? 'Gerente').toString();
          _hospital = (d.data()?['hospital'] ?? '').toString();
        });
      }, onError: error),
      db.collection('equipos').snapshots().listen((q) {
        if (mounted) setState(() { _equipos = q.docs; _error = null; });
      }, onError: error),
      db.collection('incidencias').snapshots().listen((q) {
        if (mounted) setState(() { _incidencias = q.docs; _error = null; });
      }, onError: error),
      db.collection('usuarios').where('rol', isEqualTo: 'biomedico').snapshots().listen((q) {
        if (mounted) setState(() => _biomedicos = q.size);
      }, onError: error),
      db.collection('notificaciones').doc(uid).collection('items')
          .where('leido', isEqualTo: false).snapshots().listen((q) {
        if (mounted) setState(() => _noLeidas = q.size);
        _sonarAvisosNuevos(q);
      }, onError: (_) {}),
    ]);
  }

  /// Notificación del sistema por cada aviso nuevo (incidencia registrada,
  /// equipo fuera de servicio...). Al tocarla se abre su contenido.
  void _sonarAvisosNuevos(QuerySnapshot<Map<String, dynamic>> q) {
    if (_primeraCargaAvisos) {
      _primeraCargaAvisos = false;
      _avisosVistos.addAll(q.docs.map((d) => d.id));
      return;
    }
    for (final c in q.docChanges) {
      if (c.type != DocumentChangeType.added || !_avisosVistos.add(c.doc.id)) {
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

  _Resumen? get _resumen {
    final equipos = _equipos, incidencias = _incidencias, bios = _biomedicos;
    if (equipos == null || incidencias == null || bios == null) return null;

    String estado(QueryDocumentSnapshot<Map<String, dynamic>> d) =>
        (d.data()['estado'] ?? 'Pendiente').toString();

    final recientes = incidencias.toList()
      ..sort((a, b) {
        final fa = a.data()['fechaCreacion'], fb = b.data()['fechaCreacion'];
        if (fa is! Timestamp || fb is! Timestamp) return 0;
        return fb.compareTo(fa);
      });

    return _Resumen(
      nombre:   _nombre,
      hospital: _hospital,
      totalEquipos: equipos.length,
      equiposCriticos: equipos
          .where((d) => EquiposCriticosScreen.estadosCriticos
              .contains(d.data()['estado']))
          .length,
      totalIncidencias: incidencias.length,
      abiertas:  incidencias.where((d) => !_cerradas.contains(estado(d))).length,
      pendientes: incidencias.where((d) => estado(d) == 'Pendiente').length,
      resueltas: incidencias
          .where((d) => estado(d) == 'Resuelta' || estado(d) == 'Cerrada')
          .length,
      biomedicos: bios,
      recientes: recientes.take(5).toList(),
    );
  }

  Future<void> _refrescar() async {
    setState(() => _error = null);
    _escuchar();
  }

  Future<void> _cerrarSesion() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
    }
  }

  void _abrir(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  // Opciones del módulo, compartidas por el menú lateral y la grilla.
  List<_Opcion> get _opciones => [
        _Opcion(Icons.analytics_outlined, 'Indicadores', AppColors.primary,
            () => _abrir(const ReportesAdminScreen())),
        _Opcion(Icons.assignment_outlined, 'Incidencias', AppColors.pending,
            () => _abrir(const IncidenciasGerenteScreen())),
        _Opcion(Icons.warning_amber_rounded, 'Equipos críticos', AppColors.error,
            () => _abrir(const EquiposCriticosScreen())),
        _Opcion(Icons.inventory_2_outlined, 'Inventario de equipos', AppColors.secondary,
            () => _abrir(const EquiposCriticosScreen(soloCriticos: false))),
        _Opcion(Icons.engineering_outlined, 'Personal técnico', AppColors.accent,
            () => _abrir(const PersonalTecnicoScreen())),
        _Opcion(Icons.notifications_outlined, 'Notificaciones', AppColors.inProcess,
            () => _abrir(const NotificacionesScreen())),
      ];

  @override
  Widget build(BuildContext context) {
        final r = _resumen;
        final nombre = _nombre;
        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: AppColors.background,
          drawer: _buildDrawer(nombre),
          body: RefreshIndicator(
            onRefresh: _refrescar,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _buildHeader(nombre, _hospital)),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      if (_error != null)
                        _aviso('$_error Desliza hacia abajo para reintentar.')
                      else if (r == null)
                        const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else ...[
                        _titulo('Resumen'),
                        const SizedBox(height: 12),
                        _buildStats(r),
                      ],

                      const SizedBox(height: 28),
                      _titulo('Opciones'),
                      const SizedBox(height: 12),
                      _buildOpciones(),

                      if (r != null && r.recientes.isNotEmpty) ...[
                        const SizedBox(height: 28),
                        Row(
                          children: [
                            Expanded(child: _titulo('Incidencias recientes')),
                            TextButton(
                              onPressed: () => _abrir(const IncidenciasGerenteScreen()),
                              child: const Text('Ver todas'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ...r.recientes.map((d) => _IncidenciaTile(
                              data: d.data(),
                              onTap: () => _abrir(
                                  DetalleIncidenciaGerenteScreen(incidenciaId: d.id)),
                            )),
                      ],
                    ]),
                  ),
                ),
              ],
            ),
          ),
        );
  }

  Widget _titulo(String t) => Text(t,
      style: const TextStyle(
          fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textPrimary));

  Widget _aviso(String t) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.error.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(t, style: const TextStyle(color: AppColors.error)),
      );

  // ── Encabezado ────────────────────────────────────────────────────
  Widget _buildHeader(String nombre, String hospital) {
    final hora = DateTime.now().hour;
    final saludo = hora < 12 ? 'Buenos días' : hora < 18 ? 'Buenas tardes' : 'Buenas noches';
    final inicial = nombre.isNotEmpty ? nombre[0].toUpperCase() : 'G';

    return Container(
      padding: EdgeInsets.fromLTRB(8, MediaQuery.of(context).padding.top + 8, 16, 24),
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
          IconButton(
            tooltip: 'Menú',
            icon: const Icon(Icons.menu, color: Colors.white),
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          ),
          CircleAvatar(
            radius: 26,
            backgroundColor: Colors.white.withOpacity(0.2),
            child: Text(inicial,
                style: const TextStyle(
                    color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$saludo,',
                    style: const TextStyle(color: Colors.white60, fontSize: 13)),
                Text(nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                Text(hospital.isEmpty ? 'Gerente' : 'Gerente · $hospital',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Notificaciones',
            icon: Badge(
              isLabelVisible: _noLeidas > 0,
              label: Text(_noLeidas > 9 ? '9+' : '$_noLeidas'),
              child: const Icon(Icons.notifications_outlined, color: Colors.white),
            ),
            onPressed: () => _abrir(const NotificacionesScreen()),
          ),
        ],
      ),
    );
  }

  // ── Indicadores ───────────────────────────────────────────────────
  Widget _buildStats(_Resumen r) {
    final stats = [
      _Stat('Equipos', r.totalEquipos, Icons.medical_services_outlined, AppColors.primary,
          () => _abrir(const EquiposCriticosScreen(soloCriticos: false))),
      _Stat('Críticos', r.equiposCriticos, Icons.warning_amber_rounded, AppColors.error,
          () => _abrir(const EquiposCriticosScreen())),
      _Stat('Incidencias', r.totalIncidencias, Icons.report_outlined, AppColors.secondary,
          () => _abrir(const IncidenciasGerenteScreen())),
      _Stat('Abiertas', r.abiertas, Icons.assignment_late_outlined, AppColors.pending,
          () => _abrir(const IncidenciasGerenteScreen(filtroInicial: 'Abiertas'))),
      _Stat('Resueltas', r.resueltas, Icons.check_circle_outline, AppColors.resolved,
          () => _abrir(const IncidenciasGerenteScreen(filtroInicial: 'Resueltas'))),
      _Stat('Biomédicos', r.biomedicos, Icons.engineering_outlined, AppColors.accent,
          () => _abrir(const PersonalTecnicoScreen())),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.05,
      children: stats.map((s) => _StatCard(stat: s)).toList(),
    );
  }

  // ── Opciones (grilla) ─────────────────────────────────────────────
  Widget _buildOpciones() => GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.3,
        children: _opciones.map((o) => _OpcionCard(opcion: o)).toList(),
      );

  // ── Menú lateral ──────────────────────────────────────────────────
  Widget _buildDrawer(String nombre) {
    final email = FirebaseAuth.instance.currentUser?.email ?? '';
    return Drawer(
      child: Column(
        children: [
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryLight]),
            ),
            accountName: Text(nombre,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            accountEmail: Text(email.isEmpty ? 'Gerente' : 'Gerente · $email'),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.white.withOpacity(0.2),
              child: Text(nombre.isNotEmpty ? nombre[0].toUpperCase() : 'G',
                  style: const TextStyle(
                      fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _drawerTile(Icons.dashboard_outlined, 'Inicio',
                    () => Navigator.pop(context)),
                ..._opciones.map((o) => _drawerTile(o.icon, o.titulo, () {
                      Navigator.pop(context);
                      o.onTap();
                    })),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _cerrarSesion();
                },
                icon: const Icon(Icons.logout, color: AppColors.error, size: 18),
                label: const Text('Cerrar sesión',
                    style: TextStyle(color: AppColors.error)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.error),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _drawerTile(IconData icon, String label, VoidCallback onTap) => ListTile(
        leading: Icon(icon, color: AppColors.primary, size: 22),
        title: Text(label,
            style: const TextStyle(fontSize: 14, color: AppColors.textPrimary)),
        onTap: onTap,
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      );
}

// ═══════════════════════════════════════════════════════════════════════
//  Modelos y widgets privados
// ═══════════════════════════════════════════════════════════════════════
class _Resumen {
  final String nombre, hospital;
  final int totalEquipos, equiposCriticos, totalIncidencias, abiertas,
      pendientes, resueltas, biomedicos;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> recientes;
  const _Resumen({
    required this.nombre,
    required this.hospital,
    required this.totalEquipos,
    required this.equiposCriticos,
    required this.totalIncidencias,
    required this.abiertas,
    required this.pendientes,
    required this.resueltas,
    required this.biomedicos,
    required this.recientes,
  });
}

class _Stat {
  final String label;
  final int valor;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _Stat(this.label, this.valor, this.icon, this.color, this.onTap);
}

class _StatCard extends StatelessWidget {
  final _Stat stat;
  const _StatCard({required this.stat});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        elevation: 1,
        shadowColor: Colors.black26,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: stat.onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            // FittedBox: con letra grande se achica en vez de desbordar.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(stat.icon, color: stat.color, size: 22),
                  const SizedBox(height: 6),
                  Text('${stat.valor}',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold, color: stat.color)),
                  Text(stat.label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ),
        ),
      );
}

class _Opcion {
  final IconData icon;
  final String titulo;
  final Color color;
  final VoidCallback onTap;
  const _Opcion(this.icon, this.titulo, this.color, this.onTap);
}

class _OpcionCard extends StatelessWidget {
  final _Opcion opcion;
  const _OpcionCard({required this.opcion});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        elevation: 1,
        shadowColor: Colors.black26,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: opcion.onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: opcion.color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(opcion.icon, color: opcion.color, size: 22),
                ),
                Flexible(
                  child: Text(opcion.titulo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: AppColors.textPrimary)),
                ),
              ],
            ),
          ),
        ),
      );
}

class _IncidenciaTile extends StatelessWidget {
  final Map<String, dynamic> data;
  final VoidCallback onTap;
  const _IncidenciaTile({required this.data, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final area = (data['equipoArea'] ?? data['area'] ?? '—').toString();
    final tipo = (data['tipo'] ?? data['tipoIncidencia'] ?? 'Incidencia').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: const Icon(Icons.report_problem_outlined, color: AppColors.pending),
        title: Text((data['equipoNombre'] ?? 'Equipo').toString(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Text('$tipo · $area',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12)),
        trailing: StatusChip(
            estado: (data['estado'] ?? 'Pendiente').toString(), small: true),
      ),
    );
  }
}
