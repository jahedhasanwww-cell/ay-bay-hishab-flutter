import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../services/cloud_sync_service.dart';
import '../services/update_manager.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';
import '../widgets/update_dialog.dart';
import 'login_screen.dart';

class SettingsScreen extends StatelessWidget {
  final AppStore store;

  const SettingsScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final updater = UpdateManager.instance;
    final cloud = CloudSyncService.instance;
    final themes = const [
      ('light', '☀️ লাইট'),
      ('dark', '🌙 ডার্ক'),
      ('glass', '✨ গ্লাস'),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 110),
      children: [
        // ১. Google অ্যাকাউন্ট ও ক্লাউড সিঙ্ক কার্ড
        AnimatedBuilder(
          animation: cloud,
          builder: (ctx, _) {
            final signedIn = cloud.isSignedIn;
            return GlassCard(
              themeMode: store.activeTheme,
              padding: const EdgeInsets.all(14),
              borderRadius: 20,
              child: signedIn
                  ? Column(
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 22,
                              backgroundColor: accentColorFor(store.activeColor).withAlpha(35),
                              backgroundImage: (cloud.userPhotoUrl != null && cloud.userPhotoUrl!.isNotEmpty)
                                  ? NetworkImage(cloud.userPhotoUrl!)
                                  : null,
                              child: (cloud.userPhotoUrl == null || cloud.userPhotoUrl!.isEmpty)
                                  ? Text(
                                      cloud.userName.isNotEmpty ? cloud.userName[0].toUpperCase() : 'G',
                                      style: TextStyle(fontWeight: FontWeight.w800, color: accentColorFor(store.activeColor)),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(cloud.userName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                                  Text(cloud.userEmail, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Icon(
                                        cloud.syncStatus == 'synced' ? Icons.cloud_done_rounded : Icons.cloud_sync_rounded,
                                        size: 13,
                                        color: cloud.syncStatus == 'synced' ? const Color(0xFF10B981) : Colors.amber,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          cloud.statusMessage,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: cloud.syncStatus == 'synced' ? const Color(0xFF10B981) : Colors.amber,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  final ok = await cloud.syncNow();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(ok ? '✅ ক্লাউডে সফলভাবে সিঙ্ক হয়েছে!' : '⚠️ ইন্টারনেট সংযোগ চেক করুন।'),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.sync_rounded, size: 17),
                                label: const Text('সিঙ্ক করুন', style: TextStyle(fontSize: 12.5)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
                                onPressed: () async {
                                  await cloud.signOut();
                                },
                                icon: const Icon(Icons.logout_rounded, size: 17),
                                label: const Text('লগআউট', style: TextStyle(fontSize: 12.5)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: accentColorFor(store.activeColor).withAlpha(32),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(Icons.cloud_upload_outlined, color: accentColorFor(store.activeColor), size: 22),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('ক্লাউড সিঙ্ক ও Google লগইন', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                              Text('লগইন করলে সব পুরনো হিসাব অটো চলে আসবে', style: TextStyle(fontSize: 11, color: Colors.grey)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () {
                            Navigator.push(context, fastSlideRoute(LoginScreen(store: store, isModal: true)));
                          },
                          child: const Text('লগইন', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                        ),
                      ],
                    ),
            );
          },
        ),

        const SizedBox(height: 10),

        // ২. থিম ও কালার (৩টি থিম + ৫টি কালার)
        GlassCard(
          themeMode: store.activeTheme,
          padding: const EdgeInsets.all(14),
          borderRadius: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: themes.map((t) {
                  final sel = normalizeThemeMode(store.activeTheme) == t.$1;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        showCheckmark: false,
                        label: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(t.$2, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                        ),
                        selected: sel,
                        onSelected: (_) => store.setTheme(t.$1),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: kAccentPresets.map((p) {
                  final sel = store.activeColor == p.key;
                  return GestureDetector(
                    onTap: () => store.setAccentColor(p.key),
                    child: Column(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: p.color,
                            shape: BoxShape.circle,
                            border: Border.all(color: sel ? Colors.white : Colors.transparent, width: 2.5),
                            boxShadow: [
                              if (sel) BoxShadow(color: p.color.withAlpha(140), blurRadius: 10),
                            ],
                          ),
                          child: sel ? const Icon(Icons.check, size: 18, color: Colors.white) : null,
                        ),
                        const SizedBox(height: 3),
                        Text(p.bnName, style: TextStyle(fontSize: 10, fontWeight: sel ? FontWeight.bold : FontWeight.normal)),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        // ৩. নেটিভ অ্যান্ড্রয়েড গ্রুপড সেটিংস লিস্ট (ট্যাপ করলেই ক্লিন শিট খুলবে)
        GlassCard(
          themeMode: store.activeTheme,
          padding: const EdgeInsets.symmetric(vertical: 4),
          borderRadius: 20,
          child: Column(
            children: [
              _settingRow(
                context,
                icon: Icons.currency_exchange_rounded,
                color: const Color(0xFF06B6D4),
                title: 'মুদ্রা নির্বাচন (৳ টাকা / ﷼ রিয়াল)',
                subtitle: 'হোম: ${store.currencyCode('home')} • ধার-দেনা: ${store.currencyCode('dues')}',
                onTap: () => _showCurrencySheet(context),
              ),
              const Divider(height: 1, indent: 56),
              _settingRow(
                context,
                icon: Icons.pie_chart_outline_rounded,
                color: const Color(0xFFF59E0B),
                title: 'বাজেট ও কাস্টম ক্যাটাগরি',
                subtitle: store.monthlyBudget > 0 ? 'মাসিক বাজেট: ${store.formatAmount(store.monthlyBudget)}' : 'মাসিক ও ক্যাটাগরি লিমিট সেট করুন',
                onTap: () => _showBudgetSheet(context),
              ),
              const Divider(height: 1, indent: 56),
              _settingRow(
                context,
                icon: Icons.lock_outline_rounded,
                color: const Color(0xFF8B5CF6),
                title: 'নিরাপত্তা (পিন ও ফিঙ্গারপ্রিন্ট)',
                subtitle: store.pinHash.isEmpty ? 'পিন লক বন্ধ আছে' : 'পিন লক চালু আছে',
                onTap: () => _showSecuritySheet(context),
              ),
              const Divider(height: 1, indent: 56),
              _settingRow(
                context,
                icon: Icons.chat_rounded,
                color: const Color(0xFF25D366),
                title: 'রসিদ WhatsApp সাপোর্ট নম্বর',
                subtitle: store.supportWhatsapp.isNotEmpty ? store.supportWhatsapp : 'রসিদে দেখানোর জন্য আপনার WhatsApp নম্বর দিন',
                onTap: () => _showWhatsappDialog(context),
              ),
              const Divider(height: 1, indent: 56),
              _settingRow(
                context,
                icon: Icons.backup_outlined,
                color: const Color(0xFF10B981),
                title: 'ব্যাকআপ, JSON রিস্টোর ও CSV',
                subtitle: 'অফলাইন ব্যাকআপ ফাইল সেভ বা রিস্টোর করুন',
                onTap: () => _showBackupSheet(context),
              ),
              const Divider(height: 1, indent: 56),
              AnimatedBuilder(
                animation: updater,
                builder: (_, __) => _settingRow(
                  context,
                  icon: Icons.system_update_rounded,
                  color: accentColorFor(store.activeColor),
                  title: 'অ্যাপ আপডেট (v${updater.currentVersion})',
                  subtitle: updater.hasUpdate ? 'নতুন ভার্সন v${updater.latestVersion} এসেছে!' : 'গিটহাব থেকে সরাসরি আপডেট চেক করুন',
                  trailing: updater.hasUpdate
                      ? Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(10)),
                          child: const Text('NEW', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                        )
                      : null,
                  onTap: () async {
                    if (updater.hasUpdate || updater.isDownloading) {
                      showInAppUpdateDialog(context);
                    } else {
                      await updater.checkForUpdate(store.githubRepo, silent: false);
                      if (context.mounted) showInAppUpdateDialog(context);
                    }
                  },
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        const Center(
          child: Text('Powered by জাহিদ', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.grey)),
        ),
      ],
    );
  }

  Widget _settingRow(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(color: color.withAlpha(30), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 19),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      trailing: trailing ?? const Icon(Icons.chevron_right_rounded, size: 19, color: Colors.grey),
      onTap: onTap,
    );
  }

  void _showCurrencySheet(BuildContext context) {
    final sections = const [
      ('home', 'আয়-ব্যয়ের হিসাব'),
      ('dues', 'ধার-দেনা'),
      ('ledger', 'আমানত / খাতা'),
      ('savings', 'সঞ্চয়'),
      ('assets', 'স্থায়ী সম্পদ'),
    ];
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => AnimatedBuilder(
        animation: store,
        builder: (ctx, _) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('💱 প্রতি ট্যাবের মুদ্রা', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  Row(
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => store.setAllTabCurrencies('BDT'),
                        child: const Text('সব ৳', style: TextStyle(fontSize: 11.5)),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => store.setAllTabCurrencies('SAR'),
                        child: const Text('সব ﷼', style: TextStyle(fontSize: 11.5)),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...sections.map((s) {
                final cur = store.currencyCode(s.$1);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(s.$2, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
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
      ),
    );
  }

  void _showBudgetSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => AnimatedBuilder(
        animation: store,
        builder: (ctx, _) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.9,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            children: [
              const Text('📊 বাজেট ও ক্যাটাগরি', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('মোট মাসিক বাজেট', style: TextStyle(fontWeight: FontWeight.bold)),
                trailing: TextButton(
                  onPressed: () => _showBudgetDialog(context),
                  child: Text(store.monthlyBudget > 0 ? store.formatAmount(store.monthlyBudget) : 'সেট করুন'),
                ),
              ),
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('ক্যাটাগরি বাজেট', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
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
      ),
    );
  }

  void _showSecuritySheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => AnimatedBuilder(
        animation: store,
        builder: (ctx, _) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('🔒 নিরাপত্তা সেটিংস', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              if (store.pinHash.isEmpty)
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _showPinSetupDialog(context);
                  },
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('৪-ডিজিট পিন সেট করুন'),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          store.lockApp();
                        },
                        child: const Text('এখনই লক করুন'),
                      ),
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
                  title: const Text('👆 ফিঙ্গারপ্রিন্ট / Face ID আনলক', style: TextStyle(fontSize: 13.5)),
                  value: store.biometricEnabled,
                  onChanged: store.toggleBiometric,
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('🕶️ মিনিমাইজে ব্যালেন্স লুকান (Stealth)', style: TextStyle(fontSize: 13.5)),
                value: store.stealthMode,
                onChanged: store.toggleStealthMode,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showBackupSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('💾 ব্যাকআপ, রিস্টোর ও এক্সপোর্ট', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _importJsonBackup(context);
              },
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: const Text('JSON ব্যাকআপ রিস্টোর করুন'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                store.exportAndShareBackup();
              },
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('JSON ব্যাকআপ ফাইল সেভ / শেয়ার'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                store.exportExpensesCsv();
              },
              icon: const Icon(Icons.table_chart_outlined, size: 18),
              label: const Text('লেনদেন CSV এক্সপোর্ট করুন'),
            ),
          ],
        ),
      ),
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

  void _showWhatsappDialog(BuildContext context) {
    final ctrl = TextEditingController(text: store.supportWhatsapp);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('রসিদ WhatsApp নম্বর'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'আপনার WhatsApp নম্বর',
            hintText: '+9665XXXXXXXX বা +88017XXXXXXXX',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              store.setSupportWhatsapp(ctrl.text);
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
