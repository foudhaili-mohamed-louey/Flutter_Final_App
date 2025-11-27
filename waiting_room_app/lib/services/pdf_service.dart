import 'dart:io';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';

import '../models/medical_form.dart';

class PdfService {
  static Future<List<int>> generateMedicalFormPdf(MedicalForm form) async {
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Header(
              level: 0,
              child: pw.Text('Hospital Medical Form',
                  style: pw.TextStyle(
                      fontSize: 20, fontWeight: pw.FontWeight.bold))),
          pw.SizedBox(height: 8),
          pw.Text('Patient: ${form.name}', style: const pw.TextStyle(fontSize: 14)),
          pw.Text('Client ID: ${form.clientId}',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800)),
          pw.Divider(),
          pw.Text(
              'Date of Birth: ${form.dateDeNaissance?.toIso8601String() ?? ''}'),
          pw.SizedBox(height: 8),
          pw.Text('Blood Type: ${form.typeOfBlood ?? ''}'),
          pw.SizedBox(height: 8),
          pw.Text('Allergies:'),
          pw.Text(form.allergie ?? ''),
          pw.SizedBox(height: 8),
          pw.Divider(),
          pw.SizedBox(height: 20),
          pw.Text('Generated: ${DateTime.now().toLocal().toIso8601String()}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
        ],
      ),
    );

    return doc.save();
  }

  static Future<bool> savePdfToDownloads(
      String filename, List<int> bytes) async {
    try {
      Directory? downloads;

      try {
        downloads = await getDownloadsDirectory();
      } catch (_) {
        downloads = null;
      }

      downloads ??= await getApplicationDocumentsDirectory();

      final file = File('${downloads.path}/$filename');
      await file.writeAsBytes(bytes, flush: true);
      return true;
    } catch (e) {
      debugPrint('Error saving PDF: $e');
      return false;
    }
  }
}
