import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../config/app_colors.dart';
import '../../models/instalacion.dart';
import '../../widgets/foto_remota.dart';
import '../../widgets/status_chip.dart';
import 'detalle_instalacion_screen.dart';
import 'registrar_instalacion_screen.dart';

/// Quién mira el módulo: define qué se ve y qué se puede hacer.
enum ModoInstalaciones {
  biomedico, // registra y ve todas; corrige las suyas rechazadas
  admin,     // aprueba o rechaza
  enfermera, // solo consulta las aprobadas
}

// ═══════════════════════════════════════════════════════════════════════
//  INSTALACIONES — lista compartida por biomédico, administrador y
//  enfermera.
// ═══════════════════════════════════════════════════════════════════════
class InstalacionesScreen extends StatefulWidget {
  final ModoInstalaciones modo;
  const InstalacionesScreen({super.key, required this.modo});

  @override
  State<InstalacionesScreen> createState() => _InstalacionesScreenState();
}

class _InstalacionesScreenState extends State<InstalacionesScreen> {
  String _q = '';
  late String _filtro =
      widget.modo == ModoInstalaciones.admin ? Instalacion.pendiente : 'Todas';

  static const _filtros = [
    'Todas', Instalacion.pendiente, Instalacion.aprobada, Instalacion.rechazada,
  ];

  bool get _soloLectura => widget.modo == ModoInstalaciones.enfermera;

  // La enfermera solo puede leer las aprobadas (lo exigen las reglas).
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = _soloLectura
      ? FirebaseFirestore.instance
          .collection('instalaciones')
          .where('estado', isEqualTo: Instalacion.aprobada)
          .snapshots()
      : FirebaseFirestore.instance.collection('instalaciones').snapshots();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: Text(
            widget.modo == ModoInstalaciones.admin
                ? 'Aprobar instalaciones'
                : 'Instalaciones',
            style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      floatingActionButton: widget.modo == ModoInstalaciones.biomedico
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const RegistrarInstalacionScreen()),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Registrar instalación'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              onChanged: (v) => setState(() => _q = v.toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Buscar equipo, hospital, servicio o serie...',
                prefixIcon: const Icon(Icons.search,
                    color: AppColors.textSecondary),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none),
              ),
            ),
          ),
          if (!_soloLectura)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                children: [
                  for (final f in _filtros)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f),
                        selected: _filtro == f,
                        onSelected: (_) => setState(() => _filtro = f),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) {
                  return const _Vacio(Icons.cloud_off_rounded,
                      'No se pudieron cargar las instalaciones');
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final lista = snap.data!.docs
                    .map(Instalacion.fromFirestore)
                    .where(_coincide)
                    .toList()
                  // Ordenar en el cliente para no requerir índices.
                  ..sort((a, b) => (b.fechaRegistro ?? DateTime.now())
                      .compareTo(a.fechaRegistro ?? DateTime.now()));
                if (lista.isEmpty) {
                  return _Vacio(
                    Icons.home_repair_service_outlined,
                    _soloLectura
                        ? 'Aún no hay instalaciones aprobadas'
                        : 'No hay instalaciones${_filtro == 'Todas' ? '' : ' en "$_filtro"'}',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: lista.length,
                  itemBuilder: (_, i) => _Tarjeta(
                    inst: lista[i],
                    mostrarEstado: !_soloLectura,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DetalleInstalacionScreen(
                            instalacionId: lista[i].id, modo: widget.modo),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  bool _coincide(Instalacion i) {
    if (!_soloLectura && _filtro != 'Todas' && i.estado != _filtro) {
      return false;
    }
    if (_q.isEmpty) return true;
    return '${i.equipo} ${i.marca} ${i.modelo} ${i.serie} ${i.hospital} ${i.servicio}'
        .toLowerCase()
        .contains(_q);
  }
}

class _Tarjeta extends StatelessWidget {
  final Instalacion inst;
  final bool mostrarEstado;
  final VoidCallback onTap;
  const _Tarjeta(
      {required this.inst, required this.mostrarEstado, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final mia = inst.registradoPor == FirebaseAuth.instance.currentUser?.uid;
    final f = inst.fechaInstalacion;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: inst.fotos.isEmpty
                    ? Container(
                        width: 64,
                        height: 64,
                        color: AppColors.surfaceVariant,
                        child: const Icon(Icons.medical_services_outlined,
                            color: AppColors.primary))
                    : FotoRemota(inst.fotos.first, width: 64, height: 64),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(inst.equipo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text('${inst.marca} · ${inst.modelo} · S/N ${inst.serie}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: AppColors.textSecondary, fontSize: 12)),
                    Text('${inst.hospital} — ${inst.servicio}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: AppColors.textSecondary, fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(
                        'Instalado: ${f.day.toString().padLeft(2, '0')}/'
                        '${f.month.toString().padLeft(2, '0')}/${f.year}'
                        '${mia ? ' · registrada por ti' : ''}',
                        style: const TextStyle(
                            color: AppColors.textLight, fontSize: 11)),
                  ],
                ),
              ),
              if (mostrarEstado) ...[
                const SizedBox(width: 8),
                StatusChip(estado: inst.estado, small: true),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Vacio extends StatelessWidget {
  final IconData icon;
  final String texto;
  const _Vacio(this.icon, this.texto);

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 72, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(texto,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary)),
          ],
        ),
      );
}
