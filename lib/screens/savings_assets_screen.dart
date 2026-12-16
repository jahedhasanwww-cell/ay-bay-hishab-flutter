import 'package:flutter/material.dart';
import '../models/finance_models.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';

class SavingsAssetsScreen extends StatefulWidget {
  final AppStore store;
  final int initialSubTab; // 0 = savings, 1 = sinking funds (goals), 2 = assets

  const SavingsAssetsScreen({
    super.key,
    required this.store,
    this.initialSubTab = 0,
  });

  @override
  State<SavingsAssetsScreen> createState() => _SavingsAssetsScreenState();
}

class _SavingsAssetsScreenState extends State<SavingsAssetsScreen> {
  late int _subTab;
  bool _loadingMetals = false;

  @override
  void initState() {
    super.initState();
    _subTab = widget.initialSubTab.clamp(0, 2);
  }

  @override
  Widget build(BuildContext context) {
    final isStandalone = Navigator.of(context).canPop();

    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final content = ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 110),
          children: [
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 0, label: Text('সঞ্চয়', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
                ButtonSegment(value: 1, label: Text('লক্ষ্য', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
                ButtonSegment(value: 2, label: Text('জমি-সোনা', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
              ],
              selected: {_subTab},
              onSelectionChanged: (s) => setState(() => _subTab = s.first),
            ),
            const SizedBox(height: 12),
            if (_subTab == 0)
              ..._buildSavingsView(context, store)
            else if (_subTab == 1)
              ..._buildGoalsView(context, store)
            else
              ..._buildAssetsView(context, store),
          ],
        );

        if (!isStandalone) return content;

        final titles = const ['সঞ্চয়', 'সঞ্চয় লক্ষ্য', 'জমি, সোনা ও সম্পদ'];
        return AppBackground(
          themeMode: store.activeTheme,
          accentKey: store.activeColor,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              title: Text(titles[_subTab], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            ),
            body: content,
          ),
        );
      },
    );
  }

  List<Widget> _buildSavingsView(BuildContext context, AppStore store) {
    final saved = store.netSavings;
    final goal = store.savingsGoal;
    final pct = (goal != null && goal.target > 0) ? (saved / goal.target).clamp(0.0, 1.0) : 0.0;

    return [
      GlassCard(
        themeMode: store.activeTheme,
        padding: const EdgeInsets.all(15),
        borderRadius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('মোট সঞ্চয় (জমা আছে)', style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w600)),
                TextButton(
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  onPressed: () => _showGoalDialog(context, store),
                  child: Text(goal == null ? 'লক্ষ্য সেট' : 'লক্ষ্য এডিট', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            MoneyDisplay(
              primaryText: store.formatAmount(saved, section: 'savings'),
              bdtSubText: store.bdtSubtitle(saved, section: 'savings'),
              primaryStyle: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text('জমা (+): ${store.formatAmount(store.totalSavingsDeposit, section: 'savings')}', style: const TextStyle(fontSize: 11.5, color: Color(0xFF10B981), fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 14),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text('উত্তোলন (−): ${store.formatAmount(store.totalSavingsWithdraw, section: 'savings')}', style: const TextStyle(fontSize: 11.5, color: Color(0xFFF43F5E), fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            if (goal != null) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('🎯 ${goal.name}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                  Text('${(pct * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(value: pct, minHeight: 7),
              ),
              const SizedBox(height: 3),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text('${store.formatAmount(saved, section: 'savings')} / ${store.formatAmount(goal.target, section: 'savings')}', style: const TextStyle(fontSize: 10.5, color: Colors.grey)),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 10),
      FilledButton.icon(
        onPressed: () => _showSavingsTxSheet(context, store),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        icon: const Icon(Icons.add_rounded, size: 19),
        label: const Text('সঞ্চয় জমা / উত্তোলন করুন', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      const SizedBox(height: 14),
      const Text('সঞ্চয়ের হিস্টরি', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      if (store.savingsHistory.isEmpty)
        GlassCard(
          themeMode: store.activeTheme,
          padding: const EdgeInsets.all(22),
          child: const Center(child: Text('এখনো কোনো সঞ্চয়ের হিস্টরি নেই।', style: TextStyle(color: Colors.grey))),
        )
      else
        ...store.savingsHistory.map((s) {
          final isWd = s.type == 'withdraw';
          final color = isWd ? const Color(0xFFF43F5E) : const Color(0xFF10B981);
          return Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: GlassCard(
              themeMode: store.activeTheme,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              borderRadius: 16,
              onTap: () => _showSavingsTxSheet(context, store, existing: s),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: color.withAlpha(30),
                    child: Icon(isWd ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, color: color, size: 16),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.note.isNotEmpty ? s.note : s.category, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                        Text('${s.category} • ${s.date}', style: const TextStyle(fontSize: 10.5, color: Colors.grey)),
                      ],
                    ),
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '${isWd ? '-' : '+'}${store.formatAmount(s.amount, section: 'savings')}',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: color),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'মুছুন',
                    onPressed: () => _confirmDelete(context, s.note.isNotEmpty ? s.note : s.category, () => store.deleteSavingsTx(s.id)),
                    icon: const Icon(Icons.delete_outline, size: 17, color: Colors.redAccent),
                  ),
                ],
              ),
            ),
          );
        }),
    ];
  }

  List<Widget> _buildGoalsView(BuildContext context, AppStore store) {
    return [
      FilledButton.icon(
        onPressed: () => _showNewSinkingFundDialog(context, store),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        icon: const Icon(Icons.emoji_events_outlined, size: 19),
        label: const Text('+ নতুন সঞ্চয় লক্ষ্য যোগ করুন', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      const SizedBox(height: 12),
      if (store.sinkingFunds.isEmpty)
        GlassCard(
          themeMode: store.activeTheme,
          padding: const EdgeInsets.all(24),
          child: const Center(
            child: Text('এখনো কোনো আলাদা সঞ্চয় লক্ষ্য তৈরি করা হয়নি।\nযেমন: নতুন ফোন, হজ/ওমরাহ, ভ্রমণ।', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
          ),
        )
      else
        ...store.sinkingFunds.map((f) {
          final fp = f.target > 0 ? (f.saved / f.target).clamp(0.0, 1.0) : 0.0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassCard(
              themeMode: store.activeTheme,
              padding: const EdgeInsets.all(13),
              borderRadius: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('🎯 ${f.name}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                      Text('${(fp * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(value: fp, minHeight: 6),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text('${store.formatAmount(f.saved, section: 'savings')} / ${store.formatAmount(f.target, section: 'savings')}', style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                      ),
                      Row(
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                            onPressed: () => _showDepositFundDialog(context, store, f.id, f.name),
                            child: const Text('+ জমা', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _confirmDelete(context, f.name, () => store.deleteSinkingFund(f.id)),
                            icon: const Icon(Icons.delete_outline, size: 17, color: Colors.redAccent),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
    ];
  }

  List<Widget> _buildAssetsView(BuildContext context, AppStore store) {
    return [
      GlassCard(
        themeMode: store.activeTheme,
        padding: const EdgeInsets.all(15),
        borderRadius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('মোট জমি, সোনা ও স্থায়ী সম্পদ', style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w600)),
            const SizedBox(height: 3),
            MoneyDisplay(
              primaryText: store.formatAmount(store.totalAssets, section: 'assets'),
              bdtSubText: store.bdtSubtitle(store.totalAssets, section: 'assets'),
              primaryStyle: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: Color(0xFFF59E0B)),
            ),
            const Divider(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'সোনা/ভরি: ${store.goldPerBhoriBdt > 0 ? '৳${store.goldPerBhoriBdt.toStringAsFixed(0)}' : '—'}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFF59E0B)),
                  ),
                ),
                Expanded(
                  child: Text(
                    'রুপা/ভরি: ${store.silverPerBhoriBdt > 0 ? '৳${store.silverPerBhoriBdt.toStringAsFixed(0)}' : '—'}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'লাইভ রেট আপডেট',
                  onPressed: _loadingMetals
                      ? null
                      : () async {
                          setState(() => _loadingMetals = true);
                          await store.fetchLiveRates();
                          if (mounted) setState(() => _loadingMetals = false);
                        },
                  icon: _loadingMetals
                      ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh_rounded, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      FilledButton.icon(
        onPressed: () => _showAssetSheet(context, store),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        icon: const Icon(Icons.add_business_outlined, size: 19),
        label: const Text('+ নতুন সম্পদ যোগ করুন', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      const SizedBox(height: 12),
      if (store.assets.isEmpty)
        GlassCard(
          themeMode: store.activeTheme,
          padding: const EdgeInsets.all(22),
          child: const Center(child: Text('এখনো কোনো সম্পদ যোগ করা হয়নি।', style: TextStyle(color: Colors.grey))),
        )
      else
        ...store.assets.map((a) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: GlassCard(
                themeMode: store.activeTheme,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                borderRadius: 16,
                onTap: () => _showAssetSheet(context, store, existing: a),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: const Color(0xFFF59E0B).withAlpha(32),
                      child: const Icon(Icons.account_balance_rounded, color: Color(0xFFF59E0B), size: 16),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                          Text('${a.type}${a.qty.isNotEmpty ? ' • ${a.qty}' : ''} • ${a.date}', style: const TextStyle(fontSize: 10.5, color: Colors.grey)),
                        ],
                      ),
                    ),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(store.formatAmount(a.value, section: 'assets'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFFF59E0B))),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'মুছুন',
                      onPressed: () => _confirmDelete(context, a.name, () => store.deleteAsset(a.id)),
                      icon: const Icon(Icons.delete_outline, size: 17, color: Colors.redAccent),
                    ),
                  ],
                ),
              ),
            )),
    ];
  }

  void _confirmDelete(BuildContext context, String label, VoidCallback onConfirm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('মুছে ফেলার নিশ্চিতকরণ'),
        content: Text('আপনি কি "$label" মুছে ফেলতে চান?'),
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

  void _showGoalDialog(BuildContext context, AppStore store) {
    final nameCtrl = TextEditingController(text: store.savingsGoal?.name ?? 'জরুরি ফান্ড');
    final tgtCtrl = TextEditingController(text: store.savingsGoal?.target.toStringAsFixed(0) ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('সঞ্চয় লক্ষ্য সেট করুন'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'লক্ষ্যের নাম')),
            TextField(controller: tgtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'টাকার লক্ষ্য')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              store.setSavingsGoal(nameCtrl.text, double.tryParse(tgtCtrl.text.trim()) ?? 0);
              Navigator.pop(ctx);
            },
            child: const Text('সেভ'),
          ),
        ],
      ),
    );
  }

  void _showSavingsTxSheet(BuildContext context, AppStore store, {SavingsTx? existing}) {
    String type = existing?.type ?? 'deposit';
    String cat = existing?.category ?? 'জরুরি ফান্ড';
    final amtCtrl = TextEditingController(text: existing != null ? existing.amount.toString() : '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    const cats = ['জরুরি ফান্ড', 'ব্যাংক / ডিপিএস', 'ভবিষ্যৎ সঞ্চয়', 'অন্যান্য'];
    if (!cats.contains(cat)) cat = cats.last;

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
              Text(existing != null ? 'সঞ্চয় এডিট করুন' : 'সঞ্চয় জমা / উত্তোলন', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'deposit', label: Text('জমা (+)')),
                  ButtonSegment(value: 'withdraw', label: Text('উত্তোলন (−)')),
                ],
                selected: {type},
                onSelectionChanged: (s) => setS(() => type = s.first),
              ),
              const SizedBox(height: 10),
              TextField(controller: amtCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'পরিমাণ', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 10),
              TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'বিবরণ / নোট', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: cat,
                decoration: const InputDecoration(labelText: 'খাত', border: OutlineInputBorder(), isDense: true),
                items: cats.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setS(() => cat = v ?? cats.first),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  final a = double.tryParse(amtCtrl.text.trim()) ?? 0;
                  if (a <= 0) return;
                  if (existing != null) {
                    store.updateSavingsTx(SavingsTx(
                      id: existing.id,
                      type: type,
                      amount: a,
                      note: noteCtrl.text.trim().isEmpty ? cat : noteCtrl.text.trim(),
                      category: cat,
                      date: existing.date,
                    ));
                  } else {
                    store.addSavingsTx(type, a, noteCtrl.text.isEmpty ? cat : noteCtrl.text, cat, store.todayStr());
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

  void _showNewSinkingFundDialog(BuildContext context, AppStore store) {
    final nameCtrl = TextEditingController();
    final tgtCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('নতুন সঞ্চয় লক্ষ্য'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'যেমন: নতুন ফোন, ভ্রমণ')),
            TextField(controller: tgtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'লক্ষ্য পরিমাণ')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              final t = double.tryParse(tgtCtrl.text.trim()) ?? 0;
              if (nameCtrl.text.trim().isNotEmpty && t > 0) {
                store.addSinkingFund(nameCtrl.text.trim(), t);
                Navigator.pop(ctx);
              }
            },
            child: const Text('যোগ করুন'),
          ),
        ],
      ),
    );
  }

  void _showDepositFundDialog(BuildContext context, AppStore store, int id, String name) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$name — জমা দিন'),
        content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'টাকার পরিমাণ')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(ctrl.text.trim()) ?? 0;
              if (v > 0) {
                store.depositSinkingFund(id, v);
                Navigator.pop(ctx);
              }
            },
            child: const Text('জমা করুন'),
          ),
        ],
      ),
    );
  }

  void _showAssetSheet(BuildContext context, AppStore store, {AssetItem? existing}) {
    const types = ['জমি', 'সোনা', 'বাড়ি', 'গাড়ি', 'বিনিয়োগ', 'অন্যান্য'];
    String type = existing?.type ?? 'জমি';
    if (!types.contains(type)) type = 'অন্যান্য';
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final valCtrl = TextEditingController(text: existing != null ? existing.value.toString() : '');
    final qtyCtrl = TextEditingController(text: existing?.qty ?? '');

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
              Text(existing != null ? 'সম্পদ এডিট করুন' : 'নতুন সম্পদ যোগ করুন', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: type,
                decoration: const InputDecoration(labelText: 'সম্পদের ধরন', border: OutlineInputBorder(), isDense: true),
                items: types.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setS(() => type = v ?? 'জমি'),
              ),
              const SizedBox(height: 10),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'বিবরণ / নাম', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 10),
              TextField(controller: valCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'বর্তমান মূল্য', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 10),
              TextField(controller: qtyCtrl, decoration: const InputDecoration(labelText: 'পরিমাণ / নোট (ঐচ্ছিক)', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  final v = double.tryParse(valCtrl.text.trim()) ?? 0;
                  if (nameCtrl.text.trim().isEmpty || v <= 0) return;
                  if (existing != null) {
                    store.updateAsset(AssetItem(
                      id: existing.id,
                      type: type,
                      name: nameCtrl.text.trim(),
                      value: v,
                      qty: qtyCtrl.text.trim(),
                      date: existing.date,
                    ));
                  } else {
                    store.addAsset(type, nameCtrl.text, v, qtyCtrl.text, store.todayStr());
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
