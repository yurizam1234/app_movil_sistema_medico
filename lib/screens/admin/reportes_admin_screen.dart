import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../services/exportar.dart';
import '../../services/reporte_general.dart';
import '../../widgets/boton_exportar.dart';

// ═══════════════════════════════════════════════════════════════════════
//  REPORTES ADMINISTRADOR
// ═══════════════════════════════════════════════════════════════════════
class ReportesAdminScreen extends StatefulWidget {
  const ReportesAdminScreen({super.key});

  @override
  State<ReportesAdminScreen> createState() => _ReportesAdminScreenState();
}

class _ReportesAdminScreenState extends State<ReportesAdminScreen> {
  ReporteGeneral? _r;
  String? _error;
  bool _exportando = false;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    try {
      final r = await ReporteGeneral.cargar();
      if (mounted) setState(() { _r = r; _error = null; });
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'No se pudieron cargar los reportes. Revisa tu conexión.');
      }
    }
  }

  /// Genera el archivo con los datos actuales y abre el menú del sistema
  /// para guardarlo (Descargas, Drive) o compartirlo (WhatsApp, correo...).
  Future<void> _exportar(bool comoPdf) async {
    final r = _r;
    if (r == null) return;
    setState(() => _exportando = true);
    try {
      if (comoPdf) {
        await Exportar.compartirPdf(
            ReporteGeneral.titulo, 'Reporte_MedControl', r.generado, r.tablas());
      } else {
        await Exportar.compartirExcel(
            ReporteGeneral.titulo, 'Reporte_MedControl', r.generado, r.tablas());
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('No se pudo generar el archivo'),
            behavior: SnackBarBehavior.floating));
      }
    }
    if (mounted) setState(() => _exportando = false);
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          title: const Text('Reportes Generales',
              style: TextStyle(fontWeight: FontWeight.bold)),
          elevation: 0,
          actions: [
            BotonExportar(
              ocupado: _exportando,
              habilitado: r != null,
              onPdf: () => _exportar(true),
              onExcel: () => _exportar(false),
            ),
          ],
        ),
        body: _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.cloud_off_rounded, size: 64, color: Colors.grey.shade300),
                    const SizedBox(height: 12),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(
                        onPressed: () {
                          setState(() => _error = null);
                          _cargarDatos();
                        },
                        child: const Text('Reintentar')),
                  ]),
                ),
              )
            : r == null
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _cargarDatos,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // KPIs
                    const _STitle('Indicadores principales'),
                    const SizedBox(height: 12),
                    GridView.count(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.5,
                      children: [
                        _KpiCard('Equipos registrados',  '${r.totalEquipos}',     Icons.medical_services_outlined, AppColors.primary),
                        _KpiCard('Fuera de servicio',    '${r.fueraServicio}',    Icons.warning_amber_outlined,    AppColors.error),
                        _KpiCard('Total incidencias',    '${r.totalIncidencias}', Icons.report_outlined,           AppColors.pending),
                        _KpiCard('Resueltas',            '${r.resueltas}',        Icons.check_circle_outline,      AppColors.resolved),
                        _KpiCard('T. respuesta prom.',   ReporteGeneral.horas(r.tiempoRespuesta),  Icons.timer_outlined, AppColors.accent),
                        _KpiCard('T. reparación prom.',  ReporteGeneral.horas(r.tiempoReparacion), Icons.build_outlined, AppColors.inProcess),
                      ],
                    ),

                    const SizedBox(height: 24),

                    _RankingCard(
                      titulo: 'Biomédicos con mayor carga',
                      icon:   Icons.person_outline,
                      color:  AppColors.primary,
                      items:  r.biomedicos,
                      label:  'incidencias',
                    ),
                    const SizedBox(height: 16),
                    _RankingCard(
                      titulo: 'Equipos con más fallas',
                      icon:   Icons.medical_services_outlined,
                      color:  AppColors.error,
                      items:  r.equiposFallas,
                      label:  'fallas',
                    ),
                    const SizedBox(height: 16),
                    _RankingCard(
                      titulo: 'Áreas con más incidencias',
                      icon:   Icons.location_on_outlined,
                      color:  AppColors.pending,
                      items:  r.areas,
                      label:  'casos',
                    ),
                    const SizedBox(height: 24),
                    Row(children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _exportando ? null : () => _exportar(true),
                          style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(vertical: 14)),
                          icon: const Icon(Icons.picture_as_pdf_outlined),
                          label: const Text('PDF'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _exportando ? null : () => _exportar(false),
                          style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.resolved,
                              side: const BorderSide(color: AppColors.resolved),
                              padding: const EdgeInsets.symmetric(vertical: 14)),
                          icon: const Icon(Icons.table_chart_outlined),
                          label: const Text('Excel'),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
      );
  }
}

class _KpiCard extends StatelessWidget {
  final String label, valor;
  final IconData icon;
  final Color color;
  const _KpiCard(this.label, this.valor, this.icon, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 6,
                offset: const Offset(0, 2))
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(valor,
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: color)),
                  Text(label,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 10),
                      maxLines: 2),
                ],
              ),
            ),
          ],
        ),
      );
}

class _RankingCard extends StatelessWidget {
  final String titulo, label;
  final IconData icon;
  final Color color;
  final List<RankItem> items;

  const _RankingCard({
    required this.titulo, required this.icon,
    required this.color,  required this.items, required this.label,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final maxVal = items.first.valor.toDouble();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 6,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Text(titulo,
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppColors.textPrimary)),
          ]),
          const SizedBox(height: 14),
          ...items.asMap().entries.map((e) {
            final i    = e.key;
            final item = e.value;
            final pct  = maxVal > 0 ? item.valor / maxVal : 0.0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: i == 0 ? color : color.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text('${i + 1}',
                          style: TextStyle(
                              color: i == 0 ? Colors.white : color,
                              fontSize: 10,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.nombre,
                            style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 3),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: pct,
                            backgroundColor: AppColors.divider,
                            color: color,
                            minHeight: 6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${item.valor} $label',
                      style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.bold)),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _STitle extends StatelessWidget {
  final String text;
  const _STitle(this.text);
  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 16,
          color: AppColors.textPrimary));
}
