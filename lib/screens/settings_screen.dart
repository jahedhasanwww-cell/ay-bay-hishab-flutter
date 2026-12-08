import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';

class SettingsScreen extends StatelessWidget {
  final AppStore store;

  const SettingsScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final themes = const [
      ('light', '☀️ লাইট'),
      ('dark', '🌙 ডার্ক'),
      ('glass', '✨ গ্লাস'),
      ('darkglass', '🌌 ডার্ক গ্লাস'),
      ('indigo', '💎 ইন্ডিগো প্রো'),
    ];

    final sections = const [
      ('home', 'আয়-ব্যয়ের হিসাব'),
      ('dues', 'ধার-দেনা'),
      ('ledger', 'আমানত / খাতা'),
      ('savings', 'সঞ্চয়'),
      ('assets', 'স্থায়ী সম্পদ'),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
      children: [
        // ১. থিম ও কালার
        GlassCard(
          themeMode: store.activeTheme,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('🎨 থিম (Theme)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: themes
                    .map((t) => ChoiceChip(
                          label: Text(t.$2, style: const TextStyle(fontSize: 12)),
                          selected: store.activeTheme == t.$1,
                          onSelected: (_) => store.setTheme(t.$1),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 16),
              const Text('🌈 অ্যাপের রঙ (১০টি)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: kAccentPresets.map((p) {
                  final sel = store.activeColor == p.key;
                  return GestureDetector(
                    onTap: () => store.setAccentColor(p.key),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: p.color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: sel ? Colors.white : Colors.grey.withAlpha(80),
                          width: sel ? 3 : 1,
                        ),
                      ),
                      child: sel ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // ২. প্রতি ট্যাবের আলাদা মুদ্রা সেটিংস (ফোল্ডিং)
        GlassCard(
          themeMode: store.activeTheme,
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            shape: const Border(),
            title: const Text('💱 মুদ্রা নির্বাচন (প্রতিটি ট্যাবের জন্য আলাদা)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(onPressed: () => store.setAllTabCurrencies('BDT'), child: const Text('সব ৳ টাকা', style: TextStyle(fontSize: 11))),
                  const SizedBox(width: 8),
                  OutlinedButton(onPressed: () => store.setAllTabCurrencies('SAR'), child: const Text('সব ﷼ রিয়াল', style: TextStyle(fontSize: 11))),
                ],
              ),
              const SizedBox(height: 8),
              ...sections.map((s) {
                final cur = store.currencyCode(s.$1);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(s.$2, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 'BDT', label: Text('৳')),
                          ButtonSegment(value: 'SAR', label: Text('﷼')),
                        ],
                        selected: {cur},
                        onSelectionChanged: (v) => store.setTabCurrency(s.$1, v.first),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // ৩. মাসিক ও ক্যাটাগরি বাজেট (ফোল্ডিং)
        GlassCard(
          themeMode: store.activeTheme,
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            shape: const Border(),
            title: const Text('📊 মাসিক ও ক্যাটাগরি বাজেট লিমিট', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('মোট মাসিক বাজেট'),
                trailing: TextButton(
                  onPressed: () => _showBudgetDialog(context),
                  child: Text(store.monthlyBudget > 0 ? store.formatAmount(store.monthlyBudget) : 'সেট করুন'),
                ),
              ),
              const Divider(),
              ...store.expenseCategories.map((cat) {
                final lim = store.categoryBudgets[cat] ?? 0;
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(cat),
                  trailing: TextButton(
                    onPressed: () => _showCatBudgetDialog(context, cat, lim),
                    child: Text(lim > 0 ? store.formatAmount(lim) : 'লিমিট নেই'),
                  ),
                );
              }),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // ৪. নিরাপত্তা: পিন লক ও ফিঙ্গারপ্রিন্ট (ফোল্ডিং)
        GlassCard(
          themeMode: store.activeTheme,
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            shape: const Border(),
            title: const Text('🔒 নিরাপত্তা • পিন ও বায়োমেট্রিক লক', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            children: [
              if (store.pinHash.isEmpty)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _showPinSetupDialog(context),
                    icon: const Icon(Icons.lock_outline),
                    label: const Text('৪-ডিজিট পিন সেট করুন'),
                  ),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(onPressed: store.lockApp, child: const Text('এখনই লক করুন')),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: store.removePin,
                        child: const Text('পিন মুছুন', style: TextStyle(color: Colors.redAccent)),
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('👆 ফিঙ্গারপ্রিন্ট / Face ID আনলক', style: TextStyle(fontSize: 13)),
                  value: store.biometricEnabled,
                  onChanged: store.toggleBiometric,
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('🕶️ মিনিমাইজে ব্যালেন্স লুকান (Stealth)', style: TextStyle(fontSize: 13)),
                value: store.stealthMode,
                onChanged: store.toggleStealthMode,
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // ৫. ব্যাকআপ ও রিস্টোর (পুরোনো ওয়েব অ্যাপের JSON সাপোর্টসহ!)
        GlassCard(
          themeMode: store.activeTheme,
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            initiallyExpanded: true,
            shape: const Border(),
            title: const Text('💾 ব্যাকআপ ও রিস্টোর (JSON ফাইল)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            children: [
              const Text(
                'আপনার পুরোনো ওয়েব অ্যাপ থেকে ডাউনলোড করা JSON ব্যাকআপ ফাইল এখানে সিলেক্ট করলেই সব হিসাব (আয়-ব্যয়, ধার-দেনা, আমানত খাতা, সঞ্চয় ও সম্পদ) সাথে সাথে চলে আসবে।',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _importJsonBackup(context),
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: const Text('JSON রিস্টোর'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => store.exportAndShareBackup(),
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('ব্যাকআপ সেভ'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),
        const Center(
          child: Text(
            'Powered by জাহিদ',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey),
          ),
        ),
      ],
    );
  }

  Future<void> _importJsonBackup(BuildContext context) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (result == null || result.files.single.path == null) return;
      final content = await File(result.files.single.path!).readAsString();
      final ok = store.importBackupJson(content);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok ? '✅ আপনার পুরোনো সব ডেটা সফলভাবে রিস্টোর হয়েছে!' : '❌ সঠিক JSON ব্যাকআপ ফাইল নয়।'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ফাইল পড়া যায়নি, আবার চেষ্টা করুন।')),
        );
      }
    }
  }

  void _showPinSetupDialog(BuildContext context) {
    final pinCtrl = TextEditingController();
    final recCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('৪-ডিজিট পিন সেট করুন'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: pinCtrl, keyboardType: TextInputType.number, maxLength: 4, obscureText: true, decoration: const InputDecoration(labelText: '৪-ডিজিট পিন')),
            TextField(controller: recCtrl, decoration: const InputDecoration(labelText: 'গোপন রিকভারি শব্দ (পিন ভুলে গেলে)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              final p = pinCtrl.text.trim();
              final r = recCtrl.text.trim();
              if (RegExp(r'^\d{4}$').hasMatch(p) && r.isNotEmpty) {
                store.setPin(p, r);
                Navigator.pop(ctx);
              }
            },
            child: const Text('সেভ করুন'),
          ),
        ],
      ),
    );
  }

  void _showBudgetDialog(BuildContext context) {
    final ctrl = TextEditingController(text: store.monthlyBudget > 0 ? store.monthlyBudget.toStringAsFixed(0) : '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('মাসিক বাজেট সেট করুন'),
        content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'টাকার পরিমাণ')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              store.setMonthlyBudget(double.tryParse(ctrl.text.trim()) ?? 0);
              Navigator.pop(ctx);
            },
            child: const Text('সেভ'),
          ),
        ],
      ),
    );
  }

  void _showCatBudgetDialog(BuildContext context, String cat, double current) {
    final ctrl = TextEditingController(text: current > 0 ? current.toStringAsFixed(0) : '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$cat — মাসিক লিমিট'),
        content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '০ লিখলে লিমিট মুছে যাবে')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              store.setCategoryBudget(cat, double.tryParse(ctrl.text.trim()) ?? 0);
              Navigator.pop(ctx);
            },
            child: const Text('সেভ'),
          ),
        ],
      ),
    );
  }
}
