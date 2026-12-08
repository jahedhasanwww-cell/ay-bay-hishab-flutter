import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/finance_models.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';
import '../widgets/add_entry_sheet.dart';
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
    final accent = accentColorFor(store.activeColor);
    final wallets = store.walletBalances;
    final alerts = store.categoryBudgetAlerts;
    final recent = store.expenses.take(6).toList();

    return RefreshIndicator(
      onRefresh: () async {
        await store.fetchLiveRates();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
        children: [
          // ১. হিরো ব্যালেন্স কার্ড
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accent.withAlpha(235),
                  Color.lerp(accent, const Color(0xFF0F172A), 0.55)!,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withAlpha(80),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'নিট ব্যালেন্স (হাতে আছে)',
                      style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: store.toggleHideBalances,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          store.hideBalances ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(34),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'মোট সম্পদ: ${store.formatAmount(store.netWorth, section: 'home')}',
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  store.formatMainTotal(store.netCashBalance, section: 'home'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 16),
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
                const SizedBox(height: 14),
                // ৪টি ওয়ালেট স্ট্রিপ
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

          const SizedBox(height: 14),

          // ২. আয় ও খরচের ২টি সারাংশ কার্ড
          Row(
            children: [
              Expanded(
                child: GlassCard(
                  themeMode: store.activeTheme,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('মোট আয় (+)', style: TextStyle(fontSize: 12, color: Color(0xFF10B981), fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(
                        store.formatAmount(store.totalIncome),
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GlassCard(
                  themeMode: store.activeTheme,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('মোট খরচ (−)', style: TextStyle(fontSize: 12, color: Color(0xFFF43F5E), fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(
                        store.formatAmount(store.totalExpense),
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          if (alerts.isNotEmpty) ...[
            const SizedBox(height: 12),
            GlassCard(
              themeMode: store.activeTheme,
              borderColor: Colors.amber.withAlpha(140),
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

          const SizedBox(height: 18),

          // ৩. অ্যান্ড্রয়েড ফোল্ডার / মডিউল গ্রিড
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 10),
            child: Text('📁 সব ফোল্ডার ও অপশন', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          ),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 4,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.88,
            children: [
              _folderTile(context, '🧾', 'লেনদেন', const Color(0xFF3B82F6), () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => TransactionsScreen(store: store)));
              }),
              _folderTile(context, '🤝', 'ধার-দেনা', const Color(0xFF10B981), () => onSelectTab(1)),
              _folderTile(context, '📒', 'আমানত খাতা', const Color(0xFF8B5CF6), () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => LedgerScreen(store: store)));
              }),
              _folderTile(context, '🎯', 'সঞ্চয়', const Color(0xFFF59E0B), () => onSelectTab(2)),
              _folderTile(context, '🏛️', 'জমি ও সোনা', const Color(0xFFD97706), () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => SavingsAssetsScreen(store: store, initialSubTab: 1)));
              }),
              _folderTile(context, '💱', 'কনভার্টার', const Color(0xFF06B6D4), () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => ToolsScreen(store: store, initialSection: 0)));
              }),
              _folderTile(context, '🔁', 'রিকারিং বিল', const Color(0xFFEC4899), () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => ToolsScreen(store: store, initialSection: 1)));
              }),
              _folderTile(context, '💎', 'মোট সম্পদ', const Color(0xFF6366F1), () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => ToolsScreen(store: store, initialSection: 2)));
              }),
            ],
          ),

          const SizedBox(height: 20),

          // ৪. সাম্প্রতিক লেনদেন (সোয়াইপ টু ডিলিট + ট্যাপ এডিট)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Text('সাম্প্রতিক লেনদেন', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ),
              TextButton(
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => TransactionsScreen(store: store)));
                },
                child: const Text('সব দেখুন →'),
              ),
            ],
          ),

          if (recent.isEmpty)
            GlassCard(
              themeMode: store.activeTheme,
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              child: const Column(
                children: [
                  Icon(Icons.account_balance_wallet_outlined, size: 42, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('এখনো কোনো আয় বা খরচ যোগ করা হয়নি', style: TextStyle(fontWeight: FontWeight.w600)),
                  SizedBox(height: 4),
                  Text('নিচের "+" বাটনে ট্যাপ করে প্রথম এন্ট্রি লিখুন অথবা সেটিংস থেকে পুরোনো JSON ব্যাকআপ রিস্টোর করুন।', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            )
          else
            ...recent.map((entry) => _txTile(context, entry)),
        ],
      ),
    );
  }

  Widget _walletChip(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withAlpha(45),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 9.5)),
            const SizedBox(height: 2),
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _folderTile(BuildContext context, String emoji, String title, Color color, VoidCallback onTap) {
    return GlassCard(
      themeMode: store.activeTheme,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      borderRadius: 18,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withAlpha(38),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(child: Text(emoji, style: const TextStyle(fontSize: 19))),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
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
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(
            color: Colors.redAccent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(Icons.delete_outline, color: Colors.white),
        ),
        onDismissed: (_) => store.deleteExpense(entry.id),
        child: GlassCard(
          themeMode: store.activeTheme,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          borderRadius: 18,
          onTap: () => showAddEntryBottomSheet(context, store, existing: entry),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: (isInc ? const Color(0xFF10B981) : const Color(0xFFF43F5E)).withAlpha(35),
                child: Icon(
                  isInc ? Icons.arrow_downward_rounded : Icons.receipt_long_rounded,
                  color: isInc ? const Color(0xFF10B981) : const Color(0xFFF43F5E),
                  size: 19,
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
              Text(
                '${isInc ? '+' : '-'}${store.formatAmount(entry.amount)}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: isInc ? const Color(0xFF10B981) : const Color(0xFFF43F5E),
                ),
              ),
            ],
          ),
        ),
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
