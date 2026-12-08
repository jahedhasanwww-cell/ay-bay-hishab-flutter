import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../models/finance_models.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';
import 'ledger_screen.dart';

class DuesScreen extends StatefulWidget {
  final AppStore store;

  const DuesScreen({super.key, required this.store});

  @override
  State<DuesScreen> createState() => _DuesScreenState();
}

class _DuesScreenState extends State<DuesScreen> {
  String _typeFilter = 'all'; // all | receivable | payable
  String _statusFilter = 'all'; // all | unpaid | paid
  String _search = '';
  double _debtMonthlyBudget = 5000;
  String _debtStrategy = 'snowball';

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final rec = store.activeProfileReceivable;
    final pay = store.activeProfilePayable;
    final net = rec - pay;

    final profileDues = store.activeProfileDues;
    final unpaid = profileDues.where((d) => !d.paid).toList();

    final Map<String, Map<String, dynamic>> personMap = {};
    for (final d in unpaid) {
      if (_typeFilter == 'receivable' && d.type == 'payable') continue;
      if (_typeFilter == 'payable' && d.type != 'payable') continue;
      final key = d.person.toLowerCase();
      personMap.putIfAbsent(key, () => {'name': d.person, 'rec': 0.0, 'pay': 0.0, 'count': 0});
      if (d.type == 'payable') {
        personMap[key]!['pay'] = (personMap[key]!['pay'] as double) + d.remaining;
      } else {
        personMap[key]!['rec'] = (personMap[key]!['rec'] as double) + d.remaining;
      }
      personMap[key]!['count'] = (personMap[key]!['count'] as int) + 1;
    }
    final personList = personMap.values.toList()
      ..sort((a, b) => ((b['rec'] as double) + (b['pay'] as double)).compareTo((a['rec'] as double) + (a['pay'] as double)));

    final visibleDues = profileDues.where((d) {
      if (_typeFilter == 'receivable' && d.type == 'payable') return false;
      if (_typeFilter == 'payable' && d.type != 'payable') return false;
      if (_statusFilter == 'unpaid' && d.paid) return false;
      if (_statusFilter == 'paid' && !d.paid) return false;
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        return d.person.toLowerCase().contains(q) || d.note.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      children: [
        // ১. প্রোফাইল বার (কোনো বাটন আর কাটা পড়বে না!) + আমানত খাতা বাটন
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ...store.dueProfiles.map((p) {
                      final active = p.id == store.activeDueProfileId;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InputChip(
                          label: Text(p.name, style: const TextStyle(fontSize: 12)),
                          selected: active,
                          onSelected: (_) => store.setActiveDueProfile(p.id),
                          onDeleted: (active && store.dueProfiles.length > 1)
                              ? () => _confirmDeleteProfile(context, store, p)
                              : null,
                        ),
                      );
                    }),
                    ActionChip(
                      label: const Text('+ প্রোফাইল', style: TextStyle(fontSize: 12)),
                      onPressed: () => _showAddProfileDialog(context, store),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filledTonal(
              tooltip: 'আমানত খাতা',
              onPressed: () => Navigator.push(context, fastSlideRoute(LedgerScreen(store: store))),
              icon: const Icon(Icons.menu_book_rounded, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // ২. পাওনা ও দেনা সারাংশ কার্ড (LTR-নিরাপদ MoneyDisplay)
        Row(
          children: [
            Expanded(
              child: GlassCard(
                themeMode: store.activeTheme,
                padding: const EdgeInsets.all(14),
                borderColor: _typeFilter == 'receivable' ? const Color(0xFF10B981) : null,
                onTap: () => setState(() => _typeFilter = _typeFilter == 'receivable' ? 'all' : 'receivable'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('মোট পাওনা (পাবো)', style: TextStyle(fontSize: 11.5, color: Color(0xFF10B981), fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    MoneyDisplay(
                      primaryText: store.formatAmount(rec, section: 'dues'),
                      bdtSubText: store.bdtSubtitle(rec, section: 'dues'),
                      primaryStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF10B981)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GlassCard(
                themeMode: store.activeTheme,
                padding: const EdgeInsets.all(14),
                borderColor: _typeFilter == 'payable' ? const Color(0xFFF43F5E) : null,
                onTap: () => setState(() => _typeFilter = _typeFilter == 'payable' ? 'all' : 'payable'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('মোট দেনা (দিবো)', style: TextStyle(fontSize: 11.5, color: Color(0xFFF43F5E), fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    MoneyDisplay(
                      primaryText: store.formatAmount(pay, section: 'dues'),
                      bdtSubText: store.bdtSubtitle(pay, section: 'dues'),
                      primaryStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFFF43F5E)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // ৩. নিট হিসাব কার্ড (পর্যাপ্ত গ্যাপসহ, লেখা কখনোই গায়ে লাগবে না)
        GlassCard(
          themeMode: store.activeTheme,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          onTap: () => setState(() => _typeFilter = 'all'),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('নিট হিসাব (পাওনা − দেনা)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    Text(
                      net > 0 ? 'আপনি পাবেন' : (net < 0 ? 'আপনি দিবেন' : 'সমান'),
                      style: TextStyle(fontSize: 11, color: net >= 0 ? const Color(0xFF10B981) : const Color(0xFFF43F5E)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              MoneyDisplay(
                alignment: CrossAxisAlignment.end,
                primaryText: store.formatAmount(net, section: 'dues'),
                bdtSubText: store.bdtSubtitle(net, section: 'dues'),
                primaryStyle: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: net >= 0 ? const Color(0xFF10B981) : const Color(0xFFF43F5E),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // নতুন ধার-দেনা বাটন
        FilledButton.icon(
          onPressed: () => _showAddOrEditDueSheet(context, store),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 13),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          icon: const Icon(Icons.add_circle_outline),
          label: const Text('নতুন ধার-দেনা লিখুন', style: TextStyle(fontWeight: FontWeight.bold)),
        ),

        // ৪. ব্যক্তি অনুযায়ী মোট বাকি (+ নতুন যোগ, ✓ পরিশোধ, 🔍 তালিকা)
        if (personList.isNotEmpty) ...[
          const SizedBox(height: 18),
          const Text('👤 ব্যক্তি অনুযায়ী মোট বাকি', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...personList.map((p) {
            final name = p['name'] as String;
            final pRec = p['rec'] as double;
            final pPay = p['pay'] as double;
            final pNet = pRec - pPay;
            final primaryType = pNet < 0 ? 'payable' : 'receivable';
            final primaryTotal = primaryType == 'payable' ? pPay : pRec;

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlassCard(
                themeMode: store.activeTheme,
                padding: EdgeInsets.zero,
                child: ExpansionTile(
                  shape: const Border(),
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  subtitle: Text('${p['count']}টি বাকি এন্ট্রি', style: const TextStyle(fontSize: 11)),
                  trailing: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      store.formatAmount(pNet.abs(), section: 'dues'),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: pNet >= 0 ? const Color(0xFF10B981) : const Color(0xFFF43F5E),
                      ),
                    ),
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _showAddOrEditDueSheet(context, store, prefillPerson: name, prefillType: primaryType),
                            child: const Text('+ নতুন', style: TextStyle(fontSize: 11.5)),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => _showPaySheet(
                              context,
                              store,
                              title: '$name — মোট পরিশোধ',
                              maxAmount: primaryTotal,
                              onSubmit: (amt, method, note) {
                                store.payPersonTotalFifo(name, primaryType, amt, method, note);
                              },
                            ),
                            child: const Text('✓ পরিশোধ', style: TextStyle(fontSize: 11.5)),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton.outlined(
                          tooltip: 'তালিকা দেখুন',
                          onPressed: () => setState(() => _search = _search == name ? '' : name),
                          icon: const Icon(Icons.search, size: 18),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ],

        const SizedBox(height: 14),
        TextField(
          onChanged: (v) => setState(() => _search = v.trim()),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: 'নাম বা নোট খুঁজুন...',
            suffixIcon: _search.isNotEmpty
                ? IconButton(onPressed: () => setState(() => _search = ''), icon: const Icon(Icons.close, size: 18))
                : null,
            filled: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'all', label: Text('সব')),
            ButtonSegment(value: 'unpaid', label: Text('বাকি')),
            ButtonSegment(value: 'paid', label: Text('পরিশোধিত')),
          ],
          selected: {_statusFilter},
          onSelectionChanged: (s) => setState(() => _statusFilter = s.first),
        ),
        const SizedBox(height: 12),

        if (visibleDues.isEmpty)
          GlassCard(
            themeMode: store.activeTheme,
            padding: const EdgeInsets.all(24),
            child: const Center(child: Text('কোনো ধার-দেনার হিসাব নেই।')),
          )
        else
          ...visibleDues.map((d) => RepaintBoundary(child: _dueCard(context, store, d))),

        // ৫. ঋণ পরিশোধ পরিকল্পনা (Debt Payoff Planner)
        const SizedBox(height: 14),
        _buildDebtPlannerCard(store),
      ],
    );
  }

  Widget _dueCard(BuildContext context, AppStore store, DueEntry d) {
    final isPay = d.type == 'payable';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        themeMode: store.activeTheme,
        padding: EdgeInsets.zero,
        child: ExpansionTile(
          shape: const Border(),
          title: Text(
            d.person,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              decoration: d.paid ? TextDecoration.lineThrough : null,
            ),
          ),
          subtitle: Text(
            '${isPay ? 'দেনা' : 'পাওনা'} • ${d.date}${d.paid ? ' • পরিশোধিত' : (d.paidAmount > 0 ? ' • আংশিক' : '')}',
            style: const TextStyle(fontSize: 11),
          ),
          trailing: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              store.formatAmount(d.paid ? d.amount : d.remaining, section: 'dues'),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: isPay ? const Color(0xFFF43F5E) : const Color(0xFF10B981),
              ),
            ),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          children: [
            if (d.note.isNotEmpty)
              Align(alignment: Alignment.centerLeft, child: Text('📝 ${d.note}', style: const TextStyle(fontSize: 12))),
            if (d.payments.isNotEmpty) ...[
              const SizedBox(height: 6),
              ...List.generate(d.payments.length, (idx) {
                final p = d.payments[idx];
                return Row(
                  children: [
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          '✓ ${store.formatAmount(p.amount, section: 'dues')} • ${p.date} • ${p.method}',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF10B981)),
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => store.deleteDuePayment(d.id, idx),
                      icon: const Icon(Icons.close, size: 16, color: Colors.redAccent),
                    ),
                  ],
                );
              }),
            ],
            const SizedBox(height: 8),
            // এডিট, পরিশোধ, শেয়ার ও ডিলিট বাটন সারি
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (!d.paid)
                  FilledButton.icon(
                    onPressed: () => _showPaySheet(
                      context,
                      store,
                      title: '${d.person} — পরিশোধ',
                      maxAmount: d.remaining,
                      onSubmit: (amt, method, note) => store.paySingleDue(d.id, amt, method, note),
                    ),
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('পরিশোধ', style: TextStyle(fontSize: 12)),
                  ),
                OutlinedButton.icon(
                  onPressed: () => _showAddOrEditDueSheet(context, store, existing: d),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('এডিট', style: TextStyle(fontSize: 12)),
                ),
                IconButton.outlined(
                  tooltip: 'শেয়ার',
                  onPressed: () {
                    Share.share('${d.person} (${isPay ? 'দেনা' : 'পাওনা'}): বাকি ${store.formatAmount(d.remaining, section: 'dues')} • তারিখ: ${d.date}');
                  },
                  icon: const Icon(Icons.share_outlined, size: 18),
                ),
                IconButton.outlined(
                  tooltip: 'মুছুন',
                  onPressed: () => _confirmDeleteDue(context, store, d),
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDebtPlannerCard(AppStore store) {
    final payables = store.activeProfileDues.where((d) => !d.paid && d.type == 'payable' && d.remaining > 0).toList();
    payables.sort((a, b) => _debtStrategy == 'snowball' ? a.remaining.compareTo(b.remaining) : b.remaining.compareTo(a.remaining));
    final total = payables.fold(0.0, (s, d) => s + d.remaining);
    final months = _debtMonthlyBudget > 0 ? (total / _debtMonthlyBudget).ceil() : 0;

    return GlassCard(
      themeMode: store.activeTheme,
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        shape: const Border(),
        title: const Text('📉 ঋণ পরিশোধ পরিকল্পনা (Debt Planner)', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold)),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        children: [
          if (payables.isEmpty)
            const Text('🎉 এই প্রোফাইলে কোনো অপরিশোধিত দেনা নেই!', style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold))
          else ...[
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: _debtMonthlyBudget.toStringAsFixed(0),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'মাসিক পরিশোধ বাজেট', border: OutlineInputBorder(), isDense: true),
                    onChanged: (v) {
                      final n = double.tryParse(v.trim());
                      if (n != null && n > 0) setState(() => _debtMonthlyBudget = n);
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
                    onChanged: (v) => setState(() => _debtStrategy = v ?? 'snowball'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text('মোট দেনা: ${store.formatAmount(total, section: 'dues')} • আনুমানিক সময়: ~$months মাস', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
            const SizedBox(height: 6),
            ...List.generate(payables.length, (i) {
              final d = payables[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${i + 1}. ${d.person}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(store.formatAmount(d.remaining, section: 'dues'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFF43F5E))),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  void _confirmDeleteProfile(BuildContext context, AppStore store, DueProfile p) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('প্রোফাইল মুছুন'),
        content: Text('"${p.name}" প্রোফাইল ও এর সব ধার-দেনা মুছে ফেলবেন?'),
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

  void _confirmDeleteDue(BuildContext context, AppStore store, DueEntry d) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ধার-দেনা মুছুন'),
        content: Text('"${d.person}" (${store.formatAmount(d.amount, section: 'dues')}) মুছে ফেলতে চান?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('না')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              store.deleteDue(d.id);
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
        title: const Text('নতুন প্রোফাইল'),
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

  void _showAddOrEditDueSheet(
    BuildContext context,
    AppStore store, {
    DueEntry? existing,
    String prefillPerson = '',
    String prefillType = 'receivable',
  }) {
    String type = existing?.type ?? prefillType;
    String date = existing?.date ?? store.todayStr();
    final personCtrl = TextEditingController(text: existing?.person ?? prefillPerson);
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
              Text(existing != null ? 'ধার-দেনা এডিট করুন' : 'নতুন ধার-দেনা যোগ করুন', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'receivable', label: Text('পাওনা (পাবো)')),
                  ButtonSegment(value: 'payable', label: Text('দেনা (দিবো)')),
                ],
                selected: {type},
                onSelectionChanged: (s) => setS(() => type = s.first),
              ),
              const SizedBox(height: 12),
              TextField(controller: personCtrl, decoration: const InputDecoration(labelText: 'ব্যক্তির নাম', border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: amtCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'টাকার পরিমাণ', border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'নোট (ঐচ্ছিক)', border: OutlineInputBorder())),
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
              FilledButton(
                onPressed: () {
                  final p = personCtrl.text.trim();
                  final a = double.tryParse(amtCtrl.text.trim()) ?? 0;
                  if (p.isEmpty || a <= 0) return;
                  if (existing != null) {
                    store.updateDue(existing.copyWith(type: type, person: p, amount: a, note: noteCtrl.text.trim(), date: date));
                  } else {
                    store.addDue(type: type, person: p, amount: a, note: noteCtrl.text, date: date);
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

  void _showPaySheet(
    BuildContext context,
    AppStore store, {
    required String title,
    required double maxAmount,
    required void Function(double amt, String method, String note) onSubmit,
  }) {
    final amtCtrl = TextEditingController(text: maxAmount.toStringAsFixed(2));
    final noteCtrl = TextEditingController();
    String method = 'নগদ';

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
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              TextField(controller: amtCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'পরিশোধের পরিমাণ (আংশিক বা সম্পূর্ণ)', border: OutlineInputBorder())),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: method,
                decoration: const InputDecoration(labelText: 'মাধ্যম', border: OutlineInputBorder()),
                items: const ['নগদ', 'বিকাশ', 'নগদ (অ্যাপ)', 'ব্যাংক']
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) => setS(() => method = v ?? 'নগদ'),
              ),
              const SizedBox(height: 10),
              TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'নোট (ঐচ্ছিক)', border: OutlineInputBorder())),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                  if (amt <= 0) return;
                  onSubmit(amt, method, noteCtrl.text.trim());
                  Navigator.pop(ctx);
                },
                child: const Text('পরিশোধ নিশ্চিত করুন'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
