import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/logging/boot_logger.dart';

/// Generates PDF documents and dispatches native print jobs on Windows and Android.
class PrintService {
  PrintService({required BootLogger logger}) : _logger = logger;

  final BootLogger _logger;

  Future<Uint8List> buildDiagnosticReportPdf({
    required String appName,
    required String platformSummary,
    required String networkSummary,
    required String diskSummary,
    required List<String> recentLogLines,
  }) async {
    final doc = pw.Document(title: '$appName Diagnostic Report');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) => <pw.Widget>[
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: <pw.Widget>[
                pw.Text(
                  '$appName — System Report',
                  style: pw.TextStyle(
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  DateTime.now().toUtc().toIso8601String(),
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          _kvRow('Platform', platformSummary),
          _kvRow('Connectivity', networkSummary),
          _kvRow('Storage', diskSummary),
          pw.SizedBox(height: 18),
          pw.Text(
            'Recent native_boot.log Entries',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: recentLogLines
                  .take(40)
                  .map(
                    (line) => pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 3),
                      child: pw.Text(
                        line,
                        style: pw.TextStyle(
                          font: pw.Font.courier(),
                          fontSize: 8.5,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );

    final bytes = await doc.save();
    _logger.log('PrintService', 'Generated PDF report (${bytes.length} bytes)');
    return bytes;
  }

  pw.Widget _kvRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.SizedBox(
            width: 110,
            child: pw.Text(
              label,
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
            ),
          ),
          pw.Expanded(
            child: pw.Text(value, style: const pw.TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }

  Future<String> savePdfToTemp(Uint8List pdfBytes, {String name = 'pixcar_report.pdf'}) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, name));
    await file.writeAsBytes(pdfBytes, flush: true);
    _logger.log('PrintService', 'Saved PDF to ${file.path}');
    return file.path;
  }

  Future<bool> printPdfBytes(
    Uint8List pdfBytes, {
    String jobName = 'pixcar_document',
  }) async {
    try {
      final result = await Printing.layoutPdf(
        name: jobName,
        onLayout: (PdfPageFormat format) async => pdfBytes,
      );
      _logger.log('PrintService', 'Print layout completed (submitted=$result)');
      return result;
    } catch (error, stackTrace) {
      _logger.error('PrintService', error, stackTrace);
      rethrow;
    }
  }

  Future<List<Printer>> listAvailablePrinters() async {
    try {
      final printers = await Printing.listPrinters();
      _logger.log('PrintService', 'Discovered ${printers.length} printers');
      return printers;
    } catch (error) {
      _logger.warn('PrintService', 'Printer enumeration unavailable: $error');
      return <Printer>[];
    }
  }
}
