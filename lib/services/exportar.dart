import 'dart:convert';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

/// Una tabla del reporte: se exporta igual a PDF y a Excel.
class TablaReporte {
  final String titulo;
  final List<String> columnas;
  final List<List<String>> filas;
  const TablaReporte(this.titulo, this.columnas, this.filas);
}

/// Exportación de reportes a PDF y a Excel (archivo .csv que Excel abre
/// directamente). En el celular se abre el menú del sistema para guardarlo
/// (Descargas, Drive) o enviarlo (WhatsApp, correo...).
class Exportar {
  Exportar._();

  static String fecha(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  static String nombreArchivo(String base, DateTime d, String ext) =>
      '${base}_${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}.$ext';

  // La fuente estándar del PDF (Helvetica) cubre tildes y ñ, pero no los
  // guiones largos ni otros símbolos Unicode.
  static String _latin1(String s) => s
      .replaceAll(RegExp(r'[–—]'), '-')
      .replaceAll(RegExp(r'[^\x00-\xFF]'), '');

  // ── PDF ─────────────────────────────────────────────────────────────
  static Future<Uint8List> pdf(
    String titulo,
    DateTime generado,
    List<TablaReporte> tablas,
  ) {
    const azul = PdfColor.fromInt(0xFF0D2D6C);
    final doc = pw.Document(title: titulo, author: 'MedControl');
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (_) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: azul, width: 2)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                _latin1(titulo),
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                  color: azul,
                ),
              ),
              pw.Text(
                'Generado: ${fecha(generado)}',
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
          ),
        ),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
          ),
        ),
        build: (_) => [
          for (final t in tablas) ...[
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
              child: pw.Text(
                _latin1(t.titulo),
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: azul,
                ),
              ),
            ),
            if (t.filas.isEmpty)
              pw.Text(
                'Sin datos',
                style: const pw.TextStyle(color: PdfColors.grey600),
              )
            else
              pw.TableHelper.fromTextArray(
                headers: t.columnas.map(_latin1).toList(),
                data: [for (final f in t.filas) f.map(_latin1).toList()],
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                  fontSize: t.columnas.length > 4 ? 9 : 10,
                ),
                headerDecoration: const pw.BoxDecoration(color: azul),
                cellStyle: pw.TextStyle(
                  fontSize: t.columnas.length > 4 ? 8.5 : 10,
                ),
              ),
          ],
        ],
      ),
    );
    return doc.save();
  }

  // ── Excel (CSV) ─────────────────────────────────────────────────────
  /// CSV con BOM UTF-8 (para que Excel muestre bien las tildes) y separador
  /// ';' (el que usa Excel en configuración regional de español).
  static Uint8List excel(
    String titulo,
    DateTime generado,
    List<TablaReporte> tablas,
  ) {
    String celda(String v) {
      final s = v.replaceAll('"', '""');
      return RegExp(r'[;"\n\r]').hasMatch(s) ? '"$s"' : s;
    }

    final b = StringBuffer()
      ..writeln(celda(titulo))
      ..writeln('Generado;${fecha(generado)}');
    for (final t in tablas) {
      b
        ..writeln()
        ..writeln(celda(t.titulo))
        ..writeln(t.columnas.map(celda).join(';'));
      for (final f in t.filas) {
        b.writeln(f.map(celda).join(';'));
      }
    }
    return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(b.toString())]);
  }

  // ── Compartir / guardar ─────────────────────────────────────────────
  static Future<void> compartirPdf(
    String titulo,
    String base,
    DateTime generado,
    List<TablaReporte> tablas,
  ) async {
    final bytes = await pdf(titulo, generado, tablas);
    await Printing.sharePdf(
      bytes: bytes,
      filename: nombreArchivo(base, generado, 'pdf'),
    );
  }

  static Future<void> compartirExcel(
    String titulo,
    String base,
    DateTime generado,
    List<TablaReporte> tablas,
  ) async {
    final nombre = nombreArchivo(base, generado, 'csv');
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(excel(titulo, generado, tablas), mimeType: 'text/csv'),
        ],
        fileNameOverrides: [nombre],
        subject: titulo,
      ),
    );
  }
}
