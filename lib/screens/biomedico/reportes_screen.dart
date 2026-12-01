import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../config/app_colors.dart';
import '../../services/exportar.dart';
import '../../widgets/boton_exportar.dart';
import '../../widgets/mantenimiento_card.dart';
import '../../widgets/status_chip.dart';
import 'detalle_orden_screen.dart';

// ═══════════════════════════════════════════════════════════════════════
//  REPORTES — KPIs + gráficos con Container (sin librerías externas)
// ═══════════════════════════════════════════════════════════════════════
class ReportesScreen extends StatefulWidget {
  const ReportesScreen({super.key});

  @override
  State<ReportesScreen> createState() => _ReportesScreenState();
}

class _ReportesScreenState extends State<ReportesScreen> {
  final _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  bool _cargando = true;
  bool _exportando = false;
  String? _error;

  // Datos completos: los KPIs se calculan de aquí y al tocarlos se listan.
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _incidencias = [];
  List<Map<String, dynamic>> _mantenimientos = [];
  DateTime _generado = DateTime.now();

  static const _enProcesoEstados = [
    'En Proceso',
    'En diagnóstico',
    'Esperando repuesto',
  ];
  static const _pendientesEstados = ['Pendiente', 'Asignada'];
  static const _resueltasEstados = ['Resuelta', 'Cerrada'];

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    try {
      final r = await Future.wait([
        FirebaseFirestore.instance
            .collection('incidencias')
            .where('tecnicoId', isEqualTo: _uid)
            .get(),
        FirebaseFirestore.instance
            .collection('mantenimientos')
            .where('biomedicoId', isEqualTo: _uid)
            .get(),
      ]);
      DateTime f(Object? v) => v is Timestamp ? v.toDate() : DateTime(2000);
      if (!mounted) return;
      setState(() {
        _incidencias = r[0].docs.toList()
          ..sort(
            (a, b) => f(
              b.data()['fechaCreacion'],
            ).compareTo(f(a.data()['fechaCreacion'])),
          );
        _mantenimientos = r[1].docs.map((d) => d.data()).toList()
          ..sort((a, b) => f(b['horaInicio']).compareTo(f(a['horaInicio'])));
        _generado = DateTime.now();
        _cargando = false;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _cargando = false;
          _error =
              'No se pudieron cargar los reportes. '
              'Revisa tu conexión e inténtalo de nuevo.';
        });
      }
    }
  }

  Future<void> _reintentar() async {
    setState(() => _cargando = true);
    await _cargarDatos();
  }

  // ── Cálculos ────────────────────────────────────────────────────────
  String _estado(QueryDocumentSnapshot<Map<String, dynamic>> d) =>
      (d.data()['estado'] ?? '').toString();
  String _area(QueryDocumentSnapshot<Map<String, dynamic>> d) =>
      (d.data()['equipoArea'] ?? '').toString().trim().isEmpty
      ? 'Sin área'
      : d.data()['equipoArea'].toString();

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _conEstado(
    List<String> e,
  ) => _incidencias.where((d) => e.contains(_estado(d))).toList();

  static int? _minutos(Map<String, dynamic> m) {
    final ini = (m['horaInicio'] as Timestamp?)?.toDate();
    final fin = (m['horaFin'] as Timestamp?)?.toDate();
    if (ini == null || fin == null || !fin.isAfter(ini)) return null;
    return fin.difference(ini).inMinutes;
  }

  String get _tiempoPromedio {
    final v = _mantenimientos.map(_minutos).whereType<int>().toList();
    if (v.isEmpty) return 'Sin datos';
    final m = v.reduce((a, b) => a + b) ~/ v.length;
    return m >= 60 ? '${m ~/ 60} h ${m % 60} min' : '$m min';
  }

  Map<String, int> get _porArea {
    final m = <String, int>{};
    for (final d in _incidencias) {
      m[_area(d)] = (m[_area(d)] ?? 0) + 1;
    }
    final orden = m.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(orden.take(5));
  }

  // ── Detalle al tocar ────────────────────────────────────────────────
  void _verIncidencias(
    String titulo,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ListaIncidencias(titulo: titulo, docs: docs),
      ),
    );
  }

  void _verMantenimientos(String titulo, List<Map<String, dynamic>> docs) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ListaMantenimientos(titulo: titulo, docs: docs),
      ),
    );
  }

  // ── Exportar ────────────────────────────────────────────────────────
  List<TablaReporte> _tablas() {
    String f(Object? v) => v is Timestamp ? Exportar.fecha(v.toDate()) : '-';
    String dur(Map<String, dynamic> m) {
      final x = _minutos(m);
      return x == null
          ? '-'
          : (x >= 60 ? '${x ~/ 60} h ${x % 60} min' : '$x min');
    }

    final prev = _mantenimientos.where((m) => m['tipo'] == 'Preventivo').length;
    return [
      TablaReporte(
        'Resumen',
        ['Indicador', 'Valor'],
        [
          ['Total atendidas', '${_incidencias.length}'],
          ['Resueltas', '${_conEstado(_resueltasEstados).length}'],
          ['En proceso', '${_conEstado(_enProcesoEstados).length}'],
          ['Pendientes', '${_conEstado(_pendientesEstados).length}'],
          ['Mantenimientos realizados', '${_mantenimientos.length}'],
          [
            'Preventivos / correctivos',
            '$prev / ${_mantenimientos.length - prev}',
          ],
          ['Tiempo promedio de mantenimiento', _tiempoPromedio],
        ],
      ),
      TablaReporte(
        'Incidencias por área',
        ['Área', 'Incidencias'],
        [
          for (final e in _porArea.entries) [e.key, '${e.value}'],
        ],
      ),
      TablaReporte(
        'Mis incidencias (${_incidencias.length})',
        ['Fecha', 'Equipo', 'Área', 'Tipo', 'Estado'],
        [
          for (final d in _incidencias)
            [
              f(d.data()['fechaCreacion']),
              (d.data()['equipoNombre'] ?? '-').toString(),
              _area(d),
              (d.data()['tipo'] ?? '-').toString(),
              _estado(d),
            ],
        ],
      ),
      TablaReporte(
        'Mantenimientos (${_mantenimientos.length})',
        ['Fecha', 'Equipo', 'Tipo', 'Duración', 'Estado final'],
        [
          for (final m in _mantenimientos)
            [
              f(m['horaInicio']),
              (m['equipoNombre'] ?? '-').toString(),
              (m['tipo'] ?? '-').toString(),
              dur(m),
              (m['estadoFinal'] ?? '-').toString(),
            ],
        ],
      ),
    ];
  }

  Future<void> _exportar(bool comoPdf) async {
    setState(() => _exportando = true);
    const titulo = 'MedControl - Mis reportes';
    try {
      if (comoPdf) {
        await Exportar.compartirPdf(
          titulo,
          'Mis_reportes',
          _generado,
          _tablas(),
        );
      } else {
        await Exportar.compartirExcel(
          titulo,
          'Mis_reportes',
          _generado,
          _tablas(),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo generar el archivo'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
    if (mounted) setState(() => _exportando = false);
  }

  @override
  Widget build(BuildContext context) {
    final resueltas = _conEstado(_resueltasEstados);
    final enProceso = _conEstado(_enProcesoEstados);
    final pendientes = _conEstado(_pendientesEstados);
    final prev = _mantenimientos
        .where((m) => m['tipo'] == 'Preventivo')
        .toList();
    final corr = _mantenimientos
        .where((m) => m['tipo'] != 'Preventivo')
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text(
          'Reportes y KPIs',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        actions: [
          BotonExportar(
            ocupado: _exportando,
            habilitado: !_cargando && _error == null,
            onPdf: () => _exportar(true),
            onExcel: () => _exportar(false),
          ),
        ],
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.cloud_off_rounded,
                      size: 72,
                      color: Colors.grey.shade300,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _reintentar,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _reintentar,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const _SectionTitle('Resumen general'),
                  const SizedBox(height: 4),
                  const Text(
                    'Toca una tarjeta para ver el detalle',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _KpiGrid(
                    kpis: [
                      _KpiData(
                        'Total atendidas',
                        '${_incidencias.length}',
                        Icons.assignment_outlined,
                        AppColors.primary,
                        () => _verIncidencias('Total atendidas', _incidencias),
                      ),
                      _KpiData(
                        'Resueltas',
                        '${resueltas.length}',
                        Icons.check_circle_outline,
                        AppColors.resolved,
                        () => _verIncidencias('Resueltas', resueltas),
                      ),
                      _KpiData(
                        'En proceso',
                        '${enProceso.length}',
                        Icons.autorenew_rounded,
                        AppColors.pending,
                        () => _verIncidencias('En proceso', enProceso),
                      ),
                      _KpiData(
                        'Pendientes',
                        '${pendientes.length}',
                        Icons.hourglass_empty_rounded,
                        AppColors.error,
                        () => _verIncidencias('Pendientes', pendientes),
                      ),
                      _KpiData(
                        'Equipos reparados',
                        '${_mantenimientos.length}',
                        Icons.build_circle_outlined,
                        AppColors.accent,
                        () => _verMantenimientos(
                          'Equipos reparados',
                          _mantenimientos,
                        ),
                      ),
                      _KpiData(
                        'T. promedio',
                        _tiempoPromedio,
                        Icons.timer_outlined,
                        AppColors.inProcess,
                        () => _verMantenimientos(
                          'Tiempos de mantenimiento',
                          _mantenimientos,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  const _SectionTitle('Mantenimientos realizados'),
                  const SizedBox(height: 12),
                  _BarChart(
                    bars: [
                      _BarData(
                        'Prev.',
                        prev.length,
                        AppColors.accent,
                        () => _verMantenimientos(
                          'Mantenimientos preventivos',
                          prev,
                        ),
                      ),
                      _BarData(
                        'Correct.',
                        corr.length,
                        AppColors.pending,
                        () => _verMantenimientos(
                          'Mantenimientos correctivos',
                          corr,
                        ),
                      ),
                    ],
                    maxValue:
                        (prev.length > corr.length ? prev.length : corr.length)
                            .toDouble(),
                  ),

                  if (_porArea.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const _SectionTitle('Incidencias por área (top 5)'),
                    const SizedBox(height: 12),
                    _AreaChart(
                      porArea: _porArea,
                      onTap: (area) => _verIncidencias(
                        'Área: $area',
                        _incidencias.where((d) => _area(d) == area).toList(),
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),
                  const _SectionTitle('Tasa de resolución'),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () => _verIncidencias('Resueltas', resueltas),
                    child: _TasaCard(
                      resueltas: resueltas.length,
                      total: _incidencias.length,
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }
}

// ── Detalle: lista de incidencias ─────────────────────────────────────
class _ListaIncidencias extends StatelessWidget {
  final String titulo;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
  const _ListaIncidencias({required this.titulo, required this.docs});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      title: Text('$titulo (${docs.length})'),
    ),
    body: docs.isEmpty
        ? const Center(
            child: Text(
              'No hay incidencias en este grupo',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          )
        : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (_, i) {
              final d = docs[i].data();
              final f = (d['fechaCreacion'] as Timestamp?)?.toDate();
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ListTile(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          DetalleOrdenScreen(incidenciaId: docs[i].id, data: d),
                    ),
                  ),
                  title: Text(
                    (d['equipoNombre'] ?? 'Equipo').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${d['tipo'] ?? 'Incidencia'} · ${d['equipoArea'] ?? '—'}'
                    '${f == null ? '' : ' · ${Exportar.fecha(f)}'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: StatusChip(
                    estado: (d['estado'] ?? 'Pendiente').toString(),
                    small: true,
                  ),
                ),
              );
            },
          ),
  );
}

// ── Detalle: lista de mantenimientos ──────────────────────────────────
class _ListaMantenimientos extends StatelessWidget {
  final String titulo;
  final List<Map<String, dynamic>> docs;
  const _ListaMantenimientos({required this.titulo, required this.docs});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      title: Text('$titulo (${docs.length})'),
    ),
    body: docs.isEmpty
        ? const Center(
            child: Text(
              'No hay mantenimientos en este grupo',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          )
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final m in docs) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 4),
                  child: Text(
                    (m['equipoNombre'] ?? 'Equipo').toString(),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                MantenimientoCard(data: m),
              ],
            ],
          ),
  );
}

// ── KPI Grid ──────────────────────────────────────────────────────────
class _KpiGrid extends StatelessWidget {
  final List<_KpiData> kpis;
  const _KpiGrid({required this.kpis});

  @override
  Widget build(BuildContext context) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    itemCount: kpis.length,
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 3,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.0,
    ),
    itemBuilder: (_, i) {
      final k = kpis[i];
      return GestureDetector(
        onTap: k.onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: k.color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(k.icon, color: k.color, size: 18),
              ),
              const SizedBox(height: 6),
              Text(
                k.valor,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: k.valor.length > 6 ? 13 : 20,
                  fontWeight: FontWeight.bold,
                  color: k.color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                k.label,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _KpiData {
  final String label, valor;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _KpiData(this.label, this.valor, this.icon, this.color, this.onTap);
}

// ── Bar Chart ─────────────────────────────────────────────────────────
class _BarChart extends StatelessWidget {
  final List<_BarData> bars;
  final double maxValue;
  const _BarChart({required this.bars, required this.maxValue});

  @override
  Widget build(BuildContext context) {
    final max = maxValue < 1 ? 1.0 : maxValue;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SizedBox(
        height: 140,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: bars.map((b) {
            final pct = b.valor / max;
            return Expanded(
              child: GestureDetector(
                onTap: b.onTap,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        '${b.valor}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: b.color,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // La barra ocupa solo el alto que dejan los textos,
                      // así el valor máximo no desborda el recuadro.
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: AnimatedFractionallySizedBox(
                            duration: const Duration(milliseconds: 600),
                            heightFactor: pct,
                            widthFactor: 1,
                            child: Container(
                              decoration: BoxDecoration(
                                color: b.color,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(8),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        b.label,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _BarData {
  final String label;
  final int valor;
  final Color color;
  final VoidCallback onTap;
  const _BarData(this.label, this.valor, this.color, this.onTap);
}

// ── Área chart (barras horizontales) ─────────────────────────────────
class _AreaChart extends StatelessWidget {
  final Map<String, int> porArea;
  final void Function(String area) onTap;
  const _AreaChart({required this.porArea, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final max = porArea.values.fold(0, (a, b) => a > b ? a : b);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: porArea.entries.map((e) {
          final pct = max > 0 ? e.value / max : 0.0;
          return InkWell(
            onTap: () => onTap(e.key),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 90,
                    child: Text(
                      e.key,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: pct,
                        backgroundColor: AppColors.divider,
                        color: AppColors.primary,
                        minHeight: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${e.value}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ── Tasa de resolución ────────────────────────────────────────────────
class _TasaCard extends StatelessWidget {
  final int resueltas, total;
  const _TasaCard({required this.resueltas, required this.total});

  @override
  Widget build(BuildContext context) {
    final tasa = total > 0 ? resueltas / total : 0.0;
    final pct = (tasa * 100).toStringAsFixed(1);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Tasa de resolución',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                  fontSize: 14,
                ),
              ),
              Text(
                '$pct%',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.resolved,
                  fontSize: 22,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: tasa,
              backgroundColor: AppColors.divider,
              color: AppColors.resolved,
              minHeight: 20,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$resueltas resueltas',
                style: const TextStyle(color: AppColors.resolved, fontSize: 12),
              ),
              Text(
                '$total total',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontWeight: FontWeight.bold,
      fontSize: 15,
      color: AppColors.textPrimary,
    ),
  );
}
