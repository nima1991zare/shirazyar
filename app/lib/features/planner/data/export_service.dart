import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../../../core/config/app_config.dart';
import '../../../data/local/app_database.dart';

class ExportService {
  const ExportService();

  Future<File> generatePdf({
    required List<PlanItemWithDestination> items,
    required String title,
  }) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => pw.Text(
          AppConfig.productName,
          style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
        ),
        build: (context) => [
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'شیراز را به سبک خودت تجربه کن — ${items.length} مقصد',
            style: const pw.TextStyle(fontSize: 12),
          ),
          pw.Divider(),
          ...items.map(
            (row) => pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 6),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    row.destination.nameFa,
                    style: pw.TextStyle(
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    '${row.destination.category} • ${row.item.explanation}',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'توضیح: اطلاعات عملیاتی نیازمند بررسی پیش از مراجعه است. این برنامه مسیریابی تخمینی با Haversine است.',
            style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
          ),
        ],
      ),
    );
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/shirazyar-itinerary.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  Future<void> sharePdf(File file) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: 'برنامه سفر شیراز‌یار'),
    );
  }

  Future<File> generateImagePlaceholder() async {
    // Text export as fallback when image rendering is not available.
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/shirazyar-itinerary.txt');
    await file.writeAsString('ShirazYar itinerary export');
    return file;
  }
}
