import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/finance_models.dart';
import '../services/cloud_sync_service.dart';
import '../theme/app_themes.dart';

class AppStore extends ChangeNotifier {
  static const String _storageKey = 'ay_bay_flutter_state_v1';

  List<ExpenseEntry> expenses = [];
  String selectedMonth = 'all'; // 'all' or 'YYYY-MM'
  double monthlyBudget = 0;
  Map<String, String> tabCurrencies = {
    'home': 'BDT',
    'dues': 'BDT',
    'ledger': 'BDT',
    'savings': 'BDT',
    'assets': 'BDT',
  };
  String activeTheme = 'glass'; // light | dark | glass
  String activeColor = 'indigo'; // emerald | indigo | blue | purple | amber
  String activeLang = 'bn'; // bn | en
  bool hideBalances = false;
  bool stealthMode = false;
  String githubRepo = 'jahedhasanwww-cell/ay-bay-hishab-flutter';

  String pinHash = '';
  String pinRecovery = '';
  bool biometricEnabled = false;
  bool isLocked = false;
  bool guestModeSkippedLogin = false;

  double sarToBdtRate = 32.50;
  double usdToBdtRate = 120.0;
  double goldPerBhoriBdt = 0;
  double silverPerBhoriBdt = 0;

  SavingsGoal? savingsGoal;
  List<SavingsTx> savingsHistory = [];
  List<SinkingFund> sinkingFunds = [];

  List<DueProfile> dueProfiles = [
    const DueProfile(id: 'personal', name: 'পার্সোনাল ধার'),
  ];
  String activeDueProfileId = 'personal';
  List<DueEntry> dues = [];
  Map<String, PersonProfile> personProfiles = {};
  String supportWhatsapp = '';

  List<LedgerAccount> ledgerAccounts = [];
  String activeLedgerAccId = '';
  List<LedgerTx> ledgerTransactions = [];

  List<AssetItem> assets = [];
  List<RecurringRule> recurringRules = [];
  Map<String, double> categoryBudgets = {};
  List<String> customExpenseCategories = [];

  final List<String> _baseExpenseCategories = const [
    'খাবার',
    'যাতায়াত',
    'বিল',
    'কেনাকাটা',
    'বিনোদন',
    'স্বাস্থ্য',
    'অন্যান্য',
  ];

  List<String> get expenseCategories => [
        ..._baseExpenseCategories,
        ...customExpenseCategories.where((c) => !_baseExpenseCategories.contains(c)),
      ];

  final List<String> incomeCategories = const [
    'বেতন',
    'বোনাস',
    'ব্যবসা',
    'উপহার',
    'অন্যান্য',
  ];

  final List<String> wallets = const ['ক্যাশ', 'বিকাশ', 'নগদ', 'ব্যাংক'];

  int _nextId = 1;
  int _nextPersonSerial = 101;
  int localUpdatedAtMs = 0;

  int _genId() {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs > _nextId) {
      _nextId = nowMs + 1;
      return nowMs;
    }
    return _nextId++;
  }

  String todayStr() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  String currentMonthKey() => todayStr().substring(0, 7);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final map = jsonDecode(raw);
        if (map is Map<String, dynamic>) {
          _applyPayload(map, includeSecurity: true);
        }
      } catch (_) {}
    }
    activeTheme = normalizeThemeMode(activeTheme);
    if (pinHash.isNotEmpty) {
      isLocked = true;
    }
    processRecurringTransactions();
    notifyListeners();

    // Firebase ক্লাউড সিঙ্ক ব্যাকগ্রাউন্ডে চালু করা (অফলাইন থাকলেও অ্যাপ আটকাবে না)
    await CloudSyncService.instance.init(
      onRemoteData: applyCloudPayload,
      getLocalPayload: () => buildBackupPayload(includeSecurity: false),
    );
  }

  Future<void> save({bool syncCloud = true}) async {
    if (syncCloud) {
      localUpdatedAtMs = DateTime.now().millisecondsSinceEpoch;
    }
    final prefs = await SharedPreferences.getInstance();
    final map = buildBackupPayload(includeSecurity: true);
    await prefs.setString(_storageKey, jsonEncode(map));
    if (syncCloud) {
      CloudSyncService.instance.scheduleUpload(buildBackupPayload(includeSecurity: false));
    }
  }

  void markGuestMode({required bool skipped}) {
    guestModeSkippedLogin = skipped;
    save(syncCloud: false);
    notifyListeners();
  }

  void applyCloudPayload(Map<String, dynamic> map) {
    _applyPayload(map, includeSecurity: false);
    save(syncCloud: false);
    notifyListeners();
  }

  // =========================================================================
  // MONTH FILTERING
  // =========================================================================
  List<String> get availableMonths {
    final set = <String>{};
    for (final e in expenses) {
      if (e.date.length >= 7) set.add(e.date.substring(0, 7));
    }
    set.add(currentMonthKey());
    final list = set.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  String formatMonthLabel(String ym) {
    if (ym == 'all') return activeLang == 'en' ? 'All Months' : 'সব মাস';
    final parts = ym.split('-');
    if (parts.length < 2) return ym;
    const bnMonths = [
      'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
      'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর'
    ];
    const enMonths = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final m = (int.tryParse(parts[1]) ?? 1).clamp(1, 12);
    final name = activeLang == 'en' ? enMonths[m - 1] : bnMonths[m - 1];
    return '$name ${parts[0]}';
  }

  void setSelectedMonth(String ym) {
    selectedMonth = ym;
    HapticFeedback.selectionClick();
    save(syncCloud: false);
    notifyListeners();
  }

  List<ExpenseEntry> get filteredMonthExpenses {
    if (selectedMonth == 'all') return expenses;
    return expenses.where((e) => e.date.startsWith(selectedMonth)).toList();
  }

  double get filteredIncome => filteredMonthExpenses
      .where((e) => e.type == 'income')
      .fold(0.0, (s, e) => s + e.amount);

  double get filteredExpense => filteredMonthExpenses
      .where((e) => e.type == 'expense')
      .fold(0.0, (s, e) => s + e.amount);

  double get filteredNetCash => filteredIncome - filteredExpense;

  Map<String, double> get filteredWalletBalances {
    final map = {'ক্যাশ': 0.0, 'বিকাশ': 0.0, 'নগদ': 0.0, 'ব্যাংক': 0.0};
    for (final e in filteredMonthExpenses) {
      if (e.type == 'transfer') {
        final src = map.containsKey(e.category) ? e.category : 'ক্যাশ';
        final dst = map.containsKey(e.wallet) ? e.wallet : 'ক্যাশ';
        map[src] = (map[src] ?? 0) - e.amount;
        map[dst] = (map[dst] ?? 0) + e.amount;
      } else {
        final w = map.containsKey(e.wallet) ? e.wallet : 'ক্যাশ';
        map[w] = (map[w] ?? 0) + (e.type == 'income' ? e.amount : -e.amount);
      }
    }
    return map;
  }

  // =========================================================================
  // LTR-SAFE CURRENCY FORMATTING (NEVER FLIPS RIYAL TO THE RIGHT)
  // =========================================================================
  String get activeDueCurrency {
    for (final p in dueProfiles) {
      if (p.id == activeDueProfileId && (p.currency == 'BDT' || p.currency == 'SAR')) {
        return p.currency;
      }
    }
    return tabCurrencies['dues'] ?? 'BDT';
  }

  void setDueProfileCurrency(String profileId, String code) {
    dueProfiles = dueProfiles.map((p) => p.id == profileId ? p.copyWith(currency: code) : p).toList();
    HapticFeedback.selectionClick();
    save();
    notifyListeners();
  }

  String currencyCode(String section) {
    if (section == 'dues') return activeDueCurrency;
    return tabCurrencies[section] ?? 'BDT';
  }

  String currencySymbol(String section) => currencyCode(section) == 'SAR' ? '﷼' : '৳';

  String formatAmount(double amount, {String section = 'home'}) {
    if (hideBalances) return '${currencySymbol(section)} ••••';
    final fmt = NumberFormat('#,##0.00', 'en_US');
    final neg = amount < 0 ? '-' : '';
    final numStr = fmt.format(amount.abs());
    if (currencyCode(section) == 'SAR') {
      return '$neg\u2066﷼\u2069 $numStr';
    }
    return '$neg৳$numStr';
  }

  String? bdtSubtitle(double amount, {String section = 'home'}) {
    if (hideBalances) return null;
    if (currencyCode(section) != 'SAR' || sarToBdtRate <= 0) return null;
    final bdt = amount * sarToBdtRate;
    final fmt = NumberFormat('#,##0.00', 'en_US');
    final neg = bdt < 0 ? '-' : '';
    return '(${neg}৳${fmt.format(bdt.abs())})';
  }

  // =========================================================================
  // GLOBAL TOTALS (ALL-TIME FOR NET WORTH)
  // =========================================================================
  double get totalIncome => expenses
      .where((e) => e.type == 'income')
      .fold(0.0, (s, e) => s + e.amount);

  double get totalExpense => expenses
      .where((e) => e.type == 'expense')
      .fold(0.0, (s, e) => s + e.amount);

  double get netCashBalance => totalIncome - totalExpense;

  double get currentMonthExpense {
    final ym = selectedMonth == 'all' ? currentMonthKey() : selectedMonth;
    return expenses
        .where((e) => e.type == 'expense' && e.date.startsWith(ym))
        .fold(0.0, (s, e) => s + e.amount);
  }

  double get totalSavingsDeposit => savingsHistory
      .where((s) => s.type != 'withdraw')
      .fold(0.0, (sum, s) => sum + s.amount);

  double get totalSavingsWithdraw => savingsHistory
      .where((s) => s.type == 'withdraw')
      .fold(0.0, (sum, s) => sum + s.amount);

  double get netSavings => totalSavingsDeposit - totalSavingsWithdraw;

  double get totalAssets => assets.fold(0.0, (s, a) => s + a.value);

  List<DueEntry> get activeProfileDues =>
      dues.where((d) => d.profileId == activeDueProfileId).toList();

  double get totalReceivableAll =>
      dues.where((d) => !d.paid && d.type != 'payable').fold(0.0, (s, d) => s + d.remaining);

  double get totalPayableAll =>
      dues.where((d) => !d.paid && d.type == 'payable').fold(0.0, (s, d) => s + d.remaining);

  double get activeProfileReceivable => activeProfileDues
      .where((d) => !d.paid && d.type != 'payable')
      .fold(0.0, (s, d) => s + d.remaining);

  double get activeProfilePayable => activeProfileDues
      .where((d) => !d.paid && d.type == 'payable')
      .fold(0.0, (s, d) => s + d.remaining);

  // মোট সম্পদ সম্পূর্ণ স্বতন্ত্র — শুধু "মোট সম্পদ" ট্যাবে যোগ করা সম্পদের যোগফল
  double get netWorth => totalAssets;

  List<Map<String, dynamic>> get categoryBudgetAlerts {
    final ym = selectedMonth == 'all' ? currentMonthKey() : selectedMonth;
    final Map<String, double> spent = {};
    for (final e in expenses) {
      if (e.type == 'expense' && e.date.startsWith(ym)) {
        spent[e.category] = (spent[e.category] ?? 0) + e.amount;
      }
    }
    final List<Map<String, dynamic>> alerts = [];
    categoryBudgets.forEach((cat, limit) {
      if (limit > 0) {
        final s = spent[cat] ?? 0;
        final pct = ((s / limit) * 100).round();
        if (pct >= 80) {
          alerts.add({'category': cat, 'spent': s, 'limit': limit, 'pct': pct});
        }
      }
    });
    return alerts;
  }

  // =========================================================================
  // SECURITY (SALTED SHA-256 PIN + BIOMETRIC)
  // =========================================================================
  String hashPin(String pin) {
    final bytes = utf8.encode('ay_bay_vault_salt_v2:$pin');
    return 'sha256s:${sha256.convert(bytes)}';
  }

  void setPin(String pin, String recoveryWord) {
    pinHash = hashPin(pin);
    pinRecovery = recoveryWord.trim().toLowerCase();
    HapticFeedback.mediumImpact();
    save();
    notifyListeners();
  }

  void removePin() {
    pinHash = '';
    pinRecovery = '';
    biometricEnabled = false;
    isLocked = false;
    save();
    notifyListeners();
  }

  bool verifyPin(String entered) {
    if (pinHash.isEmpty) return true;
    final ok = entered == pinHash || hashPin(entered) == pinHash;
    if (ok) {
      isLocked = false;
      HapticFeedback.lightImpact();
      notifyListeners();
    } else {
      HapticFeedback.heavyImpact();
    }
    return ok;
  }

  bool resetPinWithRecovery(String answer, String newPin) {
    if (pinRecovery.isNotEmpty && answer.trim().toLowerCase() != pinRecovery) {
      return false;
    }
    pinHash = hashPin(newPin);
    isLocked = false;
    save();
    notifyListeners();
    return true;
  }

  void unlockByBiometric() {
    isLocked = false;
    HapticFeedback.lightImpact();
    notifyListeners();
  }

  void lockApp() {
    if (pinHash.isEmpty) return;
    isLocked = true;
    notifyListeners();
  }

  void toggleBiometric(bool enabled) {
    biometricEnabled = enabled;
    save();
    notifyListeners();
  }

  void toggleHideBalances() {
    hideBalances = !hideBalances;
    HapticFeedback.selectionClick();
    notifyListeners();
  }

  void toggleStealthMode(bool val) {
    stealthMode = val;
    save();
    notifyListeners();
  }

  // =========================================================================
  // EXPENSES, CUSTOM CATEGORIES & RECURRING
  // =========================================================================
  void addCustomCategory(String cat) {
    final c = cat.trim();
    if (c.isEmpty || expenseCategories.contains(c)) return;
    customExpenseCategories.add(c);
    save();
    notifyListeners();
  }

  void removeCustomCategory(String cat) {
    customExpenseCategories.remove(cat);
    save();
    notifyListeners();
  }

  String? addOrUpdateExpense({
    int? editId,
    required String name,
    required double amount,
    required String category,
    required String type,
    required String date,
    required String wallet,
    String receiptBase64 = '',
    bool isRecurring = false,
  }) {
    if (editId != null) {
      expenses = expenses
          .map((e) => e.id == editId
              ? e.copyWith(
                  name: name,
                  amount: amount,
                  category: category,
                  type: type,
                  date: date,
                  wallet: wallet,
                  receiptBase64: receiptBase64,
                )
              : e)
          .toList();
    } else {
      expenses.insert(
        0,
        ExpenseEntry(
          id: _genId(),
          name: name,
          amount: amount,
          category: category,
          type: type,
          date: date,
          wallet: wallet,
          receiptBase64: receiptBase64,
        ),
      );
      if (isRecurring) {
        final parts = date.split('-');
        final day = parts.length >= 3 ? (int.tryParse(parts[2]) ?? 1).clamp(1, 28) : 1;
        final ym = date.length >= 7 ? date.substring(0, 7) : currentMonthKey();
        recurringRules.add(RecurringRule(
          id: DateTime.now().millisecondsSinceEpoch,
          name: name,
          amount: amount,
          category: category,
          type: type,
          wallet: wallet,
          dayOfMonth: day,
          lastAddedMonth: ym,
        ));
      }
    }
    HapticFeedback.lightImpact();
    save();
    notifyListeners();

    if (editId == null && type != 'income' && monthlyBudget > 0) {
      final spent = currentMonthExpense;
      if (spent >= monthlyBudget) {
        return '🚨 সতর্কতা: আপনার মাসিক বাজেট ১০০% ছাড়িয়ে গেছে!';
      } else if (spent >= monthlyBudget * 0.9) {
        return '⚠️ সতর্কতা: আপনার মাসিক বাজেটের ৯০% শেষ হয়ে গেছে!';
      }
    }
    return null;
  }

  void deleteExpense(int id) {
    expenses.removeWhere((e) => e.id == id);
    HapticFeedback.mediumImpact();
    save();
    notifyListeners();
  }

  void restoreExpense(ExpenseEntry entry) {
    if (expenses.any((e) => e.id == entry.id)) return;
    expenses.insert(0, entry);
    HapticFeedback.lightImpact();
    save();
    notifyListeners();
  }

  void transferBetweenWallets({
    required String fromWallet,
    required String toWallet,
    required double amount,
    required String date,
    String note = '',
  }) {
    if (amount <= 0 || fromWallet == toWallet) return;
    final cleanNote = note.trim();
    final title = cleanNote.isNotEmpty
        ? 'ট্রান্সফার: $fromWallet → $toWallet ($cleanNote)'
        : 'ট্রান্সফার: $fromWallet → $toWallet';
    expenses.insert(
      0,
      ExpenseEntry(
        id: _genId(),
        name: title,
        amount: amount,
        category: fromWallet,
        type: 'transfer',
        date: date,
        wallet: toWallet,
      ),
    );
    HapticFeedback.lightImpact();
    save();
    notifyListeners();
  }

  void deleteRecurringRule(int id) {
    recurringRules.removeWhere((r) => r.id == id);
    save();
    notifyListeners();
  }

  void processRecurringTransactions() {
    if (recurringRules.isEmpty) return;
    final now = DateTime.now();
    final ym = currentMonthKey();
    final today = todayStr();
    bool changed = false;
    recurringRules = recurringRules.map((rule) {
      if (rule.lastAddedMonth != ym && now.day >= rule.dayOfMonth) {
        expenses.insert(
          0,
          ExpenseEntry(
            id: _genId(),
            name: '${rule.name} (মাসিক)',
            amount: rule.amount,
            category: rule.category,
            type: rule.type,
            date: today,
            wallet: rule.wallet,
          ),
        );
        changed = true;
        return rule.copyWith(lastAddedMonth: ym);
      }
      return rule;
    }).toList();
    if (changed) save();
  }

  // =========================================================================
  // DUES, PROFILES & PARTIAL PAYMENT EDIT/DELETE
  // =========================================================================
  void setActiveDueProfile(String id) {
    activeDueProfileId = id;
    notifyListeners();
  }

  void addDueProfile(String name) {
    final id = 'prof_${DateTime.now().millisecondsSinceEpoch}';
    dueProfiles.add(DueProfile(id: id, name: name.trim()));
    activeDueProfileId = id;
    save();
    notifyListeners();
  }

  void deleteDueProfile(String id) {
    if (dueProfiles.length <= 1) return;
    dueProfiles.removeWhere((p) => p.id == id);
    dues.removeWhere((d) => d.profileId == id);
    activeDueProfileId = dueProfiles.first.id;
    save();
    notifyListeners();
  }

  String _walletForPaymentMethod(String method) {
    if (method == 'বিকাশ') return 'বিকাশ';
    if (method == 'নগদ (অ্যাপ)') return 'নগদ';
    if (method == 'ব্যাংক') return 'ব্যাংক';
    return 'ক্যাশ';
  }

  void addDue({
    required String type,
    required String person,
    required double amount,
    String note = '',
    required String date,
    String dueDate = '',
    bool syncToWallet = false,
    String wallet = 'ক্যাশ',
  }) {
    final cleanPerson = person.trim();
    ensurePersonSerial(cleanPerson);
    dues.insert(
      0,
      DueEntry(
        id: _genId(),
        type: type,
        person: cleanPerson,
        amount: amount,
        note: note.trim(),
        date: date,
        dueDate: dueDate,
        profileId: activeDueProfileId,
      ),
    );
    if (syncToWallet && amount > 0) {
      final isPayable = type == 'payable';
      expenses.insert(
        0,
        ExpenseEntry(
          id: _genId(),
          name: isPayable ? 'ধার নেওয়া: $cleanPerson' : 'ধার দেওয়া: $cleanPerson',
          amount: amount,
          category: 'ধার-দেনা',
          type: isPayable ? 'income' : 'expense',
          date: date,
          wallet: wallets.contains(wallet) ? wallet : 'ক্যাশ',
        ),
      );
    }
    HapticFeedback.lightImpact();
    save();
    notifyListeners();
  }

  void updateDue(DueEntry updated) {
    final fully = updated.paidAmount >= updated.amount - 0.005;
    final normalized = updated.copyWith(paid: fully || (updated.paidAmount == 0 && updated.paid));
    dues = dues.map((d) => d.id == normalized.id ? normalized : d).toList();
    HapticFeedback.lightImpact();
    save();
    notifyListeners();
  }

  void deleteDue(int id) {
    dues.removeWhere((d) => d.id == id);
    HapticFeedback.mediumImpact();
    save();
    notifyListeners();
  }

  void restoreDue(DueEntry entry) {
    if (dues.any((d) => d.id == entry.id)) return;
    dues.insert(0, entry);
    HapticFeedback.lightImpact();
    save();
    notifyListeners();
  }

  void paySingleDue(int dueId, double payAmt, String method, String note, {String? date}) {
    final payDate = (date != null && date.isNotEmpty) ? date : todayStr();
    dues = dues.map((d) {
      if (d.id != dueId) return d;
      final applied = payAmt.clamp(0.0, d.remaining).toDouble();
      final newPaid = d.paidAmount + applied;
      final fully = newPaid >= d.amount - 0.005;
      final pays = [...d.payments, DuePayment(amount: applied, date: payDate, method: method, note: note)];
      return d.copyWith(paid: fully, paidAmount: fully ? d.amount : newPaid, payments: pays);
    }).toList();
    HapticFeedback.lightImpact();
    save();
    notifyListeners();
  }

  void updateDuePayment(int dueId, int paymentIndex, DuePayment updated) {
    dues = dues.map((d) {
      if (d.id != dueId) return d;
      final list = [...d.payments];
      if (paymentIndex < 0 || paymentIndex >= list.length) return d;
      list[paymentIndex] = updated;
      final sum = list.fold(0.0, (s, p) => s + p.amount);
      final fully = sum >= d.amount - 0.005;
      return d.copyWith(payments: list, paidAmount: fully ? d.amount : sum, paid: fully);
    }).toList();
    HapticFeedback.lightImpact();
    save();
    notifyListeners();
  }

  void deleteDuePayment(int dueId, int paymentIndex) {
    dues = dues.map((d) {
      if (d.id != dueId) return d;
      final list = [...d.payments];
      if (paymentIndex < 0 || paymentIndex >= list.length) return d;
      list.removeAt(paymentIndex);
      final sum = list.fold(0.0, (s, p) => s + p.amount);
      final fully = list.isNotEmpty && sum >= d.amount - 0.005;
      return d.copyWith(payments: list, paidAmount: sum, paid: fully);
    }).toList();
    save();
    notifyListeners();
  }

  void payPersonTotalFifo(
    String personName,
    String type,
    double payAmt,
    String method,
    String note, {
    String? date,
    bool syncToWallet = false,
  }) {
    final targetLower = personName.trim().toLowerCase();
    final today = (date != null && date.isNotEmpty) ? date : todayStr();
    final matching = dues
        .where((d) =>
            !d.paid &&
            d.profileId == activeDueProfileId &&
            d.person.trim().toLowerCase() == targetLower &&
            (type == 'payable' ? d.type == 'payable' : d.type != 'payable'))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    double left = payAmt;
    for (final id in matching.map((e) => e.id)) {
      if (left <= 0.004) break;
      dues = dues.map((d) {
        if (d.id != id) return d;
        final rem = d.remaining;
        if (rem <= 0) return d;
        final chunk = left < rem ? left : rem;
        left -= chunk;
        final newPaid = d.paidAmount + chunk;
        final fully = newPaid >= d.amount - 0.005;
        final pays = [...d.payments, DuePayment(amount: chunk, date: today, method: method, note: note)];
        return d.copyWith(paid: fully, paidAmount: fully ? d.amount : newPaid, payments: pays);
      }).toList();
    }
    if (syncToWallet && payAmt > 0) {
      final isPayable = type == 'payable';
      expenses.insert(
        0,
        ExpenseEntry(
          id: _genId(),
          name: isPayable ? 'দেনা পরিশোধ: ${personName.trim()}' : 'ধার ফেরত: ${personName.trim()}',
          amount: payAmt,
          category: 'ধার-দেনা',
          type: isPayable ? 'expense' : 'income',
          date: today,
          wallet: _walletForPaymentMethod(method),
        ),
      );
    }
    HapticFeedback.lightImpact();
    save();
    notifyListeners();
  }


  PersonProfile getPersonProfile(String personName) {
    final key = personName.trim().toLowerCase();
    return personProfiles[key] ?? PersonProfile(name: personName.trim());
  }

  int ensurePersonSerial(String personName) {
    final clean = personName.trim();
    if (clean.isEmpty) return 0;
    final key = clean.toLowerCase();
    final existing = personProfiles[key];
    if (existing != null && existing.serialNumber > 0) {
      return existing.serialNumber;
    }
    final assigned = _nextPersonSerial++;
    personProfiles[key] = (existing ?? PersonProfile(name: clean)).copyWith(
      name: clean,
      serialNumber: assigned,
    );
    return assigned;
  }

  void _ensureAllPersonSerials() {
    int maxSer = 100;
    for (final prof in personProfiles.values) {
      if (prof.serialNumber > maxSer) maxSer = prof.serialNumber;
    }
    _nextPersonSerial = maxSer + 1;
    // পুরনো থেকে নতুন ধার অনুযায়ী সবাইকে স্থায়ী সিরিয়াল নম্বর দেওয়া
    final ordered = [...dues]..sort((a, b) => a.date.compareTo(b.date));
    for (final d in ordered) {
      final clean = d.person.trim();
      if (clean.isEmpty) continue;
      final key = clean.toLowerCase();
      final existing = personProfiles[key];
      if (existing == null || existing.serialNumber <= 0) {
        personProfiles[key] = (existing ?? PersonProfile(name: clean)).copyWith(
          name: clean,
          serialNumber: _nextPersonSerial++,
        );
      }
    }
  }

  void updatePersonProfile(String personName, {String? phone, String? photoBase64}) {
    final cleanName = personName.trim();
    if (cleanName.isEmpty) return;
    final key = cleanName.toLowerCase();
    final existing = personProfiles[key] ?? PersonProfile(name: cleanName);
    personProfiles[key] = existing.copyWith(
      name: cleanName,
      phone: phone ?? existing.phone,
      photoBase64: photoBase64 ?? existing.photoBase64,
    );
    HapticFeedback.lightImpact();
    save();
    notifyListeners();
  }

  void setSupportWhatsapp(String number) {
    supportWhatsapp = number.trim();
    save();
    notifyListeners();
  }

  double personNetRemaining(String personName) {
    final targetLower = personName.trim().toLowerCase();
    double rec = 0;
    double pay = 0;
    for (final d in activeProfileDues) {
      if (d.person.trim().toLowerCase() != targetLower || d.paid) continue;
      if (d.type == 'payable') {
        pay += d.remaining;
      } else {
        rec += d.remaining;
      }
    }
    return rec - pay;
  }

  // =========================================================================
  // LEDGER (আমানত খাতা) — ADD, EDIT, DELETE
  // =========================================================================
  void addLedgerAccount(String name) {
    final id = 'acc_${DateTime.now().millisecondsSinceEpoch}';
    ledgerAccounts.add(LedgerAccount(id: id, name: name.trim()));
    activeLedgerAccId = id;
    save();
    notifyListeners();
  }

  void selectLedgerAccount(String id) {
    activeLedgerAccId = id;
    notifyListeners();
  }

  void addLedgerTx(String type, double amount, String note, String date) {
    if (activeLedgerAccId.isEmpty) return;
    ledgerTransactions.insert(
      0,
      LedgerTx(
        id: _genId(),
        accountId: activeLedgerAccId,
        type: type,
        amount: amount,
        note: note.trim(),
        date: date,
      ),
    );
    HapticFeedback.lightImpact();
    save();
    notifyListeners();
  }

  void updateLedgerTx(LedgerTx updated) {
    ledgerTransactions = ledgerTransactions.map((t) => t.id == updated.id ? updated : t).toList();
    save();
    notifyListeners();
  }

  void deleteLedgerTx(int id) {
    ledgerTransactions.removeWhere((t) => t.id == id);
    save();
    notifyListeners();
  }

  // =========================================================================
  // SAVINGS, SINKING FUNDS & ASSETS — ADD, EDIT, DELETE
  // =========================================================================
  void setSavingsGoal(String name, double target) {
    savingsGoal = target > 0 ? SavingsGoal(name: name.trim(), target: target) : null;
    save();
    notifyListeners();
  }

  void addSavingsTx(String type, double amount, String note, String category, String date) {
    savingsHistory.insert(
      0,
      SavingsTx(id: _genId(), type: type, amount: amount, note: note.trim(), category: category, date: date),
    );
    HapticFeedback.lightImpact();
    save();
    notifyListeners();
  }

  void updateSavingsTx(SavingsTx updated) {
    savingsHistory = savingsHistory.map((s) => s.id == updated.id ? updated : s).toList();
    save();
    notifyListeners();
  }

  void deleteSavingsTx(int id) {
    savingsHistory.removeWhere((s) => s.id == id);
    save();
    notifyListeners();
  }

  void addSinkingFund(String name, double target) {
    sinkingFunds.insert(
      0,
      SinkingFund(id: DateTime.now().millisecondsSinceEpoch, name: name.trim(), target: target),
    );
    save();
    notifyListeners();
  }

  void depositSinkingFund(int id, double amount) {
    sinkingFunds = sinkingFunds.map((f) => f.id == id ? f.copyWith(saved: f.saved + amount) : f).toList();
    HapticFeedback.lightImpact();
    save();
    notifyListeners();
  }

  void deleteSinkingFund(int id) {
    sinkingFunds.removeWhere((f) => f.id == id);
    save();
    notifyListeners();
  }

  void addAsset(
    String type,
    String name,
    double value,
    String qty,
    String date, {
    String personOrLocation = '',
    String details = '',
  }) {
    assets.insert(
      0,
      AssetItem(
        id: _genId(),
        type: type,
        name: name.trim(),
        value: value,
        qty: qty.trim(),
        personOrLocation: personOrLocation.trim(),
        details: details.trim(),
        date: date,
      ),
    );
    HapticFeedback.lightImpact();
    save();
    notifyListeners();
  }

  void updateAsset(AssetItem updated) {
    assets = assets.map((a) => a.id == updated.id ? updated : a).toList();
    save();
    notifyListeners();
  }

  void deleteAsset(int id) {
    assets.removeWhere((a) => a.id == id);
    save();
    notifyListeners();
  }

  void restoreAsset(AssetItem asset) {
    if (assets.any((a) => a.id == asset.id)) return;
    assets.insert(0, asset);
    HapticFeedback.lightImpact();
    save();
    notifyListeners();
  }

  // =========================================================================
  // SETTINGS, LIVE RATES & EXPORTS
  // =========================================================================
  void setTheme(String mode) {
    activeTheme = normalizeThemeMode(mode);
    HapticFeedback.selectionClick();
    save();
    notifyListeners();
  }

  void setAccentColor(String key) {
    activeColor = key;
    HapticFeedback.selectionClick();
    save();
    notifyListeners();
  }

  void setTabCurrency(String section, String code) {
    tabCurrencies[section] = code;
    HapticFeedback.selectionClick();
    save();
    notifyListeners();
  }

  void setAllTabCurrencies(String code) {
    for (final k in ['home', 'dues', 'ledger', 'savings', 'assets']) {
      tabCurrencies[k] = code;
    }
    HapticFeedback.selectionClick();
    save();
    notifyListeners();
  }

  void setSarRate(double rate) {
    if (rate > 0) {
      sarToBdtRate = rate;
      save();
      notifyListeners();
    }
  }

  void setMonthlyBudget(double budget) {
    monthlyBudget = budget < 0 ? 0 : budget;
    save();
    notifyListeners();
  }

  void setCategoryBudget(String cat, double limit) {
    if (limit > 0) {
      categoryBudgets[cat] = limit;
    } else {
      categoryBudgets.remove(cat);
    }
    save();
    notifyListeners();
  }

  void setLanguage(String lang) {
    activeLang = lang;
    save();
    notifyListeners();
  }

  void setGithubRepo(String slug) {
    final s = slug.trim();
    if (s.contains('/')) {
      githubRepo = s;
      save();
      notifyListeners();
    }
  }

  Future<bool> fetchLiveRates() async {
    try {
      final results = await Future.wait([
        http.get(Uri.parse('https://open.er-api.com/v6/latest/SAR')),
        http.get(Uri.parse('https://open.er-api.com/v6/latest/USD')),
        http.get(Uri.parse('https://api.gold-api.com/price/XAU')),
        http.get(Uri.parse('https://api.gold-api.com/price/XAG')),
      ]);
      if (results[0].statusCode == 200) {
        final d = jsonDecode(results[0].body);
        final bdt = (d['rates']?['BDT'] as num?)?.toDouble();
        if (bdt != null && bdt > 10) sarToBdtRate = double.parse(bdt.toStringAsFixed(2));
      }
      if (results[1].statusCode == 200) {
        final d = jsonDecode(results[1].body);
        final bdt = (d['rates']?['BDT'] as num?)?.toDouble();
        if (bdt != null && bdt > 50) usdToBdtRate = double.parse(bdt.toStringAsFixed(2));
      }
      if (results[2].statusCode == 200) {
        final d = jsonDecode(results[2].body);
        final oz = (d['price'] as num?)?.toDouble();
        if (oz != null && oz > 0) goldPerBhoriBdt = (oz * (11.664 / 31.1035) * usdToBdtRate).roundToDouble();
      }
      if (results[3].statusCode == 200) {
        final d = jsonDecode(results[3].body);
        final oz = (d['price'] as num?)?.toDouble();
        if (oz != null && oz > 0) silverPerBhoriBdt = (oz * (11.664 / 31.1035) * usdToBdtRate).roundToDouble();
      }
      save();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> exportExpensesCsv() async {
    final buf = StringBuffer('Date,Type,Name,Category,Wallet,Amount\n');
    for (final e in filteredMonthExpenses) {
      final safeName = e.name.replaceAll('"', '""');
      buf.writeln('${e.date},${e.type},"$safeName",${e.category},${e.wallet},${e.amount}');
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/ay-bay-transactions-${todayStr()}.csv');
    await file.writeAsString(buf.toString());
    await Share.shareXFiles([XFile(file.path)], text: 'আয়-ব্যয়ের CSV রিপোর্ট');
  }

  Map<String, dynamic> buildBackupPayload({bool includeSecurity = false}) {
    final map = <String, dynamic>{
      'app': 'amar-ay-bay',
      'version': 10,
      'exportedAt': DateTime.now().toIso8601String(),
      'localUpdatedAtMs': localUpdatedAtMs,
      'expenses': expenses.map((e) => e.toJson()).toList(),
      'monthlyBudget': monthlyBudget,
      'activeCurrency': tabCurrencies['home'] ?? 'BDT',
      'activeTheme': activeTheme,
      'activeColor': activeColor,
      'activeLang': activeLang,
      'customCategories': {'expense': customExpenseCategories},
      'savingsGoal': savingsGoal?.toJson(),
      'savingsHistory': savingsHistory.map((s) => s.toJson()).toList(),
      'sinkingFunds': sinkingFunds.map((f) => f.toJson()).toList(),
      'dues': dues.map((d) => d.toJson()).toList(),
      'dueProfiles': dueProfiles.map((p) => p.toJson()).toList(),
      'personProfiles': personProfiles.map((k, v) => MapEntry(k, v.toJson())),
      'supportWhatsapp': supportWhatsapp,
      'sarToBdtRate': sarToBdtRate,
      'assets': assets.map((a) => a.toJson()).toList(),
      'ledgerAccounts': ledgerAccounts.map((a) => a.toJson()).toList(),
      'ledgerTransactions': ledgerTransactions.map((t) => t.toJson()).toList(),
      'tabCurrencies': tabCurrencies,
      'recurringRules': recurringRules.map((r) => r.toJson()).toList(),
      'categoryBudgets': categoryBudgets,
    };
    if (includeSecurity) {
      map['pinHash'] = pinHash;
      map['pinRecovery'] = pinRecovery;
      map['biometricEnabled'] = biometricEnabled;
      map['stealthMode'] = stealthMode;
      map['githubRepo'] = githubRepo;
      map['guestModeSkippedLogin'] = guestModeSkippedLogin;
      map['selectedMonth'] = selectedMonth;
    }
    return map;
  }

  bool importBackupJson(String jsonString) {
    try {
      final parsed = jsonDecode(jsonString);
      if (parsed is! Map<String, dynamic>) return false;
      _applyPayload(parsed, includeSecurity: false);
      save();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> exportAndShareBackup() async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/ay-bay-backup-${todayStr()}.json');
    const encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString(encoder.convert(buildBackupPayload()));
    await Share.shareXFiles([XFile(file.path)], text: 'আয়-ব্যয়ের হিসাব ব্যাকআপ (${todayStr()})');
  }

  void _applyPayload(Map<String, dynamic> p, {required bool includeSecurity}) {
    int maxId = 1;
    if (p['expenses'] is List) {
      expenses = [];
      for (final item in p['expenses']) {
        if (item is Map<String, dynamic>) {
          final e = ExpenseEntry.fromJson(item, maxId++);
          if (e.amount > 0) {
            expenses.add(e);
            if (e.id >= maxId) maxId = e.id + 1;
          }
        }
      }
    }
    if (p['localUpdatedAtMs'] is num) localUpdatedAtMs = (p['localUpdatedAtMs'] as num).toInt();
    if (p['monthlyBudget'] is num) monthlyBudget = (p['monthlyBudget'] as num).toDouble();
    if (p['activeTheme'] is String) activeTheme = normalizeThemeMode(p['activeTheme']);
    if (p['activeColor'] is String) activeColor = accentPresetFor(p['activeColor']).key;
    if (p['activeLang'] is String) activeLang = p['activeLang'];
    if (p['sarToBdtRate'] is num && (p['sarToBdtRate'] as num) > 0) {
      sarToBdtRate = (p['sarToBdtRate'] as num).toDouble();
    }
    if (p['customCategories'] is Map && p['customCategories']['expense'] is List) {
      customExpenseCategories = (p['customCategories']['expense'] as List).map((e) => e.toString()).toList();
    }
    if (p['tabCurrencies'] is Map) {
      final tc = Map<String, dynamic>.from(p['tabCurrencies']);
      for (final k in ['home', 'dues', 'ledger', 'savings', 'assets']) {
        if (tc[k] == 'BDT' || tc[k] == 'SAR') tabCurrencies[k] = tc[k];
      }
    } else if (p['activeCurrency'] == 'SAR' || p['activeCurrency'] == 'BDT') {
      tabCurrencies['home'] = p['activeCurrency'];
    }
    if (p['savingsGoal'] is Map<String, dynamic>) {
      final g = SavingsGoal.fromJson(p['savingsGoal']);
      if (g.target > 0) savingsGoal = g;
    }
    if (p['savingsHistory'] is List) {
      savingsHistory = [];
      for (final item in p['savingsHistory']) {
        if (item is Map<String, dynamic>) {
          final s = SavingsTx.fromJson(item, maxId++);
          if (s.amount > 0) savingsHistory.add(s);
        }
      }
    }
    if (p['sinkingFunds'] is List) {
      sinkingFunds = [];
      for (final item in p['sinkingFunds']) {
        if (item is Map<String, dynamic>) {
          final f = SinkingFund.fromJson(item, maxId++);
          if (f.target > 0) sinkingFunds.add(f);
        }
      }
    }
    if (p['dueProfiles'] is List && (p['dueProfiles'] as List).isNotEmpty) {
      final prevProfileId = activeDueProfileId;
      dueProfiles = [];
      for (final item in p['dueProfiles']) {
        if (item is Map<String, dynamic>) dueProfiles.add(DueProfile.fromJson(item));
      }
      if (dueProfiles.isNotEmpty) {
        final stillExists = dueProfiles.any((dp) => dp.id == prevProfileId);
        activeDueProfileId = stillExists ? prevProfileId : dueProfiles.first.id;
      }
    }
    if (p['personProfiles'] is Map) {
      personProfiles = {};
      (p['personProfiles'] as Map).forEach((k, v) {
        if (v is Map) {
          final prof = PersonProfile.fromJson(Map<String, dynamic>.from(v));
          personProfiles[k.toString().toLowerCase()] = prof;
        }
      });
    }
    if (p['supportWhatsapp'] is String) {
      supportWhatsapp = (p['supportWhatsapp'] as String).trim();
    }
    if (p['dues'] is List) {
      dues = [];
      for (final item in p['dues']) {
        if (item is Map<String, dynamic>) {
          final d = DueEntry.fromJson(item, maxId++);
          if (d.amount > 0) dues.add(d);
        }
      }
    }
    if (p['assets'] is List) {
      assets = [];
      for (final item in p['assets']) {
        if (item is Map<String, dynamic>) {
          final a = AssetItem.fromJson(item, maxId++);
          if (a.value > 0) assets.add(a);
        }
      }
    }
    if (p['ledgerAccounts'] is List) {
      ledgerAccounts = [];
      for (final item in p['ledgerAccounts']) {
        if (item is Map<String, dynamic>) ledgerAccounts.add(LedgerAccount.fromJson(item));
      }
      final stillAcc = ledgerAccounts.any((a) => a.id == activeLedgerAccId);
      activeLedgerAccId = stillAcc ? activeLedgerAccId : (ledgerAccounts.isNotEmpty ? ledgerAccounts.first.id : '');
    }
    if (p['ledgerTransactions'] is List) {
      ledgerTransactions = [];
      for (final item in p['ledgerTransactions']) {
        if (item is Map<String, dynamic>) {
          final tx = LedgerTx.fromJson(item, maxId++);
          if (tx.amount > 0) ledgerTransactions.add(tx);
        }
      }
    }
    if (p['recurringRules'] is List) {
      recurringRules = [];
      for (final item in p['recurringRules']) {
        if (item is Map<String, dynamic>) {
          final r = RecurringRule.fromJson(item, maxId++);
          if (r.amount > 0) recurringRules.add(r);
        }
      }
    }
    if (p['categoryBudgets'] is Map) {
      categoryBudgets = {};
      (p['categoryBudgets'] as Map).forEach((k, v) {
        if (v is num && v > 0) categoryBudgets[k.toString()] = v.toDouble();
      });
    }
    if (includeSecurity) {
      pinHash = (p['pinHash'] ?? '').toString();
      pinRecovery = (p['pinRecovery'] ?? '').toString();
      biometricEnabled = p['biometricEnabled'] == true;
      stealthMode = p['stealthMode'] == true;
      if (p['githubRepo'] is String && (p['githubRepo'] as String).contains('/')) {
        githubRepo = p['githubRepo'];
      }
      guestModeSkippedLogin = p['guestModeSkippedLogin'] == true;
      if (p['selectedMonth'] is String && (p['selectedMonth'] as String).isNotEmpty) {
        selectedMonth = p['selectedMonth'];
      }
    }
    _nextId = maxId + 1;
    _ensureAllPersonSerials();
  }
}
