import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/finance_models.dart';
import '../services/update_manager.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';
import '../widgets/add_entry_sheet.dart';
import '../widgets/update_dialog.dart';
import 'ledger_screen.dart';
import 'savings_assets_screen.dart';
import 'tools_screen.dart';
import 'transactions_screen.dart';

class DashboardScreen extends StatelessWidget {
  final AppStore store;
  final void Function(int tabIndex) onSelectTab;

  const DashboardScreen({
    super.key,
    required this.store,
    required this.onSelectTab,
  });

  @override
  Widget build(BuildContext context) {
    final preset = accentPresetFor(store.activeColor);
    final wallets = store.filteredWalletBalances;
    final alerts = store.categoryBudgetAlerts;
    final recent = store.filteredMonthExpenses.take(6).toList();
    final updater = UpdateManager.instance;
    final months = ['all', ...store.availableMonths];
    final activeMonth = months.contains(store.selectedMonth) ? store.selectedMonth : 'all';

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          store.fetchLiveRates(),
          updater.checkForUpdate(store.githubRepo, silent: true),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          // ইন-অ্যাপ আপডেট ব্যানার (নতুন ভার্সন বা ডাউনলোড চললে দেখাবে)
          AnimatedBuilder(
            animation: updater,
            builder: (ctx, _) {
              if (!updater.hasUpdate && !updater.isDownloading) return const SizedBox.shrink();
              final pct = (updater.progress * 100).round();
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GlassCard(
                  themeMode: store.activeTheme,
                  borderColor: preset.color,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  onTap: () => showInAppUpdateDialog(context),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.system_update_rounded, color: preset.color, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              updater.isDownloading
                                  ? 'আপডেট ডাউনলোড হচ্ছে ($pct%) — ট্যাপ করে দেখুন'
                                  : updater.readyApkPath != null
                                      ? 'আপডেট v${updater.latestVersion} প্রস্তুত! ইনস্টল করুন'
                                      : 'নতুন আপডেট v${updater.latestVersion} এসেছে! ট্যাপ করুন',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, size: 18),
                        ],
                      ),
                      if (updater.isDownloading) ...[
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: updater.totalBytes > 0 ? updater.progress : null,
                            minHeight: 5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),

          // ১. হিরো ব্যালেন্স কার্ড (মাস ফিল্টার + LTR-নিরাপদ রিয়াল ও নিচে ব্র্যাকেটে টাকা)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [preset.color, preset.deep],
              ),
              boxShadow: [
                BoxShadow(
                  color: preset.color.withAlpha(85),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // উপরের সারি: মাস নির্বাচন ড্রপডাউন + মোট সম্পদ ব্যাজ
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(32),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: activeMonth,
                          isDense: true,
                          dropdownColor: const Color(0xFF0F172A),
                          iconEnabledColor: Colors.white,
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                          items: months
                              .map((m) => DropdownMenuItem(
                                    value: m,
                                    child: Text(store.formatMonthLabel(m), style: const TextStyle(color: Colors.white)),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) store.setSelectedMonth(v);
                          },
                        ),
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: () => Navigator.push(context, fastSlideRoute(ToolsScreen(store: store, initialSection: 2))),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(30),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            'সম্পদ: ${store.formatAmount(store.netWorth, section: 'home')}',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      activeMonth == 'all' ? 'নিট ব্যালেন্স (সব মাস)' : 'নিট ব্যালেন্স (${store.formatMonthLabel(activeMonth)})',
                      style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: store.toggleHideBalances,
                      borderRadius: BorderRadius.circular(18),
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: Icon(
                          store.hideBalances ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                          color: Colors.white,
                          size: 17,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                // মূল রিয়াল এক লাইনে + ব্র্যাকেটের বাংলা টাকা নিচে পরিষ্কারভাবে
                MoneyDisplay(
                  primaryText: store.formatAmount(store.filteredNetCash, section: 'home'),
                  bdtSubText: store.bdtSubtitle(store.filteredNetCash, section: 'home'),
                  primaryStyle: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                  subStyle: TextStyle(
                    color: Colors.white.withAlpha(215),
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => showAddEntryBottomSheet(context, store, initialType: 'income'),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white.withAlpha(42),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        icon: const Icon(Icons.arrow_downward_rounded, size: 17),
                        label: const Text('আয় (+)', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => showAddEntryBottomSheet(context, store, initialType: 'expense'),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.black.withAlpha(65),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        icon: const Icon(Icons.arrow_upward_rounded, size: 17),
                        label: const Text('খরচ (−)', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // ৪টি ওয়ালেট (২×২ ক্লিন গ্রিড যাতে সংখ্যা কখনো কাটা না পড়ে)
                Row(
                  children: [
                    _walletChip('💵 ক্যাশ', store.formatAmount(wallets['ক্যাশ'] ?? 0)),
                    const SizedBox(width: 6),
                    _walletChip('📱 বিকাশ', store.formatAmount(wallets['বিকাশ'] ?? 0)),
                    const SizedBox(width: 6),
                    _walletChip('📲 নগদ', store.formatAmount(wallets['নগদ'] ?? 0)),
                    const SizedBox(width: 6),
                    _walletChip('🏦 ব্যাংক', store.formatAmount(wallets['ব্যাংক'] ?? 0)),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // ২. আয় ও খরচের সারাংশ কার্ড (সিলেক্টেড মাস অনুযায়ী)
          Row(
            children: [
              Expanded(
                child: GlassCard(
                  themeMode: store.activeTheme,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('মোট আয় (+)', style: TextStyle(fontSize: 12, color: Color(0xFF10B981), fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      MoneyDisplay(
                        primaryText: store.formatAmount(store.filteredIncome),
                        primaryStyle: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Theme.of(context).textTheme.bodyLarge?.color,
                        ),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('মোট খরচ (−)', style: TextStyle(fontSize: 12, color: Color(0xFFF43F5E), fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      MoneyDisplay(
                        primaryText: store.formatAmount(store.filteredExpense),
                        primaryStyle: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Theme.of(context).textTheme.bodyLarge?.color,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // ২.৫ মাসিক বাজেট প্রগ্রেস বার (সেট করা থাকলে)
          if (store.monthlyBudget > 0) ...[
            const SizedBox(height: 10),
            Builder(builder: (_) {
              final spent = store.currentMonthExpense;
              final pct = (spent / store.monthlyBudget).clamp(0.0, 1.0);
              final rawPct = ((spent / store.monthlyBudget) * 100).round();
              final isOver = rawPct >= 100;
              final isWarn = rawPct >= 80;
              return GlassCard(
                themeMode: store.activeTheme,
                borderColor: isOver ? Colors.redAccent : (isWarn ? Colors.amber : null),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isOver ? '🚨 মাসিক বাজেট ছাড়িয়ে গেছে!' : '📊 মাসিক বাজেট ব্যবহার',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: isOver ? Colors.redAccent : (isWarn ? Colors.amber : null),
                          ),
                        ),
                        Text('$rawPct%', style: TextStyle(fontWeight: FontWeight.w800, color: isOver ? Colors.redAccent : preset.color)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: pct,
                        minHeight: 7,
                        color: isOver ? Colors.redAccent : (isWarn ? Colors.amber : preset.color),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '${store.formatAmount(spent)} / ${store.formatAmount(store.monthlyBudget)}',
                        style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],

          if (alerts.isNotEmpty) ...[
            const SizedBox(height: 10),
            GlassCard(
              themeMode: store.activeTheme,
              borderColor: Colors.amber.withAlpha(150),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('⚠️ ক্যাটাগরি বাজেট সতর্কতা (৮০%+)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.amber)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: alerts
                        .map((a) => Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text('${a['category']}: ${a['pct']}%', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            ))
                        .toList(),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),

          // ৩. অ্যান্ড্রয়েড ফোল্ডার / মডিউল গ্রিড (সব নাম পুরো দেখা যাবে, স্মুথ ওপেন)
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 10),
            child: Text('📁 সব ফোল্ডার ও অপশন', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          ),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 4,
            mainAxisSpacing: 10,
            crossAxisSpacing: 8,
            childAspectRatio: 0.84,
            children: [
              _folderTile(context, '🧾', 'লেনদেন', const Color(0xFF3B82F6), () {
                Navigator.push(context, fastSlideRoute(TransactionsScreen(store: store)));
              }),
              _folderTile(context, '🤝', 'ধার-দেনা', const Color(0xFF10B981), () => onSelectTab(1)),
              _folderTile(context, '📒', 'আমানত', const Color(0xFF8B5CF6), () {
                Navigator.push(context, fastSlideRoute(LedgerScreen(store: store)));
              }),
              _folderTile(context, '🎯', 'সঞ্চয়', const Color(0xFFF59E0B), () => onSelectTab(2)),
              _folderTile(context, '🏛️', 'জমি-সোনা', const Color(0xFFD97706), () {
                Navigator.push(context, fastSlideRoute(SavingsAssetsScreen(store: store, initialSubTab: 1)));
              }),
              _folderTile(context, '💱', 'কনভার্টার', const Color(0xFF06B6D4), () {
                Navigator.push(context, fastSlideRoute(ToolsScreen(store: store, initialSection: 0)));
              }),
              _folderTile(context, '🔁', 'রিকারিং', const Color(0xFFEC4899), () {
                Navigator.push(context, fastSlideRoute(ToolsScreen(store: store, initialSection: 1)));
              }),
              _folderTile(context, '💎', 'সম্পদ', const Color(0xFF6366F1), () {
                Navigator.push(context, fastSlideRoute(ToolsScreen(store: store, initialSection: 2)));
              }),
            ],
          ),

          const SizedBox(height: 18),

          // ৪. সাম্প্রতিক লেনদেন
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Text('সাম্প্রতিক লেনদেন', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ),
              TextButton(
                onPressed: () {
                  Navigator.push(context, fastSlideRoute(TransactionsScreen(store: store)));
                },
                child: const Text('সব দেখুন →'),
              ),
            ],
          ),

          if (recent.isEmpty)
            GlassCard(
              themeMode: store.activeTheme,
              padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
              child: const Column(
                children: [
                  Icon(Icons.account_balance_wallet_outlined, size: 40, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('এই সময়কালে কোনো লেনদেন নেই', style: TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            )
          else
            ...recent.map((entry) => RepaintBoundary(child: _txTile(context, entry))),
        ],
      ),
    );
  }

  Widget _walletChip(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withAlpha(48),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 9.5)),
            const SizedBox(height: 2),
            Directionality(
              textDirection: TextDirection.ltr,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _folderTile(BuildContext context, String emoji, String title, Color color, VoidCallback onTap) {
    return GlassCard(
      themeMode: store.activeTheme,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      borderRadius: 18,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withAlpha(36),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(child: Text(emoji, style: const TextStyle(fontSize: 18))),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(title, maxLines: 1, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _txTile(BuildContext context, ExpenseEntry entry) {
    final isInc = entry.type == 'income';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Dismissible(
        key: ValueKey('dash_tx_${entry.id}'),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) => _confirmDelete(context, entry.name),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(18)),
          child: const Icon(Icons.delete_outline, color: Colors.white),
        ),
        onDismissed: (_) => store.deleteExpense(entry.id),
        child: GlassCard(
          themeMode: store.activeTheme,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          borderRadius: 18,
          onTap: () => showAddEntryBottomSheet(context, store, existing: entry),
          child: Row(
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: (isInc ? const Color(0xFF10B981) : const Color(0xFFF43F5E)).withAlpha(34),
                child: Icon(
                  isInc ? Icons.arrow_downward_rounded : Icons.receipt_long_rounded,
                  color: isInc ? const Color(0xFF10B981) : const Color(0xFFF43F5E),
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                        ),
                        if (entry.receiptBase64.isNotEmpty) ...[
                          const SizedBox(width: 5),
                          InkWell(
                            onTap: () => _showReceiptDialog(context, entry),
                            child: const Text('📷', style: TextStyle(fontSize: 13)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${entry.category} • ${entry.wallet} • ${entry.date}',
                      style: TextStyle(fontSize: 11, color: Theme.of(context).textTheme.bodySmall?.color?.withAlpha(170)),
                    ),
                  ],
                ),
              ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  '${isInc ? '+' : '-'}${store.formatAmount(entry.amount)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: isInc ? const Color(0xFF10B981) : const Color(0xFFF43F5E),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool?> _confirmDelete(BuildContext context, String title) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('মুছে ফেলার নিশ্চিতকরণ'),
        content: Text('আপনি কি "$title" মুছে ফেলতে চান?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('না')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('হ্যাঁ, মুছুন'),
          ),
        ],
      ),
    );
  }

  void _showReceiptDialog(BuildContext context, ExpenseEntry entry) {
    try {
      final raw = entry.receiptBase64.contains(',') ? entry.receiptBase64.split(',').last : entry.receiptBase64;
      final bytes = base64Decode(raw);
      showDialog(
        context: context,
        builder: (_) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text('📷 ${entry.name}', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              ClipRRect(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ],
          ),
        ),
      );
    } catch (_) {}
  }
}
