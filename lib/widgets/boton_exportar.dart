import 'package:flutter/material.dart';
import '../config/app_colors.dart';

/// Botón de la barra superior de los reportes: menú "PDF" / "Excel".
class BotonExportar extends StatelessWidget {
  final bool ocupado, habilitado;
  final VoidCallback onPdf, onExcel;
  const BotonExportar({
    super.key,
    required this.ocupado,
    required this.habilitado,
    required this.onPdf,
    required this.onExcel,
  });

  @override
  Widget build(BuildContext context) {
    if (ocupado) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
        ),
      );
    }
    return PopupMenuButton<bool>(
      enabled: habilitado,
      tooltip: 'Exportar',
      icon: const Icon(Icons.file_download_outlined, color: Colors.white),
      onSelected: (pdf) => pdf ? onPdf() : onExcel(),
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: true,
          child: ListTile(
            leading: Icon(
              Icons.picture_as_pdf_outlined,
              color: AppColors.error,
            ),
            title: Text('Exportar PDF'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem(
          value: false,
          child: ListTile(
            leading: Icon(
              Icons.table_chart_outlined,
              color: AppColors.resolved,
            ),
            title: Text('Exportar Excel'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }
}
