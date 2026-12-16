import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../models/finance_models.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';

class TotalAssetsScreen extends StatefulWidget {
  final AppStore store;

  const TotalAssetsScreen({super.key, required this.store});

  @override
  State<TotalAssetsScreen> createState() => _TotalAssetsScreenState();
}

class _TotalAssetsScreenState extends State<TotalAssetsScreen> {
  static const List<String> _categories = [
    'জমি / প্লট',
    'স্বর্ণ / রূপা',
    'গরু / খামার',
    'কারো কাছে পাওনা',
    'ব্যাংক / নগদ',
    'ব্যবসা / শেয়ার',
    'গাড়ি / অন্যান্য',
  ];

  String _selectedFilter = 'সব';
  bool _loadingMetals = false;

  String _normalizeCategory(String raw) {
    if (_categories.contains(raw)) return raw;
    if (raw == 'জমি' || raw == 'বাড়ি') return 'জমি / প্লট';
    if (raw == 'সোনা' || raw == 'রূপা') return 'স্বর্ণ / রূপা';
    if (raw == 'বিনিয়োগ' || raw == 'শেয়ার' || raw == 'ব্যবসা') return 'ব্যবসা / শেয়ার';
    return 'গাড়ি / অন্যান্য';
  }

  IconData _iconFor(String cat) {
    switch (_normalizeCategory(cat)) {
      case 'জমি / প্লট':
        return Icons.landscape_rounded;
      case 'স্বর্ণ / রূপা':
        return Icons.diamond_rounded;
      case 'গরু / খামার':
        return Icons.pets_rounded;
      case 'কারো কাছে পাওনা':
        return Icons.handshake_rounded;
      case 'ব্যাংক / নগদ':
        return Icons.account_balance_rounded;
      case 'ব্যবসা / শেয়ার':
        return Icons.storefront_rounded;
      default:
        return Icons.inventory_2_rounded;
    }
  }

  Color _colorFor(String cat) {
    switch (_normalizeCategory(cat)) {
      case 'জমি / প্লট':
        return const Color(0xFF10B981);
      case 'স্বর্ণ / রূপা':
        return const Color(0xFFF59E0B);
      case 'গরু / খামার':
        return const Color(0xFFD97706);
      case 'কারো কাছে পাওনা':
        return const Color(0xFF0EA5E9);
      case 'ব্যাংক / নগদ':
        return const Color(0xFF6366F1);
      case 'ব্যবসা / শেয়ার':
        return const Color(0xFF8B5CF6);
      default:
        return const Color(0xFF64748B);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final preset = accentPresetFor(store.activeColor);
        final isDark = isDarkThemeMode(store.activeTheme);
        final allAssets = store.assets;
        final filtered = _selectedFilter == 'সব'
            ? allAssets
            : allAssets.where((a) => _normalizeCategory(a.type) == _selectedFilter).toList();
        final filteredTotal = filtered.fold(0.0, (s, a) => s + a.value);

        return AppBackground(
          themeMode: store.activeTheme,
          accentKey: store.activeColor,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              title: const Text('💎 মোট সম্পদ', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
              actions: [
                IconButton(
                  tooltip: 'সম্পদের রিপোর্ট শেয়ার',
                  onPressed: allAssets.isEmpty ? null : () => _shareAssetsReport(store),
                  icon: const Icon(Icons.share_rounded, size: 20),
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => _showAssetSheet(context, store),
              icon: const Icon(Icons.add_rounded),
              label: const Text('নতুন সম্পদ', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
              children: [
                // ১. প্রিমিয়াম হিরো কার্ড (শুধু এই ট্যাবের সম্পদের যোগফল)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [preset.color, preset.deep],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: preset.color.withAlpha(72),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'মোট সম্পদের পরিমাণ (স্বতন্ত্র হিসাব)',
                              style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ),
                          // আলাদা মুদ্রা সুইচ (৳ / ﷼)
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(28),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.all(2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _currencyBtn(store, 'BDT', '৳'),
                                _currencyBtn(store, 'SAR', '﷼'),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      MoneyDisplay(
                        primaryText: store.formatAmount(store.totalAssets, section: 'assets'),
                        bdtSubText: store.bdtSubtitle(store.totalAssets, section: 'assets'),
                        primaryStyle: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800),
                        subStyle: TextStyle(color: Colors.white.withAlpha(210), fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'মোট ${allAssets.length}টি সম্পদ তালিকাভুক্ত • দৈনিক খরচ বা ধার-দেনা থেকে সম্পূর্ণ আলাদা',
                        style: TextStyle(color: Colors.white.withAlpha(200), fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // ২. লাইভ সোনা ও রূপার ভরি রেট (কমপ্যাক্ট কার্ড)
                GlassCard(
                  themeMode: store.activeTheme,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  borderRadius: 16,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '🪙 সোনা: ${store.goldPerBhoriBdt > 0 ? '৳${store.goldPerBhoriBdt.toStringAsFixed(0)}/ভরি' : 'রেট আনুন'}  •  রূপা: ${store.silverPerBhoriBdt > 0 ? '৳${store.silverPerBhoriBdt.toStringAsFixed(0)}/ভরি' : '---'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: _loadingMetals
                            ? null
                            : () async {
                                setState(() => _loadingMetals = true);
                                await store.fetchLiveRates();
                                if (mounted) setState(() => _loadingMetals = false);
                              },
                        child: Text(_loadingMetals ? 'লোড...' : '🔄 রেট', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // ৩. ক্যাটাগরি ফিল্টার চিপস
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterChip('সব', allAssets.length),
                      ..._categories.map((c) {
                        final count = allAssets.where((a) => _normalizeCategory(a.type) == c).length;
                        return _filterChip(c, count);
                      }),
                    ],
                  ),
                ),

                if (_selectedFilter != 'সব') ...[
                  const SizedBox(height: 8),
                  GlassCard(
                    themeMode: store.activeTheme,
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                    borderRadius: 14,
                    borderColor: _colorFor(_selectedFilter).withAlpha(110),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '$_selectedFilter (${filtered.length}টি)',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: _colorFor(_selectedFilter)),
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            store.formatAmount(filteredTotal, section: 'assets'),
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: _colorFor(_selectedFilter)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),

                // ৪. সম্পদের বিস্তারিত তালিকা
                if (filtered.isEmpty)
                  GlassCard(
                    themeMode: store.activeTheme,
                    padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                    child: Column(
                      children: [
                        Icon(Icons.account_balance_wallet_outlined, size: 40, color: isDark ? Colors.white38 : Colors.black26),
                        const SizedBox(height: 8),
                        const Text('এই তালিকায় কোনো সম্পদ নেই', style: TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        const Text(
                          'জমি, স্বর্ণ, গরু, কারো কাছে পাওনা বা ব্যাংক জমা যোগ করতে নিচের "+ নতুন সম্পদ" বাটনে ট্যাপ করুন।',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11.5, color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                else
                  ...filtered.map((a) {
                    final cat = _normalizeCategory(a.type);
                    final color = _colorFor(cat);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: GlassCard(
                        themeMode: store.activeTheme,
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                        borderRadius: 17,
                        onTap: () => _showAssetSheet(context, store, existing: a),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: color.withAlpha(30),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(_iconFor(cat), color: color, size: 20),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        a.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$cat${a.qty.isNotEmpty ? ' • ${a.qty}' : ''} • ${a.date}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Text(
                                        store.formatAmount(a.value, section: 'assets'),
                                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: color),
                                      ),
                                    ),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(8),
                                      onTap: () => _confirmDelete(context, store, a),
                                      child: const Padding(
                                        padding: EdgeInsets.only(top: 3, left: 6),
                                        child: Icon(Icons.delete_outline, size: 17, color: Colors.redAccent),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (a.personOrLocation.isNotEmpty || a.details.isNotEmpty) ...[
                              const SizedBox(height: 7),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.white.withAlpha(10) : Colors.black.withAlpha(8),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (a.personOrLocation.isNotEmpty)
                                      Text(
                                        '📍 ${a.personOrLocation}',
                                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                                      ),
                                    if (a.details.isNotEmpty)
                                      Text(
                                        '📝 ${a.details}',
                                        style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white70 : Colors.black87),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _currencyBtn(AppStore store, String code, String symbol) {
    final active = store.currencyCode('assets') == code;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => store.setTabCurrency('assets', code),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          symbol,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: active ? const Color(0xFF0F172A) : Colors.white70,
          ),
        ),
      ),
    );
  }

  Widget _filterChip(String label, int count) {
    final sel = _selectedFilter == label;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        visualDensity: VisualDensity.compact,
        showCheckmark: false,
        label: Text(
          count > 0 ? '$label ($count)' : label,
          style: TextStyle(fontSize: 11.5, fontWeight: sel ? FontWeight.w800 : FontWeight.w600),
        ),
        selected: sel,
        onSelected: (_) => setState(() => _selectedFilter = label),
      ),
    );
  }

  void _shareAssetsReport(AppStore store) {
    final buf = StringBuffer();
    buf.writeln('💎 মোট সম্পদের পূর্ণাঙ্গ তালিকা (${store.todayStr()})');
    buf.writeln('মোট সম্পদ: ${store.formatAmount(store.totalAssets, section: 'assets')}');
    buf.writeln('মোট আইটেম: ${store.assets.length}টি');
    buf.writeln('');
    for (int i = 0; i < store.assets.length; i++) {
      final a = store.assets[i];
      buf.writeln('${i + 1}. ${a.name} (${_normalizeCategory(a.type)}) — ${store.formatAmount(a.value, section: 'assets')}');
      if (a.qty.isNotEmpty) buf.writeln('   পরিমাণ: ${a.qty}');
      if (a.personOrLocation.isNotEmpty) buf.writeln('   ব্যক্তি/অবস্থান: ${a.personOrLocation}');
      if (a.details.isNotEmpty) buf.writeln('   বিস্তারিত: ${a.details}');
    }
    buf.writeln('');
    buf.writeln('— আয়-ব্যয়ের হিসাব (Powered by জাহিদ)');
    Share.share(buf.toString());
  }

  void _confirmDelete(BuildContext context, AppStore store, AssetItem asset) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('মুছে ফেলার নিশ্চিতকরণ'),
        content: Text('আপনি কি "${asset.name}" মোট সম্পদ তালিকা থেকে মুছে ফেলতে চান?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('না')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              store.deleteAsset(asset.id);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text('"${asset.name}" মুছে ফেলা হয়েছে'),
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 5),
                    action: SnackBarAction(
                      label: '↩️ ফিরিয়ে আনুন',
                      onPressed: () => store.restoreAsset(asset),
                    ),
                  ),
                );
            },
            child: const Text('হ্যাঁ, মুছুন'),
          ),
        ],
      ),
    );
  }

  Map<String, String> _labelsFor(String type) {
    switch (type) {
      case 'জমি / প্লট':
        return {
          'name': 'জমির নাম / বিবরণ (যেমন: পশ্চিমের জমি)',
          'qty': 'জমির পরিমাণ (যেমন: ১০ শতাংশ / ৫ কাঠা)',
          'loc': 'অবস্থান / মৌজা / দাগ-খতিয়ান',
          'details': 'দলিল বা বিস্তারিত নোট (ঐচ্ছিক)',
          'val': 'বর্তমান বাজারমূল্য',
        };
      case 'স্বর্ণ / রূপা':
        return {
          'name': 'বিবরণ (যেমন: ২২ ক্যারেট স্বর্ণের চেইন)',
          'qty': 'ওজন / পরিমাণ (যেমন: ৩ ভরি ৪ আনা)',
          'loc': 'কোথায় রাখা আছে / দোকান (ঐচ্ছিক)',
          'details': 'ক্যারেট বা বিস্তারিত নোট (ঐচ্ছিক)',
          'val': 'মোট আনুমানিক মূল্য',
        };
      case 'গরু / খামার':
        return {
          'name': 'পশু / খামারের নাম (যেমন: দেশি ষাঁড় গরু)',
          'qty': 'সংখ্যা (যেমন: ৪টি গরু / ১০টি ছাগল)',
          'loc': 'কোথায় রাখা / কার কাছে আছে (ঐচ্ছিক)',
          'details': 'জাত, বয়স বা বিস্তারিত নোট (ঐচ্ছিক)',
          'val': 'মোট আনুমানিক মূল্য',
        };
      case 'কারো কাছে পাওনা':
        return {
          'name': 'কার কাছ থেকে পাবেন (ব্যক্তির নাম)',
          'qty': 'মোবাইল নম্বর বা কিস্তি (ঐচ্ছিক)',
          'loc': 'ঠিকানা / সম্পর্ক (ঐচ্ছিক)',
          'details': 'কোন বাবদ পাবেন (বিস্তারিত লিখুন)',
          'val': 'পাওনা টাকার পরিমাণ',
        };
      case 'ব্যাংক / নগদ':
        return {
          'name': 'ব্যাংক / অ্যাকাউন্টের নাম (যেমন: ইসলামী ব্যাংক FDR)',
          'qty': 'অ্যাকাউন্ট / মেয়াদ (ঐচ্ছিক)',
          'loc': 'শাখা / ধরন (ঐচ্ছিক)',
          'details': 'বিস্তারিত নোট (ঐচ্ছিক)',
          'val': 'মোট জমার পরিমাণ',
        };
      case 'ব্যবসা / শেয়ার':
        return {
          'name': 'ব্যবসা / শেয়ারের নাম',
          'qty': 'অংশীদারিত্ব / শেয়ার সংখ্যা (ঐচ্ছিক)',
          'loc': 'অবস্থান / পার্টনারের নাম (ঐচ্ছিক)',
          'details': 'কোন খাতে বিনিয়োগ ও বিস্তারিত (ঐচ্ছিক)',
          'val': 'মোট মূলধন / বর্তমান মূল্য',
        };
      default:
        return {
          'name': 'সম্পদের নাম / বিবরণ',
          'qty': 'পরিমাণ / সংখ্যা (ঐচ্ছিক)',
          'loc': 'ব্যক্তি বা অবস্থান (ঐচ্ছিক)',
          'details': 'বিস্তারিত বিবরণ (ঐচ্ছিক)',
          'val': 'বর্তমান মূল্য',
        };
    }
  }

  void _showAssetSheet(BuildContext context, AppStore store, {AssetItem? existing}) {
    String type = existing != null ? _normalizeCategory(existing.type) : _categories.first;
    String date = existing?.date ?? store.todayStr();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final qtyCtrl = TextEditingController(text: existing?.qty ?? '');
    final locCtrl = TextEditingController(text: existing?.personOrLocation ?? '');
    final detailsCtrl = TextEditingController(text: existing?.details ?? '');
    final valCtrl = TextEditingController(text: existing != null ? existing.value.toString() : '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final labels = _labelsFor(type);
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing != null ? 'সম্পদ এডিট করুন' : 'নতুন সম্পদ যোগ করুন',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'সম্পদের ক্যাটাগরি', border: OutlineInputBorder(), isDense: true),
                  items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) => setS(() => type = v ?? _categories.first),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: labels['name'], border: const OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: valCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: '${labels['val']} (${store.currencySymbol('assets')})',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qtyCtrl,
                  decoration: InputDecoration(labelText: labels['qty'], border: const OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locCtrl,
                  decoration: InputDecoration(labelText: labels['loc'], border: const OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: detailsCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(labelText: labels['details'], border: const OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: DateTime.tryParse(date) ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) {
                      setS(() => date = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
                    }
                  },
                  icon: const Icon(Icons.calendar_today, size: 15),
                  label: Text('তারিখ: $date'),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () {
                    final v = double.tryParse(valCtrl.text.trim()) ?? 0;
                    if (nameCtrl.text.trim().isEmpty || v <= 0) return;
                    if (existing != null) {
                      store.updateAsset(existing.copyWith(
                        type: type,
                        name: nameCtrl.text.trim(),
                        value: v,
                        qty: qtyCtrl.text.trim(),
                        personOrLocation: locCtrl.text.trim(),
                        details: detailsCtrl.text.trim(),
                        date: date,
                      ));
                    } else {
                      store.addAsset(
                        type,
                        nameCtrl.text,
                        v,
                        qtyCtrl.text,
                        date,
                        personOrLocation: locCtrl.text,
                        details: detailsCtrl.text,
                      );
                    }
                    Navigator.pop(ctx);
                  },
                  child: Text(existing != null ? 'আপডেট করুন' : 'সেভ করুন'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
