import 'dart:io';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../state/app_store.dart';

class DueExcelService {
  /// বর্তমান ধার-দেনা প্রোফাইলের সব হিসাব .xlsx এক্সেল ফাইলে ডাউনলোড/শেয়ার করা
  static Future<bool> exportActiveProfile(AppStore store) async {
    try {
      final profile = store.dueProfiles.firstWhere(
        (p) => p.id == store.activeDueProfileId,
        orElse: () => store.dueProfiles.first,
      );
      final entries = store.activeProfileDues;
      final currency = store.activeDueCurrency;

      final excel = Excel.createExcel();

      // ১. লেনদেন শিট (এই শিটেই নতুন সারি যোগ করে আবার অ্যাপে ইমপোর্ট করা যাবে)
      const txSheetName = 'Transactions';
      const sumSheetName = 'Summary';
      excel.rename('Sheet1', txSheetName);
      final txSheet = excel[txSheetName];
      final sumSheet = excel[sumSheetName];

      txSheet.appendRow([
        TextCellValue('ID'),
        TextCellValue('Name'),
        TextCellValue('Type (পাওনা/দেনা/পরিশোধ)'),
        TextCellValue('Amount ($currency)'),
        TextCellValue('Date (YYYY-MM-DD)'),
        TextCellValue('Method'),
        TextCellValue('Note'),
        TextCellValue('Status'),
      ]);

      // প্রতিটি ধার ও প্রতিটি পরিশোধ আলাদা সারিতে
      final Map<String, Map<String, dynamic>> personSummary = {};
      for (final d in entries) {
        final key = d.person.trim().toLowerCase();
        final serial = store.ensurePersonSerial(d.person);
        final prof = store.getPersonProfile(d.person);
        personSummary.putIfAbsent(
          key,
          () => {
            'id': '#$serial',
            'name': d.person.trim(),
            'phone': prof.phone,
            'rec': 0.0,
            'pay': 0.0,
            'paid': 0.0,
            'remRec': 0.0,
            'remPay': 0.0,
          },
        );
        final s = personSummary[key]!;
        final paidAmt = d.paid ? d.amount : d.paidAmount;
        if (d.type == 'payable') {
          s['pay'] = (s['pay'] as double) + d.amount;
          s['remPay'] = (s['remPay'] as double) + d.remaining;
        } else {
          s['rec'] = (s['rec'] as double) + d.amount;
          s['remRec'] = (s['remRec'] as double) + d.remaining;
        }
        s['paid'] = (s['paid'] as double) + paidAmt;

        txSheet.appendRow([
          TextCellValue('#$serial'),
          TextCellValue(d.person.trim()),
          TextCellValue(d.type == 'payable' ? 'দেনা' : 'পাওনা'),
          DoubleCellValue(d.amount),
          TextCellValue(d.date),
          TextCellValue(''),
          TextCellValue(d.note),
          TextCellValue('SAVED'),
        ]);

        for (final p in d.payments) {
          txSheet.appendRow([
            TextCellValue('#$serial'),
            TextCellValue(d.person.trim()),
            TextCellValue('পরিশোধ'),
            DoubleCellValue(p.amount),
            TextCellValue(p.date),
            TextCellValue(p.method),
            TextCellValue(p.note),
            TextCellValue('SAVED'),
          ]);
        }
      }

      // ২. ব্যক্তি অনুযায়ী সারাংশ শিট
      sumSheet.appendRow([
        TextCellValue('ID'),
        TextCellValue('Name'),
        TextCellValue('Phone'),
        TextCellValue('Total Receivable ($currency)'),
        TextCellValue('Total Payable ($currency)'),
        TextCellValue('Total Paid ($currency)'),
        TextCellValue('Current Balance ($currency)'),
        TextCellValue('Status'),
      ]);

      for (final s in personSummary.values) {
        final net = (s['remRec'] as double) - (s['remPay'] as double);
        final status = net > 0.005 ? 'পাওনা (পাবো)' : (net < -0.005 ? 'দেনা (দিবো)' : 'পরিশোধিত');
        sumSheet.appendRow([
          TextCellValue(s['id'] as String),
          TextCellValue(s['name'] as String),
          TextCellValue(s['phone'] as String),
          DoubleCellValue(s['rec'] as double),
          DoubleCellValue(s['pay'] as double),
          DoubleCellValue(s['paid'] as double),
          DoubleCellValue(net.abs()),
          TextCellValue(status),
        ]);
      }

      final bytes = excel.encode();
      if (bytes == null) return false;

      final dir = await getTemporaryDirectory();
      final safeProf = profile.name.replaceAll(RegExp(r'[^\w\u0980-\u09FF]+'), '_');
      final file = File('${dir.path}/${safeProf}_dues_${store.todayStr()}.xlsx');
      await file.writeAsBytes(bytes, flush: true);

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')],
        text: '${profile.name} — ধার-দেনার এক্সেল শিট (${store.todayStr()})',
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// এক্সেল (.xlsx) ফাইল থেকে নতুন ধার, দেনা বা পরিশোধ বর্তমান প্রোফাইলে ইমপোর্ট করা
  static Future<String?> importIntoActiveProfile(AppStore store) async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
      );
      if (picked == null || picked.files.single.path == null) return null;

      final bytes = await File(picked.files.single.path!).readAsBytes();
      final excel = Excel.decodeBytes(bytes);
      if (excel.tables.isEmpty) return '❌ এক্সেল ফাইলে কোনো ডেটা পাওয়া যায়নি।';

      final sheet = excel.tables['Transactions'] ?? excel.tables.values.first;
      if (sheet.rows.length <= 1) return '❌ এক্সেল শিটে নতুন কোনো সারি নেই।';

      int addedDues = 0;
      int addedPayments = 0;
      int skipped = 0;

      for (int i = 1; i < sheet.rows.length; i++) {
        final row = sheet.rows[i];
        if (row.isEmpty) continue;

        String cellStr(int idx) {
          if (idx >= row.length) return '';
          final v = row[idx]?.value;
          return v == null ? '' : v.toString().trim();
        }

        // কলাম অটো-ডিটেকশন: যদি প্রথম কলাম #101 বা সংখ্যা হয়, তবে col 1 = Name; নাহলে col 0 = Name
        final c0 = cellStr(0);
        final hasIdCol = c0.startsWith('#') || RegExp(r'^\d+$').hasMatch(c0) || (cellStr(1).isNotEmpty && _parseAmount(cellStr(3)) > 0);

        final name = hasIdCol ? cellStr(1) : cellStr(0);
        final rawType = (hasIdCol ? cellStr(2) : cellStr(1)).toLowerCase();
        final amount = _parseAmount(hasIdCol ? cellStr(3) : cellStr(2));
        final rawDate = hasIdCol ? cellStr(4) : cellStr(3);
        final method = hasIdCol ? cellStr(5) : cellStr(4);
        final note = hasIdCol ? cellStr(6) : cellStr(5);
        final status = (hasIdCol ? cellStr(7) : cellStr(6)).toUpperCase();

        if (status == 'SAVED') {
          skipped++;
          continue;
        }
        if (name.isEmpty || amount <= 0) continue;

        final date = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(rawDate) ? rawDate : store.todayStr();

        final isPayment = rawType.contains('পরিশোধ') ||
            rawType.contains('pay') && !rawType.contains('payable') ||
            rawType.contains('paid') ||
            rawType.contains('জমা');

        if (isPayment) {
          final currentNet = store.personNetRemaining(name);
          final targetType = currentNet < 0 ? 'payable' : 'receivable';
          store.payPersonTotalFifo(
            name,
            targetType,
            amount,
            method.isNotEmpty ? method : 'নগদ',
            note,
            date: date,
          );
          addedPayments++;
        } else {
          final isPayable = rawType.contains('দেনা') || rawType.contains('payable') || rawType.contains('দিবো');
          store.addDue(
            type: isPayable ? 'payable' : 'receivable',
            person: name,
            amount: amount,
            note: note,
            date: date,
          );
          addedDues++;
        }
      }

      if (addedDues == 0 && addedPayments == 0) {
        return skipped > 0
            ? 'ℹ️ নতুন কোনো সারি পাওয়া যায়নি ($skippedটি পুরনো এন্ট্রি আগে থেকেই সেভ আছে)।'
            : '⚠️ এক্সেল ফাইল থেকে কোনো নতুন হিসাব পড়া যায়নি।';
      }
      return '✅ সফল! $addedDuesটি নতুন ধার-দেনা ও $addedPaymentsটি পরিশোধ যুক্ত হয়েছে।';
    } catch (_) {
      return '❌ এক্সেল ফাইলটি পড়া যায়নি। সঠিক .xlsx ফাইল সিলেক্ট করুন।';
    }
  }

  static double _parseAmount(String raw) {
    final clean = raw.replaceAll(RegExp(r'[^0-9.\-]'), '');
    return double.tryParse(clean) ?? 0;
  }
}
