import 'package:flutter/material.dart';
import '../models/finance_models.dart';
import '../services/due_excel_service.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';
import 'ledger_screen.dart';
import '../widgets/due_receipt_dialog.dart';
import '../widgets/person_avatar.dart';
import 'person_due_detail_screen.dart';

class DuesScreen extends StatefulWidget {
  final AppStore store;

  const DuesScreen({super.key, required this.store});

  @override
  State<DuesScreen> createState() => _DuesScreenState();
}

class _DuesScreenState extends State<DuesScreen> {
  String _filter = 'all'; // all | receivable | payable | settled
  String _search = '';
  double _debtMonthlyBudget = 5000;
  String _debtStrategy = 'snowball';

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final isDark = isDarkThemeMode(store.activeTheme);
    final rec = store.activeProfileReceivable;
    final pay = store.activeProfilePayable;
    final net = rec - pay;

    // প্রতিটি ব্যক্তিকে একটি ফোল্ডার হিসেবে গ্রুপ করা
    final today = store.todayStr();
    final Map<String, Map<String, dynamic>> personMap = {};
    for (final d in store.activeProfileDues) {
      final key = d.person.trim().toLowerCase();
      if (key.isEmpty) continue;
      personMap.putIfAbsent(
        key,
        () => {
          'name': d.person.trim(),
          'recRem': 0.0,
          'payRem': 0.0,
          'entries': 0,
          'payments': 0,
          'overdue': 0,
          'lastDate': d.date,
        },
      );
      final p = personMap[key]!;
      if (!d.paid) {
        if (d.type == 'payable') {
          p['payRem'] = (p['payRem'] as double) + d.remaining;
        } else {
          p['recRem'] = (p['recRem'] as double) + d.remaining;
        }
        if (d.dueDate.isNotEmpty && d.dueDate.compareTo(today) < 0) {
          p['overdue'] = (p['overdue'] as int) + 1;
        }
      }
      p['entries'] = (p['entries'] as int) + 1;
      p['payments'] = (p['payments'] as int) + d.payments.length;
      if (d.date.compareTo(p['lastDate'] as String) > 0) {
        p['lastDate'] = d.date;
      }
    }

    final personList = personMap.values.where((p) {
      final pRec = p['recRem'] as double;
      final pPay = p['payRem'] as double;
      final pNet = pRec - pPay;
      final isSettled = pRec <= 0.005 && pPay <= 0.005;

      if (_filter == 'receivable' && pNet <= 0.005) return false;
      if (_filter == 'payable' && pNet >= -0.005) return false;
      if (_filter == 'settled' && !isSettled) return false;

      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        final name = (p['name'] as String);
        final prof = store.getPersonProfile(name);
        final ser = store.ensurePersonSerial(name);
        return name.toLowerCase().contains(q) ||
            '#$ser'.contains(q) ||
            '$ser'.contains(q) ||
            prof.phone.toLowerCase().contains(q);
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final aRem = (a['recRem'] as double) + (a['payRem'] as double);
        final bRem = (b['recRem'] as double) + (b['payRem'] as double);
        return bRem.compareTo(aRem);
      });

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 110),
      children: [
        // ১. প্রোফাইল চিপ সারি
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...store.dueProfiles.map((p) {
                final active = p.id == store.activeDueProfileId;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InputChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(p.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    selected: active,
                    onSelected: (_) => store.setActiveDueProfile(p.id),
                    onDeleted: (active && store.dueProfiles.length > 1)
                        ? () => _confirmDeleteProfile(context, store, p)
                        : null,
                  ),
                );
              }),
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: const Text('+ খাতা', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                onPressed: () => _showAddProfileDialog(context, store),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        // ১.৫ স্মার্ট প্রোফাইল টুলবার (এই প্রোফাইলের মুদ্রা ৳/﷼ + Excel ডাউনলোড + Excel এড + আমানত + প্ল্যানার)
        GlassCard(
          themeMode: store.activeTheme,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          borderRadius: 15,
          child: Row(
            children: [
              // প্রতি প্রোফাইলের আলাদা মুদ্রা সুইচ (৳ / ﷼)
              Container(
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withAlpha(14) : Colors.black.withAlpha(10),
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.all(2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _currencyMiniBtn(store, 'BDT', '৳'),
                    _currencyMiniBtn(store, 'SAR', '﷼'),
                  ],
                ),
              ),
              const Spacer(),
              // বাটন ১: Excel ডাউনলোড
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () async {
                  final ok = await DueExcelService.exportActiveProfile(store);
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('এক্সেল ফাইল তৈরি করতে সমস্যা হয়েছে।'), behavior: SnackBarBehavior.floating),
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withAlpha(28),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.download_rounded, size: 15, color: Color(0xFF10B981)),
                      SizedBox(width: 3),
                      Text('Excel', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF10B981))),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // বাটন ২: Excel ইমপোর্ট/এড
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () async {
                  final msg = await DueExcelService.importIntoActiveProfile(store);
                  if (msg != null && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF3B82F6).withAlpha(28),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.upload_file_rounded, size: 15, color: Color(0xFF3B82F6)),
                      SizedBox(width: 3),
                      Text('এড', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF3B82F6))),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                tooltip: 'আমানত খাতা',
                onPressed: () => Navigator.push(context, fastSlideRoute(LedgerScreen(store: store))),
                icon: const Icon(Icons.menu_book_rounded, size: 18),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                tooltip: 'ঋণ পরিশোধ পরিকল্পনা',
                onPressed: () => _showDebtPlannerSheet(context, store),
                icon: const Icon(Icons.analytics_outlined, size: 18),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // ২. কমপ্যাক্ট ৩-কলাম সামারি বার (পাওনা | দেনা | নিট) — কোনো অতিরিক্ত জায়গা নষ্ট নয়
        GlassCard(
          themeMode: store.activeTheme,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          borderRadius: 20,
          child: Row(
            children: [
              _summaryCol(
                label: 'পাবো (+)',
                amount: store.formatAmount(rec, section: 'dues'),
                sub: store.bdtSubtitle(rec, section: 'dues'),
                color: const Color(0xFF10B981),
                selected: _filter == 'receivable',
                onTap: () => setState(() => _filter = _filter == 'receivable' ? 'all' : 'receivable'),
              ),
              Container(width: 1, height: 34, color: isDark ? Colors.white12 : Colors.black12),
              _summaryCol(
                label: 'দিবো (−)',
                amount: store.formatAmount(pay, section: 'dues'),
                sub: store.bdtSubtitle(pay, section: 'dues'),
                color: const Color(0xFFF43F5E),
                selected: _filter == 'payable',
                onTap: () => setState(() => _filter = _filter == 'payable' ? 'all' : 'payable'),
              ),
              Container(width: 1, height: 34, color: isDark ? Colors.white12 : Colors.black12),
              _summaryCol(
                label: net >= 0 ? 'নিট পাবো' : 'নিট দিবো',
                amount: store.formatAmount(net.abs(), section: 'dues'),
                sub: store.bdtSubtitle(net.abs(), section: 'dues'),
                color: net >= 0 ? const Color(0xFF0EA5E9) : const Color(0xFFF43F5E),
                selected: _filter == 'all',
                onTap: () => setState(() => _filter = 'all'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // ৩. সার্চ + নতুন ধার-দেনা বাটন একসাথে কমপ্যাক্ট রো-তে
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (v) => setState(() => _search = v.trim()),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  hintText: 'নাম, #নম্বর বা মোবাইল খুঁজুন...',
                  hintStyle: const TextStyle(fontSize: 13),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  filled: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: () => _showAddDueSheet(context, store),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.add_rounded, size: 19),
              label: const Text('নতুন', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // ৪. ফিল্টার পিলস
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _filterPill('all', 'সব ব্যক্তি (${personMap.length})'),
              const SizedBox(width: 6),
              _filterPill('receivable', 'পাবো'),
              const SizedBox(width: 6),
              _filterPill('payable', 'দিবো'),
              const SizedBox(width: 6),
              _filterPill('settled', 'পরিশোধিত ✓'),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // ৫. ফোল্ডার-স্টাইল ব্যক্তি তালিকা (ক্লিক করলেই সেই ব্যক্তির পূর্ণাঙ্গ হিসাব খুলবে)
        if (personList.isEmpty)
          GlassCard(
            themeMode: store.activeTheme,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Column(
              children: [
                Icon(Icons.folder_shared_outlined, size: 40, color: isDark ? Colors.white38 : Colors.black26),
                const SizedBox(height: 8),
                const Text('এই তালিকায় কোনো ব্যক্তি নেই', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                const Text('উপরের "+ নতুন" বাটনে ট্যাপ করে ধার-দেনা যোগ করুন।', style: TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          )
        else
          ...personList.map((p) {
            final name = p['name'] as String;
            final pRec = p['recRem'] as double;
            final pPay = p['payRem'] as double;
            final pNet = pRec - pPay;
            final isSettled = pRec <= 0.005 && pPay <= 0.005;
            final totalEvents = (p['entries'] as int) + (p['payments'] as int);
            final prof = store.getPersonProfile(name);
            final Color color = isSettled
                ? Colors.grey
                : (pNet >= 0 ? const Color(0xFF10B981) : const Color(0xFFF43F5E));

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlassCard(
                themeMode: store.activeTheme,
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                borderRadius: 17,
                onTap: () {
                  Navigator.push(
                    context,
                    fastSlideRoute(PersonDueDetailScreen(store: store, personName: name)),
                  );
                },
                child: Row(
                  children: [
                    PersonAvatar(
                      store: store,
                      personName: name,
                      radius: 21,
                      accentColor: color,
                      onTap: () => showEditPersonProfileSheet(context, store, name),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: color.withAlpha(24),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: Text(
                                  '#${store.ensurePersonSerial(name)}',
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color),
                                ),
                              ),
                              if ((p['overdue'] as int) > 0) ...[
                                const SizedBox(width: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: Colors.redAccent.withAlpha(32),
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: const Text(
                                    'বকেয়া',
                                    style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.redAccent),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            prof.phone.isNotEmpty
                                ? '${prof.phone} • $totalEventsটি এন্ট্রি'
                                : (isSettled
                                    ? 'সম্পূর্ণ পরিশোধিত ✓ • $totalEventsটি এন্ট্রি'
                                    : '${pNet >= 0 ? 'আপনি পাবেন' : 'আপনি দিবেন'} • $totalEventsটি এন্ট্রি'),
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
                        MoneyDisplay(
                          alignment: CrossAxisAlignment.end,
                          primaryText: isSettled ? 'পরিশোধিত' : store.formatAmount(pNet.abs(), section: 'dues'),
                          bdtSubText: isSettled ? null : store.bdtSubtitle(pNet.abs(), section: 'dues'),
                          primaryStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: color),
                          subStyle: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: color.withAlpha(185)),
                        ),
                      ],
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, size: 20, color: isDark ? Colors.white38 : Colors.black38),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _currencyMiniBtn(AppStore store, String code, String symbol) {
    final active = store.activeDueCurrency == code;
    final accent = accentColorFor(store.activeColor);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => store.setDueProfileCurrency(store.activeDueProfileId, code),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          symbol,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: active ? Colors.white : Colors.grey,
          ),
        ),
      ),
    );
  }

  Widget _summaryCol({
    required String label,
    required String amount,
    required String? sub,
    required Color color,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Column(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: color,
                ),
              ),
              const SizedBox(height: 3),
              Directionality(
                textDirection: TextDirection.ltr,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    amount,
                    maxLines: 1,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: color),
                  ),
                ),
              ),
              if (sub != null) ...[
                const SizedBox(height: 1),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(sub, maxLines: 1, style: TextStyle(fontSize: 9.5, color: color.withAlpha(180))),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterPill(String key, String label) {
    final sel = _filter == key;
    return ChoiceChip(
      visualDensity: VisualDensity.compact,
      showCheckmark: false,
      label: Text(label, style: TextStyle(fontSize: 12, fontWeight: sel ? FontWeight.bold : FontWeight.w500)),
      selected: sel,
      onSelected: (_) => setState(() => _filter = key),
    );
  }

  void _showDebtPlannerSheet(BuildContext context, AppStore store) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final payables = store.activeProfileDues.where((d) => !d.paid && d.type == 'payable' && d.remaining > 0).toList();
          payables.sort((a, b) => _debtStrategy == 'snowball' ? a.remaining.compareTo(b.remaining) : b.remaining.compareTo(a.remaining));
          final total = payables.fold(0.0, (s, d) => s + d.remaining);
          final months = _debtMonthlyBudget > 0 ? (total / _debtMonthlyBudget).ceil() : 0;

          return Padding(
            padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('📉 ঋণ পরিশোধ পরিকল্পনা', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                if (payables.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('🎉 এই প্রোফাইলে কোনো অপরিশোধিত দেনা নেই!', style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold)),
                  )
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          initialValue: _debtMonthlyBudget.toStringAsFixed(0),
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'মাসিক বাজেট', border: OutlineInputBorder(), isDense: true),
                          onChanged: (v) {
                            final n = double.tryParse(v.trim());
                            if (n != null && n > 0) setS(() => _debtMonthlyBudget = n);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _debtStrategy,
                          decoration: const InputDecoration(labelText: 'পদ্ধতি', border: OutlineInputBorder(), isDense: true),
                          items: const [
                            DropdownMenuItem(value: 'snowball', child: Text('ছোট দেনা আগে')),
                            DropdownMenuItem(value: 'largest', child: Text('বড় দেনা আগে')),
                          ],
                          onChanged: (v) => setS(() => _debtStrategy = v ?? 'snowball'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'মোট দেনা: ${store.formatAmount(total, section: 'dues')} • আনুমানিক সময়: ~$months মাস',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  ...List.generate(payables.take(8).length, (i) {
                    final d = payables[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('${i + 1}. ${d.person}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              store.formatAmount(d.remaining, section: 'dues'),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFF43F5E)),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  void _confirmDeleteProfile(BuildContext context, AppStore store, DueProfile p) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('খাতা মুছুন'),
        content: Text('"${p.name}" খাতা ও এর সব ধার-দেনা মুছে ফেলবেন?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('না')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              store.deleteDueProfile(p.id);
              Navigator.pop(ctx);
            },
            child: const Text('হ্যাঁ, মুছুন'),
          ),
        ],
      ),
    );
  }

  void _showAddProfileDialog(BuildContext context, AppStore store) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('নতুন ধার-দেনার খাতা'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(hintText: 'যেমন: বিকাশের ধার, ব্যবসা')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                store.addDueProfile(ctrl.text.trim());
                Navigator.pop(ctx);
              }
            },
            child: const Text('যোগ করুন'),
          ),
        ],
      ),
    );
  }

  void _showAddDueSheet(BuildContext context, AppStore store) {
    String type = 'receivable';
    String date = store.todayStr();
    String dueDate = '';
    bool syncToWallet = false;
    String wallet = 'ক্যাশ';
    final personCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    // আগের ব্যক্তিদের নামের সাজেশন
    final existingNames = store.activeProfileDues.map((d) => d.person.trim()).where((n) => n.isNotEmpty).toSet().toList();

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
              const Text('নতুন ধার-দেনা যোগ করুন', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
                controller: personCtrl,
                decoration: const InputDecoration(labelText: 'ব্যক্তির নাম', border: OutlineInputBorder(), isDense: true),
              ),
              if (existingNames.isNotEmpty) ...[
                const SizedBox(height: 6),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: existingNames.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, i) => ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(existingNames[i], style: const TextStyle(fontSize: 11.5)),
                      onPressed: () => setS(() {
                        personCtrl.text = existingNames[i];
                        phoneCtrl.text = store.getPersonProfile(existingNames[i]).phone;
                      }),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'মোবাইল / WhatsApp নম্বর (ঐচ্ছিক)', border: OutlineInputBorder(), isDense: true),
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
              const SizedBox(height: 6),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('ওয়ালেটে অটো হিসাব রাখুন', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                subtitle: Text(
                  type == 'payable' ? 'ধার নিলে ওয়ালেটে আয় হিসেবে যোগ হবে' : 'ধার দিলে ওয়ালেট থেকে খরচ হিসেবে বিয়োগ হবে',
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
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () {
                  final p = personCtrl.text.trim();
                  final a = double.tryParse(amtCtrl.text.trim()) ?? 0;
                  if (p.isEmpty || a <= 0) return;
                  final prevNet = store.personNetRemaining(p);
                  if (phoneCtrl.text.trim().isNotEmpty) {
                    store.updatePersonProfile(p, phone: phoneCtrl.text.trim());
                  }
                  store.addDue(
                    type: type,
                    person: p,
                    amount: a,
                    note: noteCtrl.text.trim(),
                    date: date,
                    dueDate: dueDate,
                    syncToWallet: syncToWallet,
                    wallet: wallet,
                  );
                  final curNet = store.personNetRemaining(p);
                  Navigator.pop(ctx);
                  showDueReceiptDialog(
                    context,
                    store: store,
                    personName: p,
                    personSerial: store.ensurePersonSerial(p),
                    isPayment: false,
                    dueType: type,
                    txAmount: a,
                    previousNet: prevNet,
                    currentNet: curNet,
                    date: date,
                    note: noteCtrl.text.trim(),
                  );
                },
                child: const Text('সেভ করুন'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
