import 'package:flutter/material.dart';
import '../models/finance_models.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';
import '../widgets/due_receipt_dialog.dart';

class LedgerScreen extends StatelessWidget {
  final AppStore store;

  const LedgerScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final txs = store.ledgerTransactions.where((t) => t.accountId == store.activeLedgerAccId).toList();
        final dep = txs.where((t) => t.type != 'withdraw').fold(0.0, (s, t) => s + t.amount);
        final wd = txs.where((t) => t.type == 'withdraw').fold(0.0, (s, t) => s + t.amount);
        final bal = dep - wd;

        return AppBackground(
          themeMode: store.activeTheme,
          accentKey: store.activeColor,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              title: const Text('📒 আমানত / চলমান খাতা', style: TextStyle(fontWeight: FontWeight.bold)),
              actions: [
                if (store.activeLedgerAccId.isNotEmpty)
                  IconButton(
                    tooltip: 'JPEG রসিদ শেয়ার',
                    onPressed: () {
                      final acc = store.ledgerAccounts.firstWhere(
                        (a) => a.id == store.activeLedgerAccId,
                        orElse: () => const LedgerAccount(id: '', name: 'আমানত খাতা'),
                      );
                      final latest = txs.isNotEmpty ? txs.first : null;
                      final isWd = latest?.type == 'withdraw';
                      final txAmt = latest?.amount ?? 0;
                      final prevBal = latest == null ? bal : (isWd ? bal + txAmt : bal - txAmt);
                      showDueReceiptDialog(
                        context,
                        store: store,
                        personName: acc.name,
                        isPayment: isWd,
                        dueType: isWd ? 'withdraw' : 'deposit',
                        txAmount: txAmt,
                        previousNet: prevBal,
                        currentNet: bal,
                        date: latest?.date ?? store.todayStr(),
                        note: latest?.note ?? '',
                        section: 'ledger',
                        customHeaderSubtitle: 'আমানত খাতা রসিদ',
                        customBadgeText: isWd ? '− উত্তোলন' : '+ জমা',
                        customTxLabel: isWd ? 'সর্বশেষ লেনদেন (উত্তোলন)' : 'সর্বশেষ লেনদেন (আমানত জমা)',
                        customPrevLabel: 'পূর্বের স্থিতি',
                        customBalanceLabel: 'বর্তমান মোট স্থিতি (ব্যালেন্স)',
                      );
                    },
                    icon: const Icon(Icons.share_rounded, size: 20),
                  ),
              ],
            ),
            floatingActionButton: store.activeLedgerAccId.isEmpty
                ? null
                : FloatingActionButton.extended(
                    onPressed: () => _showTxSheet(context),
                    icon: const Icon(Icons.add),
                    label: const Text('জমা / উত্তোলন'),
                  ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ...store.ledgerAccounts.map((acc) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(acc.name),
                              selected: acc.id == store.activeLedgerAccId,
                              onSelected: (_) => store.selectLedgerAccount(acc.id),
                            ),
                          )),
                      ActionChip(
                        label: const Text('+ নতুন খাতা'),
                        onPressed: () => _showNewAccountDialog(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (store.activeLedgerAccId.isEmpty)
                  GlassCard(
                    themeMode: store.activeTheme,
                    padding: const EdgeInsets.all(28),
                    child: const Center(child: Text('শুরু করতে "+ নতুন খাতা" বাটনে ট্যাপ করে একটি খাতা তৈরি করুন।')),
                  )
                else ...[
                  GlassCard(
                    themeMode: store.activeTheme,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('বর্তমান স্থিতি (ব্যালেন্স)', style: TextStyle(fontSize: 12, color: Colors.grey)),
                        const SizedBox(height: 4),
                        MoneyDisplay(
                          primaryText: store.formatAmount(bal, section: 'ledger'),
                          bdtSubText: store.bdtSubtitle(bal, section: 'ledger'),
                          primaryStyle: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: Theme.of(context).textTheme.bodyLarge?.color,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text('জমা: ${store.formatAmount(dep, section: 'ledger')}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF10B981))),
                              ),
                            ),
                            Expanded(
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text('উত্তোলন: ${store.formatAmount(wd, section: 'ledger')}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFF43F5E))),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (txs.isEmpty)
                    GlassCard(
                      themeMode: store.activeTheme,
                      padding: const EdgeInsets.all(24),
                      child: const Center(child: Text('এই খাতায় এখনো কোনো লেনদেন নেই।')),
                    )
                  else
                    ...txs.map((tx) {
                      final isWd = tx.type == 'withdraw';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: GlassCard(
                          themeMode: store.activeTheme,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          onTap: () => _showTxSheet(context, existing: tx),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(tx.note.isNotEmpty ? tx.note : (isWd ? 'উত্তোলন' : 'জমা'), style: const TextStyle(fontWeight: FontWeight.bold)),
                                    Text(tx.date, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                                  ],
                                ),
                              ),
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  '${isWd ? '-' : '+'}${store.formatAmount(tx.amount, section: 'ledger')}',
                                  style: TextStyle(fontWeight: FontWeight.w800, color: isWd ? const Color(0xFFF43F5E) : const Color(0xFF10B981)),
                                ),
                              ),
                              IconButton(
                                tooltip: 'এডিট',
                                onPressed: () => _showTxSheet(context, existing: tx),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                              ),
                              IconButton(
                                tooltip: 'মুছুন',
                                onPressed: () => _confirmDelete(context, tx),
                                icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _confirmDelete(BuildContext context, LedgerTx tx) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('লেনদেন মুছুন'),
        content: Text('আপনি কি ${store.formatAmount(tx.amount, section: 'ledger')} এন্ট্রিটি মুছে ফেলতে চান?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('না')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              store.deleteLedgerTx(tx.id);
              Navigator.pop(ctx);
            },
            child: const Text('হ্যাঁ, মুছুন'),
          ),
        ],
      ),
    );
  }

  void _showNewAccountDialog(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('নতুন আমানত খাতা'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(hintText: 'ব্যক্তি বা খাতার নাম')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                store.addLedgerAccount(ctrl.text.trim());
                Navigator.pop(ctx);
              }
            },
            child: const Text('তৈরি করুন'),
          ),
        ],
      ),
    );
  }

  void _showTxSheet(BuildContext context, {LedgerTx? existing}) {
    String type = existing?.type ?? 'deposit';
    final amtCtrl = TextEditingController(text: existing != null ? existing.amount.toString() : '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');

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
              Text(existing != null ? 'আমানত এডিট করুন' : 'জমা / উত্তোলন লিখুন', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'deposit', label: Text('জমা (+)')),
                  ButtonSegment(value: 'withdraw', label: Text('উত্তোলন (−)')),
                ],
                selected: {type},
                onSelectionChanged: (s) => setS(() => type = s.first),
              ),
              const SizedBox(height: 12),
              TextField(controller: amtCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'পরিমাণ', border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'বিবরণ / নোট', border: OutlineInputBorder())),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                  if (amt <= 0) return;
                  if (existing != null) {
                    store.updateLedgerTx(LedgerTx(
                      id: existing.id,
                      accountId: existing.accountId,
                      type: type,
                      amount: amt,
                      note: noteCtrl.text.trim(),
                      date: existing.date,
                    ));
                  } else {
                    final acc = store.ledgerAccounts.firstWhere(
                      (a) => a.id == store.activeLedgerAccId,
                      orElse: () => const LedgerAccount(id: '', name: 'আমানত খাতা'),
                    );
                    final existingTxs = store.ledgerTransactions.where((t) => t.accountId == store.activeLedgerAccId);
                    final prevBal = existingTxs.fold(0.0, (s, t) => s + (t.type == 'withdraw' ? -t.amount : t.amount));
                    final today = store.todayStr();
                    store.addLedgerTx(type, amt, noteCtrl.text, today);
                    final newBal = prevBal + (type == 'withdraw' ? -amt : amt);
                    Navigator.pop(ctx);
                    showDueReceiptDialog(
                      context,
                      store: store,
                      personName: acc.name,
                      isPayment: type == 'withdraw',
                      dueType: type,
                      txAmount: amt,
                      previousNet: prevBal,
                      currentNet: newBal,
                      date: today,
                      note: noteCtrl.text.trim(),
                      section: 'ledger',
                      customHeaderSubtitle: 'আমানত খাতা রসিদ',
                      customBadgeText: type == 'withdraw' ? '− উত্তোলন' : '+ জমা',
                      customTxLabel: type == 'withdraw' ? 'সর্বশেষ লেনদেন (উত্তোলন)' : 'সর্বশেষ লেনদেন (আমানত জমা)',
                      customPrevLabel: 'পূর্বের স্থিতি',
                      customBalanceLabel: 'বর্তমান মোট স্থিতি (ব্যালেন্স)',
                    );
                    return;
                  }
                  Navigator.pop(ctx);
                },
                child: Text(existing != null ? 'আপডেট করুন' : 'সেভ করুন'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
