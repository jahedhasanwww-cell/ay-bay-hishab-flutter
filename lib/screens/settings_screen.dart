import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../services/update_manager.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';
import '../widgets/update_dialog.dart';

class SettingsScreen extends StatelessWidget {
  final AppStore store;

  const SettingsScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final updater = UpdateManager.instance;
    final themes = const [
      ('light', '☀️ ক্লিন লাইট'),
      ('dark', '🌙 মিডনাইট ডার্ক'),
      ('glass', '✨ লিকুইড গ্লাস'),
    ];

    final sections = const [
      ('home', 'আয়-ব্যয়ের হিসাব'),
      ('dues', 'ধার-দেনা'),
      ('ledger', 'আমানত / খাতা'),
      ('savings', 'সঞ্চয়'),
      ('assets', 'স্থায়ী সম্পদ'),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      children: [
        // ১. মাত্র ৩টি থিম ও ৫টি প্রভাবশালী কালার
        GlassCard(
          themeMode: store.activeTheme,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('🎨 থিম (৩টি প্রিমিয়াম থিম)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Row(
                children: themes.map((t) {
                  final sel = normalizeThemeMode(store.activeTheme) == t.$1;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        showCheckmark: false,
                        label: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(t.$2, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                          ),
                        ),
                        selected: sel,
                        onSelected: (_) => store.setTheme(t.$1),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              const Text('🌈 অ্যাপের রঙ (৫টি কালার)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: kAccentPresets.map((p) {
                  final sel = store.activeColor == p.key;
                  return GestureDetector(
                    onTap: () => store.setAccentColor(p.key),
                    child: Column(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: p.color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: sel ? Colors.white : Colors.transparent,
                              width: 3,
                            ),
                            boxShadow: [
                              if (sel)
                                BoxShadow(
                                  color: p.color.withAlpha(150),
                                  blurRadius: 12,
                                  spreadRadius: 1,
                                ),
                            ],
                          ),
                          child: sel ? const Icon(Icons.check, size: 20, color: Colors.white) : null,
                        ),
                        const SizedBox(height: 4),
                        Text(p.bnName, style: TextStyle(fontSize: 10.5, fontWeight: sel ? FontWeight.bold : FontWeight.normal)),
                      ],
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('🌐 ভাষা (Language)', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold)),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'bn', label: Text('বাংলা')),
                      ButtonSegment(value: 'en', label: Text('English')),
                    ],
                    selected: {store.activeLang},
                    onSelectionChanged: (v) => store.setLanguage(v.first),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // ২. ইন-অ্যাপ অটো আপডেট কার্ড (সরাসরি গিটহাব থেকে আপডেট + প্রগ্রেস বার)
        AnimatedBuilder(
          animation: updater,
          builder: (ctx, _) {
            final pct = (updater.progress * 100).round();
            return GlassCard(
              themeMode: store.activeTheme,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('🚀 অ্যাপ আপডেট (গিটহাব)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: accentColorFor(store.activeColor).withAlpha(35),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text('v${updater.currentVersion}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    updater.statusMessage.isNotEmpty
                        ? updater.statusMessage
                        : 'নতুন আপডেট এলে সরাসরি অ্যাপের ভেতর থেকেই ডাউনলোড ও ইনস্টল করতে পারবেন।',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  if (updater.isDownloading || updater.progress > 0) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: updater.totalBytes > 0 ? updater.progress : null,
                        minHeight: 7,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('$pct% সম্পন্ন', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: updater.isChecking
                              ? null
                              : () async {
                                  final found = await updater.checkForUpdate(store.githubRepo, silent: false);
                                  if (found && context.mounted) {
                                    showInAppUpdateDialog(context);
                                  }
                                },
                          icon: const Icon(Icons.system_update_alt_rounded, size: 18),
                          label: Text(updater.isChecking ? 'চেক হচ্ছে...' : 'আপডেট চেক করুন'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.outlined(
                        tooltip: 'গিটহাব রিপো সেটিংস',
                        onPressed: () => _showRepoDialog(context),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),

        const SizedBox(height: 12),

        // ৩. প্রতি ট্যাবের আলাদা মুদ্রা সেটিংস (ফোল্ডিং)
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

        // ৪. মাসিক বাজেট, ক্যাটাগরি বাজেট ও কাস্টম ক্যাটাগরি (ফোল্ডিং)
        GlassCard(
          themeMode: store.activeTheme,
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            shape: const Border(),
            title: const Text('📊 বাজেট লিমিট ও কাস্টম ক্যাটাগরি', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('ক্যাটাগরি বাজেট', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  TextButton.icon(
                    onPressed: () => _showAddCategoryDialog(context),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('নতুন ক্যাটাগরি', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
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

        // ৫. নিরাপত্তা: পিন লক ও ফিঙ্গারপ্রিন্ট (ফোল্ডিং)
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
                    Expanded(child: FilledButton(onPressed: store.lockApp, child: const Text('এখনই লক করুন'))),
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

        // ৬. ব্যাকআপ ও রিস্টোর (JSON + CSV)
        GlassCard(
          themeMode: store.activeTheme,
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            shape: const Border(),
            title: const Text('💾 ব্যাকআপ, রিস্টোর ও CSV এক্সপোর্ট', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            children: [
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
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => store.exportExpensesCsv(),
                  icon: const Icon(Icons.table_chart_outlined, size: 18),
                  label: const Text('লেনদেন CSV এক্সপোর্ট করুন'),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),
        const Center(
          child: Text('Powered by জাহিদ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey)),
        ),
      ],
    );
  }

  Future<void> _importJsonBackup(BuildContext context) async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
      if (result == null || result.files.single.path == null) return;
      final content = await File(result.files.single.path!).readAsString();
      final ok = store.importBackupJson(content);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok ? '✅ আপনার সব ডেটা সফলভাবে রিস্টোর হয়েছে!' : '❌ সঠিক JSON ব্যাকআপ ফাইল নয়।'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {}
  }

  void _showRepoDialog(BuildContext context) {
    final ctrl = TextEditingController(text: store.githubRepo);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('গিটহাব রিপোজিটরি'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'username/repo-name')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              store.setGithubRepo(ctrl.text);
              Navigator.pop(ctx);
            },
            child: const Text('সেভ'),
          ),
        ],
      ),
    );
  }

  void _showAddCategoryDialog(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('নতুন খরচের ক্যাটাগরি'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(hintText: 'যেমন: বাসা ভাড়া, রেমিট্যান্স')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                store.addCustomCategory(ctrl.text);
                Navigator.pop(ctx);
              }
            },
            child: const Text('যোগ করুন'),
          ),
        ],
      ),
    );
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
            TextField(controller: recCtrl, decoration: const InputDecoration(labelText: 'গোপন রিকভারি শব্দ')),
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
