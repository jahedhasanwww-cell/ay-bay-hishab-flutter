import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../state/app_store.dart';

class PersonPdfRow {
  final String date;
  final String type;
  final double amount;
  final double balance;
  final bool isPayment;

  const PersonPdfRow({
    required this.date,
    required this.type,
    required this.amount,
    required this.balance,
    required this.isPayment,
  });
}

class PersonPdfService {
  static Future<bool> exportAndShareStatement({
    required AppStore store,
    required String personName,
    required int serialNumber,
    required String phone,
    required double totalLoan,
    required double totalPaid,
    required double netRemaining,
    required List<PersonPdfRow> rows,
  }) async {
    try {
      final cur = store.activeDueCurrency;
      final fmt = NumberFormat('#,##0.00', 'en_US');
      String money(double v) => '$cur ${fmt.format(v.abs())}';

      final pdf = pw.Document();
      final statusLabel = netRemaining > 0.005
          ? 'RECEIVABLE'
          : (netRemaining < -0.005 ? 'PAYABLE' : 'SETTLED');

      // ASCII-safe display name fallback for built-in Helvetica font
      final asciiName = personName.replaceAll(RegExp(r'[^\x20-\x7E]'), '').trim();
      final displayTitle = asciiName.isNotEmpty ? '$asciiName (#$serialNumber)' : 'Account #$serialNumber';

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          build: (ctx) => [
            // Header
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#0B1224'),
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'ACCOUNT STATEMENT',
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 16, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        displayTitle,
                        style: const pw.TextStyle(color: PdfColors.grey300, fontSize: 11),
                      ),
                      if (phone.isNotEmpty)
                        pw.Text(
                          'Phone: $phone',
                          style: const pw.TextStyle(color: PdfColors.grey400, fontSize: 10),
                        ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'Date: ${store.todayStr()}',
                        style: const pw.TextStyle(color: PdfColors.grey300, fontSize: 10),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: pw.BoxDecoration(
                          color: PdfColor.fromHex('#10B981'),
                          borderRadius: pw.BorderRadius.circular(6),
                        ),
                        child: pw.Text(
                          statusLabel,
                          style: pw.TextStyle(color: PdfColors.white, fontSize: 9, fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),

            // Summary cards
            pw.Row(
              children: [
                _summaryBox('Total Loan', money(totalLoan), '#334155'),
                pw.SizedBox(width: 8),
                _summaryBox('Total Paid', money(totalPaid), '#059669'),
                pw.SizedBox(width: 8),
                _summaryBox('Current Balance', money(netRemaining), '#0B1224'),
              ],
            ),
            pw.SizedBox(height: 16),

            // Ledger table
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 10),
              headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#1E293B')),
              cellStyle: const pw.TextStyle(fontSize: 9.5),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              headers: const ['#', 'Date', 'Type', 'Amount', 'Balance'],
              data: List.generate(rows.length, (i) {
                final r = rows[i];
                return [
                  '${i + 1}',
                  r.date,
                  r.type,
                  '${r.isPayment ? '-' : '+'} ${money(r.amount)}',
                  money(r.balance),
                ];
              }),
            ),
            pw.SizedBox(height: 18),
            pw.Divider(color: PdfColors.grey300),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  store.supportWhatsapp.isNotEmpty
                      ? 'WhatsApp Support: ${store.supportWhatsapp}'
                      : 'Thank you for your trust and business.',
                  style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
                ),
                pw.Text(
                  'Generated by Ay-Bay Hishab (Powered by Jahid)',
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
                ),
              ],
            ),
          ],
        ),
      );

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/statement_${serialNumber}_${store.todayStr()}.pdf');
      await file.writeAsBytes(await pdf.save());
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/pdf')],
        text: '$personName (#$serialNumber) — PDF Statement (${store.todayStr()})',
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static pw.Widget _summaryBox(String label, String value, String hexColor) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey300),
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
            pw.SizedBox(height: 3),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromHex(hexColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
