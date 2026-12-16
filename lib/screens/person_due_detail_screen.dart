import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../models/finance_models.dart';
import '../services/person_pdf_service.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';
import '../widgets/due_receipt_dialog.dart';
import '../widgets/person_avatar.dart';

class _TimelineEvent {
  final bool isPayment;
  final String date;
  final int sortTie;
  final double amount;
  final String dueType; // 'receivable' | 'payable'
  final String title;
  final String subtitle;
  final DueEntry due;
  final int? paymentIndex;
  final DuePayment? payment;
  double runningNet = 0;

  _TimelineEvent({
    required this.isPayment,
    required this.date,
    required this.sortTie,
    required this.amount,
    required this.dueType,
    required this.title,
    required this.subtitle,
    required this.due,
    this.paymentIndex,
    this.payment,
  });
}

class PersonDueDetailScreen extends StatelessWidget {
  final AppStore store;
  final String personName;

  const PersonDueDetailScreen({
    super.key,
    required this.store,
    required this.personName,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final targetLower = personName.trim().toLowerCase();
        final entries = store.activeProfileDues
            .where((d) => d.person.trim().toLowerCase() == targetLower)
            .toList();

        double totalRecLoan = 0;
        double totalRecPaid = 0;
        double totalPayLoan = 0;
        double totalPayPaid = 0;

        for (final d in entries) {
          final paidAmt = d.paid ? d.amount : d.paidAmount;
          if (d.type == 'payable') {
            totalPayLoan += d.amount;
            totalPayPaid += paidAmt;
          } else {
            totalRecLoan += d.amount;
            totalRecPaid += paidAmt;
          }
        }

        final remRec = (totalRecLoan - totalRecPaid).clamp(0.0, double.infinity);
        final remPay = (totalPayLoan - totalPayPaid).clamp(0.0, double.infinity);
        final netRem = remRec - remPay; // >0 = আপনি পাবেন, <0 = আপনি দিবেন
        final totalLoan = totalRecLoan + totalPayLoan;
        final totalPaid = totalRecPaid + totalPayPaid;
        final primaryType = netRem < 0 ? 'payable' : 'receivable';
        final primaryRemaining = primaryType == 'payable' ? remPay : remRec;

        // প্রতিটি ধার এবং প্রতিটি পরিশোধকে আলাদা আলাদা ইভেন্ট হিসেবে সাজানো
        final List<_TimelineEvent> events = [];
        int tie = 0;
        for (final d in entries) {
          final isPay = d.type == 'payable';
          events.add(_TimelineEvent(
            isPayment: false,
            date: d.date,
            sortTie: tie++,
            amount: d.amount,
            dueType: d.type,
            title: isPay ? 'ধার নেওয়া হয়েছে (দেনা)' : 'ধার দেওয়া হয়েছে (পাওনা)',
            subtitle: d.note.isNotEmpty ? d.note : 'মূল ধার এন্ট্রি',
            due: d,
          ));

          if (d.payments.isNotEmpty) {
            for (int i = 0; i < d.payments.length; i++) {
              final p = d.payments[i];
              events.add(_TimelineEvent(
                isPayment: true,
                date: p.date,
                sortTie: tie++,
                amount: p.amount,
                dueType: d.type,
                title: isPay ? 'দেনা পরিশোধ করা হয়েছে' : 'টাকা ফেরত পাওয়া গেছে',
                subtitle: p.note.isNotEmpty ? '${p.method} • ${p.note}' : 'মাধ্যম: ${p.method}',
                due: d,
                paymentIndex: i,
                payment: p,
              ));
            }
          } else if (d.paid && d.amount > 0) {
            // পুরনো ডেটা যেখানে payments লিস্ট ছিল না কিন্তু paid=true ছিল
            events.add(_TimelineEvent(
              isPayment: true,
              date: d.date,
              sortTie: tie++,
              amount: d.amount,
              dueType: d.type,
              title: isPay ? 'দেনা সম্পূর্ণ পরিশোধ' : 'সম্পূর্ণ ফেরত পাওয়া গেছে',
              subtitle: 'সম্পূর্ণ পরিশোধিত',
              due: d,
            ));
          }
        }

        // পুরনো থেকে নতুন সাজিয়ে রানিং ব্যালেন্স (জের) হিসাব করা
        events.sort((a, b) {
          final cmp = a.date.compareTo(b.date);
          if (cmp != 0) return cmp;
          if (a.isPayment != b.isPayment) return a.isPayment ? 1 : -1;
          return a.sortTie.compareTo(b.sortTie);
        });

        double running = 0;
        for (final ev in events) {
          final sign = ev.dueType == 'payable' ? -1.0 : 1.0;
          if (ev.isPayment) {
            running -= sign * ev.amount;
          } else {
            running += sign * ev.amount;
          }
          ev.runningNet = running;
        }

        // সর্বশেষ লেনদেন উপরে দেখাতে উল্টে দেওয়া
        final displayEvents = events.reversed.toList();
        final preset = accentPresetFor(store.activeColor);
        final isDark = isDarkThemeMode(store.activeTheme);
        final prof = store.getPersonProfile(personName);
        final avatarColor = netRem >= 0 ? const Color(0xFF10B981) : const Color(0xFFF43F5E);

        return AppBackground(
          themeMode: store.activeTheme,
          accentKey: store.activeColor,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              title: Row(
                children: [
                  PersonAvatar(
                    store: store,
                    personName: personName,
                    radius: 17,
                    accentColor: avatarColor,
                    onTap: () => showEditPersonProfileSheet(context, store, personName),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => showEditPersonProfileSheet(context, store, personName),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  personName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: avatarColor.withAlpha(28),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: Text(
                                  '#${store.ensurePersonSerial(personName)}',
                                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: avatarColor),
                                ),
                              ),
                            ],
                          ),
                          if (prof.phone.isNotEmpty)
                            Text(
                              prof.phone,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                if (prof.phone.isNotEmpty)
                  IconButton(
                    tooltip: 'WhatsApp মেসেজ',
                    onPressed: () {
                      final remStr = store.formatAmount(netRem.abs(), section: 'dues');
                      openWhatsAppChat(
                        prof.phone,
                        message: 'আসসালামু আলাইকুম $personName, আপনার বর্তমান বাকি: $remStr।',
                      );
                    },
                    icon: const Icon(Icons.chat_rounded, size: 20, color: Color(0xFF25D366)),
                  ),
                IconButton(
                  tooltip: 'প্রোফাইল (ছবি ও নম্বর)',
                  onPressed: () => showEditPersonProfileSheet(context, store, personName),
                  icon: const Icon(Icons.person_outline_rounded, size: 21),
                ),
                IconButton(
                  tooltip: 'রসিদ / হিসাব শেয়ার',
                  onPressed: () => _showShareOptions(context, totalLoan, totalPaid, netRem, displayEvents),
                  icon: const Icon(Icons.share_rounded, size: 20),
                ),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
              children: [
                // ১. প্রিমিয়াম সামারি কার্ড (মোট ধার | মোট পরিশোধ | বর্তমান বাকি)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [preset.color, preset.deep],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: preset.color.withAlpha(70),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            netRem > 0.005
                                ? 'বর্তমান বাকি (আপনি পাবেন)'
                                : netRem < -0.005
                                    ? 'বর্তমান বাকি (আপনি দিবেন)'
                                    : 'সব হিসাব পরিশোধিত ✓',
                            style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(32),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${displayEvents.length}টি এন্ট্রি',
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      MoneyDisplay(
                        primaryText: store.formatAmount(netRem.abs(), section: 'dues'),
                        bdtSubText: store.bdtSubtitle(netRem.abs(), section: 'dues'),
                        primaryStyle: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w800),
                        subStyle: TextStyle(color: Colors.white.withAlpha(210), fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: Colors.black.withAlpha(48),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('মোট ধার', style: TextStyle(color: Colors.white70, fontSize: 10.5)),
                                  const SizedBox(height: 2),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      store.formatAmount(totalLoan, section: 'dues'),
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(width: 1, height: 26, color: Colors.white24),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('মোট পরিশোধ', style: TextStyle(color: Colors.white70, fontSize: 10.5)),
                                  const SizedBox(height: 2),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      store.formatAmount(totalPaid, section: 'dues'),
                                      style: const TextStyle(color: Color(0xFF6EE7B7), fontWeight: FontWeight.w800, fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // ২. অ্যাকশন বাটন (+ নতুন ধার | ✓ পরিশোধ লিখুন)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _showAddOrEditLoanSheet(context, prefillType: primaryType),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('নতুন ধার', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: primaryRemaining > 0.005
                            ? () => _showPaySheet(context, primaryType, primaryRemaining)
                            : null,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                        label: const Text('পরিশোধ লিখুন', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('📜 আলাদা আলাদা হিসাবের তালিকা', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                    Text(
                      'ট্যাপ করে এডিট/মুছুন',
                      style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.black45),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                if (displayEvents.isEmpty)
                  GlassCard(
                    themeMode: store.activeTheme,
                    padding: const EdgeInsets.all(24),
                    child: const Center(child: Text('এই ব্যক্তির কোনো এন্ট্রি নেই।')),
                  )
                else
                  ...displayEvents.map((ev) => _buildTimelineTile(context, ev, isDark)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTimelineTile(BuildContext context, _TimelineEvent ev, bool isDark) {
    final isPayment = ev.isPayment;
    final isPayable = ev.dueType == 'payable';
    final Color badgeColor = isPayment
        ? const Color(0xFF0EA5E9) // পরিশোধের জন্য পরিষ্কার নীল
        : (isPayable ? const Color(0xFFF43F5E) : const Color(0xFF10B981));
    final String signStr = isPayment ? '−' : '+';

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        themeMode: store.activeTheme,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        borderRadius: 16,
        borderColor: isPayment ? const Color(0xFF0EA5E9).withAlpha(90) : null,
        onTap: () {
          if (isPayment) {
            if (ev.paymentIndex != null && ev.payment != null) {
              _showEditPaymentSheet(context, ev.due, ev.paymentIndex!, ev.payment!);
            }
          } else {
            _showLoanActionsSheet(context, ev.due);
          }
        },
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: badgeColor.withAlpha(32),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isPayment
                    ? Icons.check_circle_rounded
                    : (isPayable ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded),
                color: badgeColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ev.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${ev.date} • ${ev.subtitle}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '$signStr${store.formatAmount(ev.amount, section: 'dues')}',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: badgeColor),
                  ),
                ),
                const SizedBox(height: 2),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    'বাকি: ${store.formatAmount(ev.runningNet.abs(), section: 'dues')}',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white54 : Colors.black45,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showShareOptions(
    BuildContext context,
    double totalLoan,
    double totalPaid,
    double netRem,
    List<_TimelineEvent> events,
  ) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.image_outlined, color: Color(0xFF10B981)),
                title: const Text('JPEG রসিদ ছবি শেয়ার করুন', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('সর্বশেষ লেনদেন ও বর্তমান বাকি সহ প্রফেশনাল রসিদ'),
                onTap: () {
                  Navigator.pop(ctx);
                  final latest = events.isNotEmpty ? events.first : null;
                  final txAmt = latest?.amount ?? 0;
                  final isPay = latest?.isPayment ?? false;
                  final dueType = latest?.dueType ?? (netRem < 0 ? 'payable' : 'receivable');
                  final sign = dueType == 'payable' ? -1.0 : 1.0;
                  final prevNet = latest == null
                      ? netRem
                      : (isPay ? netRem + sign * txAmt : netRem - sign * txAmt);
                  showDueReceiptDialog(
                    context,
                    store: store,
                    personName: personName,
                    personSerial: store.ensurePersonSerial(personName),
                    isPayment: isPay,
                    dueType: dueType,
                    txAmount: txAmt,
                    previousNet: prevNet,
                    currentNet: netRem,
                    date: latest?.date ?? store.todayStr(),
                    method: latest?.payment?.method ?? '',
                    note: latest?.payment?.note ?? latest?.due.note ?? '',
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFF43F5E)),
                title: const Text('PDF পাসবুক / স্টেটমেন্ট শেয়ার করুন', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('প্রিন্ট বা হোয়াটসঅ্যাপে পাঠানোর জন্য প্রফেশনাল A4 PDF'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final prof = store.getPersonProfile(personName);
                  final ordered = events.reversed.toList();
                  final rows = ordered.map((ev) {
                    final typeLabel = ev.isPayment
                        ? (ev.dueType == 'payable' ? 'Payment Paid' : 'Payment Received')
                        : (ev.dueType == 'payable' ? 'Loan (Payable)' : 'Loan (Receivable)');
                    return PersonPdfRow(
                      date: ev.date,
                      type: typeLabel,
                      amount: ev.amount,
                      balance: ev.runningNet.abs(),
                      isPayment: ev.isPayment,
                    );
                  }).toList();
                  final ok = await PersonPdfService.exportAndShareStatement(
                    store: store,
                    personName: personName,
                    serialNumber: store.ensurePersonSerial(personName),
                    phone: prof.phone,
                    totalLoan: totalLoan,
                    totalPaid: totalPaid,
                    netRemaining: netRem,
                    rows: rows,
                  );
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('PDF তৈরি করতে সমস্যা হয়েছে।'), behavior: SnackBarBehavior.floating),
                    );
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.text_snippet_outlined),
                title: const Text('টেক্সট স্টেটমেন্ট শেয়ার করুন', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('সব লেনদেনের পূর্ণাঙ্গ তালিকা টেক্সট আকারে'),
                onTap: () {
                  Navigator.pop(ctx);
                  _shareStatement(totalLoan, totalPaid, netRem, events);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _shareStatement(double totalLoan, double totalPaid, double netRem, List<_TimelineEvent> events) {
    final buf = StringBuffer();
    buf.writeln('📒 হিসাবের বিবরণী — $personName');
    buf.writeln('মোট ধার: ${store.formatAmount(totalLoan, section: 'dues')}');
    buf.writeln('মোট পরিশোধ: ${store.formatAmount(totalPaid, section: 'dues')}');
    final status = netRem > 0.005 ? 'বাকি (পাবো)' : (netRem < -0.005 ? 'বাকি (দিবো)' : 'পরিশোধিত');
    buf.writeln('$status: ${store.formatAmount(netRem.abs(), section: 'dues')}');
    buf.writeln('');
    for (final ev in events) {
      final tag = ev.isPayment ? 'পরিশোধ (−)' : 'ধার (+)';
      buf.writeln('• ${ev.date} | $tag ${store.formatAmount(ev.amount, section: 'dues')} | জের: ${store.formatAmount(ev.runningNet.abs(), section: 'dues')}');
    }
    Share.share(buf.toString());
  }

  void _showLoanActionsSheet(BuildContext context, DueEntry due) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${due.date} • ${store.formatAmount(due.amount, section: 'dues')}',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              if (due.note.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(due.note, style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ],
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('ধার এডিট করুন'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showAddOrEditLoanSheet(context, existing: due);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
                title: const Text('ধার মুছে ফেলুন', style: TextStyle(color: Colors.redAccent)),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmDelete(context, 'এই ধারটি মুছে ফেলবেন?', () {
                    store.deleteDue(due.id);
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: const Text('ধার এন্ট্রি মুছে ফেলা হয়েছে'),
                          behavior: SnackBarBehavior.floating,
                          duration: const Duration(seconds: 5),
                          action: SnackBarAction(
                            label: '↩️ ফিরিয়ে আনুন',
                            onPressed: () => store.restoreDue(due),
                          ),
                        ),
                      );
                  });
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddOrEditLoanSheet(BuildContext context, {DueEntry? existing, String prefillType = 'receivable'}) {
    String type = existing?.type ?? prefillType;
    String date = existing?.date ?? store.todayStr();
    String dueDate = existing?.dueDate ?? '';
    bool syncToWallet = false;
    String wallet = 'ক্যাশ';
    final amtCtrl = TextEditingController(text: existing != null ? existing.amount.toString() : '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existing != null ? '$personName — ধার এডিট' : '$personName — নতুন ধার',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'receivable', label: Text('পাওনা (পাবো)')),
                  ButtonSegment(value: 'payable', label: Text('দেনা (দিবো)')),
                ],
                selected: {type},
                onSelectionChanged: (s) => setS(() => type = s.first),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amtCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'টাকার পরিমাণ', border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'নোট (ঐচ্ছিক)', border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: DateTime.tryParse(date) ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) {
                          setS(() => date = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
                        }
                      },
                      icon: const Icon(Icons.calendar_today, size: 15),
                      label: Text(date, style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: DateTime.tryParse(dueDate) ?? DateTime.now().add(const Duration(days: 7)),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) {
                          setS(() => dueDate = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
                        }
                      },
                      icon: const Icon(Icons.event_available_rounded, size: 15),
                      label: Text(
                        dueDate.isEmpty ? 'পরিশোধ তারিখ' : dueDate,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
              if (existing == null) ...[
                const SizedBox(height: 6),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('ওয়ালেটে অটো হিসাব রাখুন', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    type == 'payable' ? 'ওয়ালেটে আয় হিসেবে যোগ হবে' : 'ওয়ালেট থেকে খরচ হিসেবে বিয়োগ হবে',
                    style: const TextStyle(fontSize: 11),
                  ),
                  value: syncToWallet,
                  onChanged: (v) => setS(() => syncToWallet = v),
                ),
                if (syncToWallet) ...[
                  DropdownButtonFormField<String>(
                    value: wallet,
                    decoration: const InputDecoration(labelText: 'ওয়ালেট নির্বাচন', border: OutlineInputBorder(), isDense: true),
                    items: store.wallets.map((w) => DropdownMenuItem(value: w, child: Text(w))).toList(),
                    onChanged: (v) => setS(() => wallet = v ?? 'ক্যাশ'),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () {
                  final a = double.tryParse(amtCtrl.text.trim()) ?? 0;
                  if (a <= 0) return;
                  if (existing != null) {
                    store.updateDue(existing.copyWith(type: type, amount: a, note: noteCtrl.text.trim(), date: date, dueDate: dueDate));
                    Navigator.pop(ctx);
                  } else {
                    final prevNet = store.personNetRemaining(personName);
                    store.addDue(
                      type: type,
                      person: personName,
                      amount: a,
                      note: noteCtrl.text.trim(),
                      date: date,
                      dueDate: dueDate,
                      syncToWallet: syncToWallet,
                      wallet: wallet,
                    );
                    final curNet = store.personNetRemaining(personName);
                    Navigator.pop(ctx);
                    showDueReceiptDialog(
                      context,
                      store: store,
                      personName: personName,
                      personSerial: store.ensurePersonSerial(personName),
                      isPayment: false,
                      dueType: type,
                      txAmount: a,
                      previousNet: prevNet,
                      currentNet: curNet,
                      date: date,
                      note: noteCtrl.text.trim(),
                    );
                  }
                },
                child: Text(existing != null ? 'আপডেট করুন' : 'সেভ করুন'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPaySheet(BuildContext context, String type, double maxAmount) {
    final amtCtrl = TextEditingController(text: maxAmount.toStringAsFixed(2));
    final noteCtrl = TextEditingController();
    String method = 'নগদ';
    String date = store.todayStr();
    bool syncToWallet = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('$personName — পরিশোধ লিখুন', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text(
                'আংশিক বা সম্পূর্ণ যতটুকু পরিশোধ হয়েছে লিখুন — তালিকায় আলাদা এন্ট্রি হিসেবে যোগ হবে।',
                style: TextStyle(fontSize: 11.5, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amtCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'পরিশোধের পরিমাণ', border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: method,
                decoration: const InputDecoration(labelText: 'মাধ্যম', border: OutlineInputBorder(), isDense: true),
                items: const ['নগদ', 'বিকাশ', 'নগদ (অ্যাপ)', 'ব্যাংক']
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) => setS(() => method = v ?? 'নগদ'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'নোট (ঐচ্ছিক)', border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: DateTime.tryParse(date) ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null) {
                    setS(() => date = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
                  }
                },
                icon: const Icon(Icons.calendar_today, size: 16),
                label: Text('তারিখ: $date'),
              ),
              const SizedBox(height: 6),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('ওয়ালেটে অটো হিসাব রাখুন', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                subtitle: Text(
                  type == 'payable' ? 'নির্বাচিত মাধ্যম থেকে খরচ হিসেবে বিয়োগ হবে' : 'নির্বাচিত মাধ্যমে আয় হিসেবে যোগ হবে',
                  style: const TextStyle(fontSize: 11),
                ),
                value: syncToWallet,
                onChanged: (v) => setS(() => syncToWallet = v),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () {
                  final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                  if (amt <= 0) return;
                  final prevNet = store.personNetRemaining(personName);
                  store.payPersonTotalFifo(
                    personName,
                    type,
                    amt,
                    method,
                    noteCtrl.text.trim(),
                    date: date,
                    syncToWallet: syncToWallet,
                  );
                  final curNet = store.personNetRemaining(personName);
                  Navigator.pop(ctx);
                  showDueReceiptDialog(
                    context,
                    store: store,
                    personName: personName,
                    personSerial: store.ensurePersonSerial(personName),
                    isPayment: true,
                    dueType: type,
                    txAmount: amt,
                    previousNet: prevNet,
                    currentNet: curNet,
                    date: date,
                    method: method,
                    note: noteCtrl.text.trim(),
                  );
                },
                child: const Text('পরিশোধ সেভ করুন'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditPaymentSheet(BuildContext context, DueEntry due, int payIdx, DuePayment payment) {
    final amtCtrl = TextEditingController(text: payment.amount.toString());
    final noteCtrl = TextEditingController(text: payment.note);
    const methods = ['নগদ', 'বিকাশ', 'নগদ (অ্যাপ)', 'ব্যাংক'];
    String method = methods.contains(payment.method) ? payment.method : 'নগদ';
    String date = payment.date;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('পরিশোধ এন্ট্রি এডিট করুন', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              TextField(
                controller: amtCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'পরিশোধের পরিমাণ', border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: method,
                decoration: const InputDecoration(labelText: 'মাধ্যম', border: OutlineInputBorder(), isDense: true),
                items: methods.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                onChanged: (v) => setS(() => method = v ?? 'নগদ'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'নোট (ঐচ্ছিক)', border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: DateTime.tryParse(date) ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null) {
                    setS(() => date = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
                  }
                },
                icon: const Icon(Icons.calendar_today, size: 16),
                label: Text('তারিখ: $date'),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _confirmDelete(context, 'এই পরিশোধ এন্ট্রিটি মুছে ফেলবেন?', () => store.deleteDuePayment(due.id, payIdx));
                      },
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('মুছুন'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        final a = double.tryParse(amtCtrl.text.trim()) ?? 0;
                        if (a <= 0) return;
                        store.updateDuePayment(
                          due.id,
                          payIdx,
                          DuePayment(amount: a, date: date, method: method, note: noteCtrl.text.trim()),
                        );
                        Navigator.pop(ctx);
                      },
                      child: const Text('আপডেট'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, String msg, VoidCallback onConfirm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('মুছে ফেলার নিশ্চিতকরণ'),
        content: Text(msg),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('না')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              onConfirm();
              Navigator.pop(ctx);
            },
            child: const Text('হ্যাঁ, মুছুন'),
          ),
        ],
      ),
    );
  }
}
