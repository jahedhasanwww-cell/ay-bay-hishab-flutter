import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';
import 'total_assets_screen.dart';

class ToolsScreen extends StatefulWidget {
  final AppStore store;
  final int initialSection;

  const ToolsScreen({
    super.key,
    required this.store,
    this.initialSection = 0,
  });

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  final _sarCtrl = TextEditingController(text: '1000');
  late TextEditingController _rateCtrl;
  bool _fetching = false;

  @override
  void initState() {
    super.initState();
    _rateCtrl = TextEditingController(text: widget.store.sarToBdtRate.toStringAsFixed(2));
  }

  @override
  void dispose() {
    _sarCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final sar = double.tryParse(_sarCtrl.text.trim()) ?? 0;
        final baseBdt = sar * store.sarToBdtRate;
        final bonus = baseBdt * 0.025;
        final withBonus = baseBdt + bonus;

        return AppBackground(
          themeMode: store.activeTheme,
          accentKey: store.activeColor,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              title: const Text('🧰 টুলস ও মাসিক অটো', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: [
                GlassCard(
                  themeMode: store.activeTheme,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('💱 রিয়াল ↔ টাকা কনভার্টার', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                          TextButton(
                            onPressed: _fetching
                                ? null
                                : () async {
                                    setState(() => _fetching = true);
                                    final ok = await store.fetchLiveRates();
                                    if (mounted) {
                                      _rateCtrl.text = store.sarToBdtRate.toStringAsFixed(2);
                                      setState(() => _fetching = false);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(ok ? 'লাইভ রেট আপডেট: ১ ﷼ = ৳${store.sarToBdtRate}' : 'ইন্টারনেট চেক করুন')),
                                      );
                                    }
                                  },
                            child: Text(_fetching ? 'লোড হচ্ছে...' : '🔄 লাইভ রেট'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _sarCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: 'সৌদি রিয়াল (﷼)',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 110,
                            child: TextField(
                              controller: _rateCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (v) {
                                final r = double.tryParse(v.trim());
                                if (r != null && r > 0) store.setSarRate(r);
                              },
                              decoration: InputDecoration(
                                labelText: '১ ﷼ = ৳',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _rowLine('মূল টাকা (রেট অনুযায়ী)', '৳${baseBdt.toStringAsFixed(2)}'),
                      _rowLine('+ ২.৫% সরকারি প্রণোদনা', '+৳${bonus.toStringAsFixed(2)}', color: const Color(0xFF10B981)),
                      const Divider(),
                      _rowLine('বোনাসসহ মোট পাবেন', '৳${withBonus.toStringAsFixed(2)}', bold: true, color: const Color(0xFF10B981)),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                GlassCard(
                  themeMode: store.activeTheme,
                  onTap: () => Navigator.push(context, fastSlideRoute(TotalAssetsScreen(store: store))),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('💎 মোট সম্পদ (স্বতন্ত্র)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                          Text('${store.assets.length}টি আইটেম →', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF6366F1))),
                        ],
                      ),
                      const SizedBox(height: 6),
                      MoneyDisplay(
                        primaryText: store.formatAmount(store.totalAssets, section: 'assets'),
                        bdtSubText: store.bdtSubtitle(store.totalAssets, section: 'assets'),
                        primaryStyle: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Theme.of(context).textTheme.bodyLarge?.color,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'জমি, স্বর্ণ, গরু, ব্যক্তিগত পাওনা ও অন্যান্য সম্পদ এখানে আলাদাভাবে হিসাব করা হয়।',
                        style: TextStyle(fontSize: 11.5, color: Colors.grey),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () {
                            final msg = '''📊 আয়-ব্যয়ের সারসংক্ষেপ (${store.todayStr()})
• নিট ব্যালেন্স: ${store.formatAmount(store.netCashBalance)}
• মোট আয়: ${store.formatAmount(store.totalIncome)}
• মোট খরচ: ${store.formatAmount(store.totalExpense)}
• মোট সঞ্চয়: ${store.formatAmount(store.netSavings, section: 'savings')}
• মোট সম্পদ (আলাদা): ${store.formatAmount(store.totalAssets, section: 'assets')}
— Powered by জাহিদ''';
                            Share.share(msg);
                          },
                          icon: const Icon(Icons.share_rounded, size: 18),
                          label: const Text('রিপোর্ট শেয়ার করুন'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                GlassCard(
                  themeMode: store.activeTheme,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('🔁 মাসিক অটো আয়-খরচ (প্রতি মাসে অটো যোগ)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      if (store.recurringRules.isEmpty)
                        const Text('কোনো মাসিক অটো বিল সেট করা নেই। যেমন: বাসা ভাড়া, ওয়াইফাই বিল বা বেতন প্রতি মাসে নির্দিষ্ট তারিখে অটো যোগ করতে নতুন এন্ট্রি ফর্মে টিক দিন।', style: TextStyle(fontSize: 12, color: Colors.grey))
                      else
                        ...store.recurringRules.map((r) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              subtitle: Text('প্রতি মাসের ${r.dayOfMonth} তারিখ • ${r.category} • ${r.wallet}', style: const TextStyle(fontSize: 11)),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(store.formatAmount(r.amount), style: const TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                  IconButton(
                                    onPressed: () => store.deleteRecurringRule(r.id),
                                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 18),
                                  ),
                                ],
                              ),
                            )),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _rowLine(String label, String val, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12.5, fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(val, style: TextStyle(fontSize: bold ? 15 : 13, fontWeight: FontWeight.bold, color: color)),
          ),
        ],
      ),
    );
  }
}
