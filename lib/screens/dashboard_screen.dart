import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/finance_models.dart';
import '../services/cloud_sync_service.dart';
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
    final recent = store.filteredMonthExpenses.take(4).toList();
    final updater = UpdateManager.instance;
    final months = ['all', ...store.availableMonths];
    final activeMonth = months.contains(store.selectedMonth) ? store.selectedMonth : 'all';

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          store.fetchLiveRates(),
          updater.checkForUpdate(store.githubRepo, silent: true),
          CloudSyncService.instance.syncNow(),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
        children: [
          // ইন-অ্যাপ আপডেট ব্যানার (নতুন ভার্সন বা ডাউনলোড চললে)
          AnimatedBuilder(
            animation: updater,
            builder: (ctx, _) {
              if (!updater.hasUpdate && !updater.isDownloading) return const SizedBox.shrink();
              final pct = (updater.progress * 100).round();
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  themeMode: store.activeTheme,
                  borderColor: preset.color,
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                  borderRadius: 16,
                  onTap: () => showInAppUpdateDialog(context),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.system_update_rounded, color: preset.color, size: 19),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              updater.isDownloading
                                  ? 'আপডেট ডাউনলোড হচ্ছে ($pct%) — ট্যাপ করুন'
                                  : updater.readyApkPath != null
                                      ? 'আপডেট v${updater.latestVersion} প্রস্তুত! ইনস্টল করুন'
                                      : 'নতুন আপডেট v${updater.latestVersion} এসেছে! ট্যাপ করুন',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, size: 18),
                        ],
                      ),
                      if (updater.isDownloading) ...[
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: updater.totalBytes > 0 ? updater.progress : null,
                            minHeight: 4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),

          // ১. কমপ্যাক্ট ফ্ল্যাগশিপ হিরো ব্যালেন্স কার্ড (আয়-ব্যয় ও ওয়ালেট একসাথে সাজানো)
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [preset.color, preset.deep],
              ),
              boxShadow: [
                BoxShadow(
                  color: preset.color.withAlpha(78),
                  blurRadius: 18,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // টপ রো: মাস নির্বাচন + মোট সম্পদ পিল
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 1),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(30),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: activeMonth,
                          isDense: true,
                          dropdownColor: const Color(0xFF0F172A),
                          iconEnabledColor: Colors.white,
                          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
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
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(28),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            'সম্পদ: ${store.formatAmount(store.netWorth, section: 'home')}',
                            style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // ব্যালেন্স লেবেল + চোখ বাটন
                Row(
                  children: [
                    Text(
                      activeMonth == 'all' ? 'নিট ব্যালেন্স (সব মাস)' : 'নিট ব্যালেন্স (${store.formatMonthLabel(activeMonth)})',
                      style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: store.toggleHideBalances,
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          store.hideBalances ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: () => _showWalletTransferSheet(context),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(30),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.swap_horiz_rounded, color: Colors.white, size: 13),
                            SizedBox(width: 3),
                            Text('ট্রান্সফার', style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                MoneyDisplay(
                  primaryText: store.formatAmount(store.filteredNetCash, section: 'home'),
                  bdtSubText: store.bdtSubtitle(store.filteredNetCash, section: 'home'),
                  primaryStyle: const TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                  subStyle: TextStyle(
                    color: Colors.white.withAlpha(210),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 11),

                // আয় ও খরচ ইনলাইন বাটন-কার্ড (এক ক্লিকেই আয়/খরচ যোগ + মোট পরিমাণ দেখা)
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => showAddEntryBottomSheet(context, store, initialType: 'income'),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(32),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981).withAlpha(65),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.arrow_downward_rounded, color: Colors.white, size: 14),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('আয় (+)', style: TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w600)),
                                    Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          store.formatAmount(store.filteredIncome),
                                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: InkWell(
                        onTap: () => showAddEntryBottomSheet(context, store, initialType: 'expense'),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.black.withAlpha(56),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF43F5E).withAlpha(75),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 14),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('খরচ (−)', style: TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w600)),
                                    Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          store.formatAmount(store.filteredExpense),
                                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 9),

                // ৪টি ওয়ালেট স্লিম বার
                Row(
                  children: [
                    _walletChip('💵 ক্যাশ', store.formatAmount(wallets['ক্যাশ'] ?? 0)),
                    const SizedBox(width: 5),
                    _walletChip('📱 বিকাশ', store.formatAmount(wallets['বিকাশ'] ?? 0)),
                    const SizedBox(width: 5),
                    _walletChip('📲 নগদ', store.formatAmount(wallets['নগদ'] ?? 0)),
                    const SizedBox(width: 5),
                    _walletChip('🏦 ব্যাংক', store.formatAmount(wallets['ব্যাংক'] ?? 0)),
                  ],
                ),
              ],
            ),
          ),

          // মাসিক বাজেট প্রগ্রেস বার (সেট করা থাকলে)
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
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                borderRadius: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isOver ? '🚨 মাসিক বাজেট ছাড়িয়ে গেছে!' : '📊 মাসিক বাজেট ($rawPct%)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isOver ? Colors.redAccent : (isWarn ? Colors.amber : null),
                          ),
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            '${store.formatAmount(spent)} / ${store.formatAmount(store.monthlyBudget)}',
                            style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: pct,
                        minHeight: 6,
                        color: isOver ? Colors.redAccent : (isWarn ? Colors.amber : preset.color),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],

          if (alerts.isNotEmpty) ...[
            const SizedBox(height: 8),
            GlassCard(
              themeMode: store.activeTheme,
              borderColor: Colors.amber.withAlpha(140),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              borderRadius: 16,
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('⚠️ বাজেট সতর্কতা:', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.amber)),
                  ...alerts.map((a) => Text('${a['category']} (${a['pct']}%)', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700))),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          // ২. অ্যান্ড্রয়েড ফোল্ডার গ্রিড (কমপ্যাক্ট ৪×২)
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 4,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.92,
            children: [
              _folderTile(context, Icons.receipt_long_rounded, 'লেনদেন', const Color(0xFF3B82F6), () {
                Navigator.push(context, fastSlideRoute(TransactionsScreen(store: store)));
              }),
              _folderTile(context, Icons.people_alt_rounded, 'ধার-দেনা', const Color(0xFF10B981), () => onSelectTab(1)),
              _folderTile(context, Icons.menu_book_rounded, 'আমানত', const Color(0xFF8B5CF6), () {
                Navigator.push(context, fastSlideRoute(LedgerScreen(store: store)));
              }),
              _folderTile(context, Icons.savings_rounded, 'সঞ্চয়', const Color(0xFFF59E0B), () => onSelectTab(2)),
              _folderTile(context, Icons.account_balance_rounded, 'জমি-সোনা', const Color(0xFFD97706), () {
                Navigator.push(context, fastSlideRoute(SavingsAssetsScreen(store: store, initialSubTab: 2)));
              }),
              _folderTile(context, Icons.currency_exchange_rounded, 'কনভার্টার', const Color(0xFF06B6D4), () {
                Navigator.push(context, fastSlideRoute(ToolsScreen(store: store, initialSection: 0)));
              }),
              _folderTile(context, Icons.repeat_rounded, 'রিকারিং', const Color(0xFFEC4899), () {
                Navigator.push(context, fastSlideRoute(ToolsScreen(store: store, initialSection: 1)));
              }),
              _folderTile(context, Icons.pie_chart_rounded, 'মোট সম্পদ', const Color(0xFF6366F1), () {
                Navigator.push(context, fastSlideRoute(ToolsScreen(store: store, initialSection: 2)));
              }),
            ],
          ),

          const SizedBox(height: 14),

          // ৩. সাম্প্রতিক লেনদেন (কমপ্যাক্ট ৪টি)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 2),
                child: Text('সাম্প্রতিক লেনদেন', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
              ),
              TextButton(
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () {
                  Navigator.push(context, fastSlideRoute(TransactionsScreen(store: store)));
                },
                child: const Text('সব দেখুন →', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
              ),
            ],
          ),

          if (recent.isEmpty)
            GlassCard(
              themeMode: store.activeTheme,
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
              borderRadius: 18,
              child: const Center(
                child: Text('এই সময়কালে কোনো লেনদেন নেই', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey)),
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
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.black.withAlpha(46),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 9)),
            const SizedBox(height: 1),
            Directionality(
              textDirection: TextDirection.ltr,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _folderTile(BuildContext context, IconData icon, String title, Color color, VoidCallback onTap) {
    return GlassCard(
      themeMode: store.activeTheme,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
      borderRadius: 16,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withAlpha(32),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(title, maxLines: 1, style: const TextStyle(fontSize: 10.8, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _txTile(BuildContext context, ExpenseEntry entry) {
    final isInc = entry.type == 'income';
    final isTransfer = entry.type == 'transfer';
    final color = isTransfer
        ? const Color(0xFF0EA5E9)
        : (isInc ? const Color(0xFF10B981) : const Color(0xFFF43F5E));
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Dismissible(
        key: ValueKey('dash_tx_${entry.id}'),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) => _confirmDelete(context, entry.name),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 18),
          decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(16)),
          child: const Icon(Icons.delete_outline, color: Colors.white),
        ),
        onDismissed: (_) {
          store.deleteExpense(entry.id);
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('"${entry.name}" মুছে ফেলা হয়েছে'),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 5),
                action: SnackBarAction(
                  label: '↩️ ফিরিয়ে আনুন',
                  onPressed: () => store.restoreExpense(entry),
                ),
              ),
            );
        },
        child: GlassCard(
          themeMode: store.activeTheme,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          borderRadius: 16,
          onTap: isTransfer ? null : () => showAddEntryBottomSheet(context, store, existing: entry),
          child: Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: color.withAlpha(32),
                child: Icon(
                  isTransfer
                      ? Icons.swap_horiz_rounded
                      : (isInc ? Icons.arrow_downward_rounded : Icons.receipt_long_rounded),
                  color: color,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                        ),
                        if (entry.receiptBase64.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: () => _showReceiptDialog(context, entry),
                            child: const Text('📷', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      isTransfer
                          ? '${entry.category} → ${entry.wallet} • ${entry.date}'
                          : '${entry.category} • ${entry.wallet} • ${entry.date}',
                      style: TextStyle(fontSize: 10.5, color: Theme.of(context).textTheme.bodySmall?.color?.withAlpha(165)),
                    ),
                  ],
                ),
              ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  isTransfer
                      ? '⇄ ${store.formatAmount(entry.amount)}'
                      : '${isInc ? '+' : '-'}${store.formatAmount(entry.amount)}',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showWalletTransferSheet(BuildContext context) {
    String fromWallet = 'ক্যাশ';
    String toWallet = 'বিকাশ';
    String date = store.todayStr();
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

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
              const Text('⇄ ওয়ালেট ট্রান্সফার', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text(
                'এক ওয়ালেট থেকে অন্য ওয়ালেটে টাকা সরান (মোট আয় বা খরচ বাড়বে না)',
                style: TextStyle(fontSize: 11.5, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: fromWallet,
                      decoration: const InputDecoration(labelText: 'কোন ওয়ালেট থেকে', border: OutlineInputBorder(), isDense: true),
                      items: store.wallets.map((w) => DropdownMenuItem(value: w, child: Text(w))).toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setS(() {
                          fromWallet = v;
                          if (toWallet == fromWallet) {
                            toWallet = store.wallets.firstWhere((w) => w != fromWallet);
                          }
                        });
                      },
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(Icons.arrow_forward_rounded, size: 18),
                  ),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: toWallet,
                      decoration: const InputDecoration(labelText: 'কোন ওয়ালেটে', border: OutlineInputBorder(), isDense: true),
                      items: store.wallets.map((w) => DropdownMenuItem(value: w, child: Text(w))).toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setS(() {
                          toWallet = v;
                          if (fromWallet == toWallet) {
                            fromWallet = store.wallets.firstWhere((w) => w != toWallet);
                          }
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amtCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'পরিমাণ', border: OutlineInputBorder(), isDense: true),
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
              FilledButton(
                onPressed: () {
                  final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                  if (amt <= 0 || fromWallet == toWallet) return;
                  store.transferBetweenWallets(
                    fromWallet: fromWallet,
                    toWallet: toWallet,
                    amount: amt,
                    date: date,
                    note: noteCtrl.text.trim(),
                  );
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('$fromWallet → $toWallet ট্রান্সফার সম্পন্ন হয়েছে!'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                child: const Text('ট্রান্সফার সেভ করুন'),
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
