import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../models/finance_models.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';
import '../widgets/add_entry_sheet.dart';

class TransactionsScreen extends StatefulWidget {
  final AppStore store;

  const TransactionsScreen({super.key, required this.store});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  String _query = '';
  String _typeFilter = 'all';

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final filtered = store.filteredMonthExpenses.where((e) {
          if (_typeFilter == 'expense' && e.type != 'expense') return false;
          if (_typeFilter == 'income' && e.type != 'income') return false;
          if (_query.isNotEmpty) {
            final q = _query.toLowerCase();
            return e.name.toLowerCase().contains(q) ||
                e.category.toLowerCase().contains(q) ||
                e.wallet.toLowerCase().contains(q);
          }
          return true;
        }).toList();

        final Map<String, double> byCat = {};
        for (final e in filtered.where((x) => x.type == 'expense')) {
          byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
        }
        final chartEntries = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        final colors = [
          const Color(0xFF10B981),
          const Color(0xFF6366F1),
          const Color(0xFFF59E0B),
          const Color(0xFFF43F5E),
          const Color(0xFF06B6D4),
          const Color(0xFF8B5CF6),
        ];

        return AppBackground(
          themeMode: store.activeTheme,
          accentKey: store.activeColor,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              title: Text('🧾 লেনদেন (${store.formatMonthLabel(store.selectedMonth)})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
              actions: [
                IconButton(
                  tooltip: 'CSV এক্সপোর্ট',
                  onPressed: () => store.exportExpensesCsv(),
                  icon: const Icon(Icons.download_outlined),
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton(
              onPressed: () => showAddEntryBottomSheet(context, store),
              child: const Icon(Icons.add),
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                TextField(
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'বিবরণ, ক্যাটাগরি বা ওয়ালেট খুঁজুন...',
                    filled: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'all', label: Text('সব')),
                    ButtonSegment(value: 'expense', label: Text('খরচ')),
                    ButtonSegment(value: 'income', label: Text('আয়')),
                  ],
                  selected: {_typeFilter},
                  onSelectionChanged: (s) => setState(() => _typeFilter = s.first),
                ),
                if (chartEntries.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  GlassCard(
                    themeMode: store.activeTheme,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('খরচের বিভাজন (চার্ট)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 165,
                          child: PieChart(
                            PieChartData(
                              centerSpaceRadius: 42,
                              sectionsSpace: 2,
                              sections: List.generate(chartEntries.length, (i) {
                                final e = chartEntries[i];
                                return PieChartSectionData(
                                  value: e.value,
                                  color: colors[i % colors.length],
                                  radius: 36,
                                  title: '',
                                );
                              }),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: List.generate(chartEntries.length, (i) {
                            final e = chartEntries[i];
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(width: 10, height: 10, decoration: BoxDecoration(color: colors[i % colors.length], shape: BoxShape.circle)),
                                const SizedBox(width: 4),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text('${e.key}: ${store.formatAmount(e.value)}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                ),
                              ],
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (filtered.isEmpty)
                  GlassCard(
                    themeMode: store.activeTheme,
                    padding: const EdgeInsets.all(28),
                    child: const Center(child: Text('কোনো লেনদেন পাওয়া যায়নি।')),
                  )
                else
                  ...filtered.map((entry) => RepaintBoundary(child: _row(context, store, entry))),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, AppStore store, ExpenseEntry entry) {
    final isInc = entry.type == 'income';
    final isTransfer = entry.type == 'transfer';
    final color = isTransfer
        ? const Color(0xFF0EA5E9)
        : (isInc ? const Color(0xFF10B981) : const Color(0xFFF43F5E));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Dismissible(
        key: ValueKey('tx_all_${entry.id}'),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) => showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('মুছে ফেলার নিশ্চিতকরণ'),
            content: Text('আপনি কি "${entry.name}" মুছে ফেলতে চান?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('না')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('হ্যাঁ, মুছুন'),
              ),
            ],
          ),
        ),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(18)),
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
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          borderRadius: 18,
          onTap: isTransfer ? null : () => showAddEntryBottomSheet(context, store, existing: entry),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      isTransfer
                          ? '${entry.category} → ${entry.wallet} • ${entry.date}'
                          : '${entry.category} • ${entry.wallet} • ${entry.date}',
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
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
                  style: TextStyle(fontWeight: FontWeight.w800, color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
