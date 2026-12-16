class ExpenseEntry {
  final int id;
  final String name;
  final double amount;
  final String category;
  final String type; // 'expense' | 'income' | 'transfer'
  final String date; // YYYY-MM-DD
  final String wallet; // 'ক্যাশ' | 'বিকাশ' | 'নগদ' | 'ব্যাংক'
  final String receiptBase64;

  const ExpenseEntry({
    required this.id,
    required this.name,
    required this.amount,
    required this.category,
    required this.type,
    required this.date,
    this.wallet = 'ক্যাশ',
    this.receiptBase64 = '',
  });

  ExpenseEntry copyWith({
    int? id,
    String? name,
    double? amount,
    String? category,
    String? type,
    String? date,
    String? wallet,
    String? receiptBase64,
  }) {
    return ExpenseEntry(
      id: id ?? this.id,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      type: type ?? this.type,
      date: date ?? this.date,
      wallet: wallet ?? this.wallet,
      receiptBase64: receiptBase64 ?? this.receiptBase64,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'amount': amount,
        'category': category,
        'type': type,
        'date': date,
        'wallet': wallet,
        'receiptImg': receiptBase64,
      };

  factory ExpenseEntry.fromJson(Map<String, dynamic> j, int fallbackId) {
    return ExpenseEntry(
      id: (j['id'] is num) ? (j['id'] as num).toInt() : fallbackId,
      name: (j['name'] ?? '').toString(),
      amount: (j['amount'] is num)
          ? (j['amount'] as num).toDouble()
          : double.tryParse('${j['amount']}') ?? 0,
      category: (j['category'] ?? 'অন্যান্য').toString(),
      type: j['type'] == 'income' ? 'income' : (j['type'] == 'transfer' ? 'transfer' : 'expense'),
      date: (j['date'] ?? '').toString().isNotEmpty
          ? (j['date']).toString().substring(0, (j['date'].toString().length >= 10) ? 10 : j['date'].toString().length)
          : _todayStr(),
      wallet: (j['wallet'] ?? 'ক্যাশ').toString().isNotEmpty ? (j['wallet'] ?? 'ক্যাশ').toString() : 'ক্যাশ',
      receiptBase64: (j['receiptImg'] ?? '').toString(),
    );
  }
}

class DuePayment {
  final double amount;
  final String date;
  final String method;
  final String note;

  const DuePayment({
    required this.amount,
    required this.date,
    required this.method,
    this.note = '',
  });

  Map<String, dynamic> toJson() => {
        'amount': amount,
        'date': date,
        'method': method,
        'note': note,
      };

  factory DuePayment.fromJson(Map<String, dynamic> j) => DuePayment(
        amount: (j['amount'] is num) ? (j['amount'] as num).toDouble() : double.tryParse('${j['amount']}') ?? 0,
        date: (j['date'] ?? _todayStr()).toString(),
        method: (j['method'] ?? 'নগদ').toString(),
        note: (j['note'] ?? '').toString(),
      );
}

class DueProfile {
  final String id;
  final String name;
  final String currency; // '' | 'BDT' | 'SAR'

  const DueProfile({required this.id, required this.name, this.currency = ''});

  DueProfile copyWith({String? name, String? currency}) => DueProfile(
        id: id,
        name: name ?? this.name,
        currency: currency ?? this.currency,
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'currency': currency};

  factory DueProfile.fromJson(Map<String, dynamic> j) => DueProfile(
        id: (j['id'] ?? 'personal').toString(),
        name: (j['name'] ?? 'পার্সোনাল ধার').toString(),
        currency: (j['currency'] ?? '').toString(),
      );
}

class DueEntry {
  final int id;
  final String type; // 'receivable' | 'payable'
  final String person;
  final double amount;
  final String note;
  final String date;
  final String dueDate;
  final bool paid;
  final double paidAmount;
  final List<DuePayment> payments;
  final String profileId;

  const DueEntry({
    required this.id,
    required this.type,
    required this.person,
    required this.amount,
    this.note = '',
    required this.date,
    this.dueDate = '',
    this.paid = false,
    this.paidAmount = 0,
    this.payments = const [],
    this.profileId = 'personal',
  });

  double get remaining => paid ? 0 : (amount - paidAmount).clamp(0, amount).toDouble();

  DueEntry copyWith({
    String? type,
    String? person,
    double? amount,
    String? note,
    String? date,
    String? dueDate,
    bool? paid,
    double? paidAmount,
    List<DuePayment>? payments,
    String? profileId,
  }) {
    return DueEntry(
      id: id,
      type: type ?? this.type,
      person: person ?? this.person,
      amount: amount ?? this.amount,
      note: note ?? this.note,
      date: date ?? this.date,
      dueDate: dueDate ?? this.dueDate,
      paid: paid ?? this.paid,
      paidAmount: paidAmount ?? this.paidAmount,
      payments: payments ?? this.payments,
      profileId: profileId ?? this.profileId,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'person': person,
        'amount': amount,
        'note': note,
        'date': date,
        'dueDate': dueDate,
        'paid': paid,
        'paidAmount': paidAmount,
        'payments': payments.map((p) => p.toJson()).toList(),
        'profileId': profileId,
      };

  factory DueEntry.fromJson(Map<String, dynamic> j, int fallbackId) {
    final rawPayments = j['payments'];
    final List<DuePayment> pays = [];
    if (rawPayments is List) {
      for (final p in rawPayments) {
        if (p is Map<String, dynamic>) pays.add(DuePayment.fromJson(p));
      }
    }
    return DueEntry(
      id: (j['id'] is num) ? (j['id'] as num).toInt() : fallbackId,
      type: j['type'] == 'payable' ? 'payable' : 'receivable',
      person: (j['person'] ?? '').toString().trim(),
      amount: (j['amount'] is num) ? (j['amount'] as num).toDouble() : double.tryParse('${j['amount']}') ?? 0,
      note: (j['note'] ?? '').toString(),
      date: (j['date'] ?? _todayStr()).toString(),
      dueDate: (j['dueDate'] ?? '').toString(),
      paid: j['paid'] == true,
      paidAmount: (j['paidAmount'] is num) ? (j['paidAmount'] as num).toDouble() : double.tryParse('${j['paidAmount']}') ?? 0,
      payments: pays,
      profileId: (j['profileId'] ?? 'personal').toString(),
    );
  }
}

class LedgerAccount {
  final String id;
  final String name;

  const LedgerAccount({required this.id, required this.name});

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  factory LedgerAccount.fromJson(Map<String, dynamic> j) => LedgerAccount(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
      );
}

class LedgerTx {
  final int id;
  final String accountId;
  final String type; // 'deposit' | 'withdraw'
  final double amount;
  final String note;
  final String date;

  const LedgerTx({
    required this.id,
    required this.accountId,
    required this.type,
    required this.amount,
    this.note = '',
    required this.date,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'accountId': accountId,
        'type': type,
        'amount': amount,
        'note': note,
        'date': date,
      };

  factory LedgerTx.fromJson(Map<String, dynamic> j, int fallbackId) => LedgerTx(
        id: (j['id'] is num) ? (j['id'] as num).toInt() : fallbackId,
        accountId: (j['accountId'] ?? '').toString(),
        type: j['type'] == 'withdraw' ? 'withdraw' : 'deposit',
        amount: (j['amount'] is num) ? (j['amount'] as num).toDouble() : double.tryParse('${j['amount']}') ?? 0,
        note: (j['note'] ?? '').toString(),
        date: (j['date'] ?? _todayStr()).toString(),
      );
}

class SavingsGoal {
  final String name;
  final double target;

  const SavingsGoal({required this.name, required this.target});

  Map<String, dynamic> toJson() => {'name': name, 'target': target};

  factory SavingsGoal.fromJson(Map<String, dynamic> j) => SavingsGoal(
        name: (j['name'] ?? 'সঞ্চয় লক্ষ্য').toString(),
        target: (j['target'] is num) ? (j['target'] as num).toDouble() : double.tryParse('${j['target']}') ?? 0,
      );
}

class SavingsTx {
  final int id;
  final String type; // 'deposit' | 'withdraw'
  final double amount;
  final String note;
  final String category;
  final String date;

  const SavingsTx({
    required this.id,
    required this.type,
    required this.amount,
    required this.note,
    this.category = 'জরুরি ফান্ড',
    required this.date,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'amount': amount,
        'note': note,
        'category': category,
        'date': date,
      };

  factory SavingsTx.fromJson(Map<String, dynamic> j, int fallbackId) => SavingsTx(
        id: (j['id'] is num) ? (j['id'] as num).toInt() : fallbackId,
        type: j['type'] == 'withdraw' ? 'withdraw' : 'deposit',
        amount: (j['amount'] is num) ? (j['amount'] as num).toDouble() : double.tryParse('${j['amount']}') ?? 0,
        note: (j['note'] ?? '').toString(),
        category: (j['category'] ?? 'অন্যান্য').toString(),
        date: (j['date'] ?? _todayStr()).toString(),
      );
}

class SinkingFund {
  final int id;
  final String name;
  final double target;
  final double saved;

  const SinkingFund({
    required this.id,
    required this.name,
    required this.target,
    this.saved = 0,
  });

  SinkingFund copyWith({double? saved}) => SinkingFund(
        id: id,
        name: name,
        target: target,
        saved: saved ?? this.saved,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'target': target,
        'saved': saved,
      };

  factory SinkingFund.fromJson(Map<String, dynamic> j, int fallbackId) => SinkingFund(
        id: (j['id'] is num) ? (j['id'] as num).toInt() : fallbackId,
        name: (j['name'] ?? '').toString(),
        target: (j['target'] is num) ? (j['target'] as num).toDouble() : double.tryParse('${j['target']}') ?? 0,
        saved: (j['saved'] is num) ? (j['saved'] as num).toDouble() : double.tryParse('${j['saved']}') ?? 0,
      );
}

class AssetItem {
  final int id;
  final String type;
  final String name;
  final double value;
  final String qty;
  final String personOrLocation;
  final String details;
  final String date;

  const AssetItem({
    required this.id,
    required this.type,
    required this.name,
    required this.value,
    this.qty = '',
    this.personOrLocation = '',
    this.details = '',
    required this.date,
  });

  AssetItem copyWith({
    String? type,
    String? name,
    double? value,
    String? qty,
    String? personOrLocation,
    String? details,
    String? date,
  }) {
    return AssetItem(
      id: id,
      type: type ?? this.type,
      name: name ?? this.name,
      value: value ?? this.value,
      qty: qty ?? this.qty,
      personOrLocation: personOrLocation ?? this.personOrLocation,
      details: details ?? this.details,
      date: date ?? this.date,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'name': name,
        'value': value,
        'qty': qty,
        'personOrLocation': personOrLocation,
        'details': details,
        'date': date,
      };

  factory AssetItem.fromJson(Map<String, dynamic> j, int fallbackId) => AssetItem(
        id: (j['id'] is num) ? (j['id'] as num).toInt() : fallbackId,
        type: (j['type'] ?? 'জমি / প্লট').toString(),
        name: (j['name'] ?? '').toString(),
        value: (j['value'] is num) ? (j['value'] as num).toDouble() : double.tryParse('${j['value']}') ?? 0,
        qty: (j['qty'] ?? '').toString(),
        personOrLocation: (j['personOrLocation'] ?? '').toString(),
        details: (j['details'] ?? '').toString(),
        date: (j['date'] ?? _todayStr()).toString(),
      );
}

class RecurringRule {
  final int id;
  final String name;
  final double amount;
  final String category;
  final String type;
  final String wallet;
  final int dayOfMonth;
  final String lastAddedMonth;

  const RecurringRule({
    required this.id,
    required this.name,
    required this.amount,
    required this.category,
    required this.type,
    this.wallet = 'ক্যাশ',
    required this.dayOfMonth,
    required this.lastAddedMonth,
  });

  RecurringRule copyWith({String? lastAddedMonth}) => RecurringRule(
        id: id,
        name: name,
        amount: amount,
        category: category,
        type: type,
        wallet: wallet,
        dayOfMonth: dayOfMonth,
        lastAddedMonth: lastAddedMonth ?? this.lastAddedMonth,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'amount': amount,
        'category': category,
        'type': type,
        'wallet': wallet,
        'dayOfMonth': dayOfMonth,
        'lastAddedMonth': lastAddedMonth,
      };

  factory RecurringRule.fromJson(Map<String, dynamic> j, int fallbackId) => RecurringRule(
        id: (j['id'] is num) ? (j['id'] as num).toInt() : fallbackId,
        name: (j['name'] ?? '').toString(),
        amount: (j['amount'] is num) ? (j['amount'] as num).toDouble() : double.tryParse('${j['amount']}') ?? 0,
        category: (j['category'] ?? 'বিল').toString(),
        type: j['type'] == 'income' ? 'income' : 'expense',
        wallet: (j['wallet'] ?? 'ক্যাশ').toString(),
        dayOfMonth: (j['dayOfMonth'] is num) ? (j['dayOfMonth'] as num).toInt() : 1,
        lastAddedMonth: (j['lastAddedMonth'] ?? '').toString(),
      );
}


class PersonProfile {
  final String name;
  final String phone;
  final String photoBase64;
  final int serialNumber;

  const PersonProfile({
    required this.name,
    this.phone = '',
    this.photoBase64 = '',
    this.serialNumber = 0,
  });

  PersonProfile copyWith({
    String? name,
    String? phone,
    String? photoBase64,
    int? serialNumber,
  }) {
    return PersonProfile(
      name: name ?? this.name,
      phone: phone ?? this.phone,
      photoBase64: photoBase64 ?? this.photoBase64,
      serialNumber: serialNumber ?? this.serialNumber,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'phone': phone,
        'photoBase64': photoBase64,
        'serialNumber': serialNumber,
      };

  factory PersonProfile.fromJson(Map<String, dynamic> j) => PersonProfile(
        name: (j['name'] ?? '').toString().trim(),
        phone: (j['phone'] ?? '').toString().trim(),
        photoBase64: (j['photoBase64'] ?? '').toString(),
        serialNumber: (j['serialNumber'] is num) ? (j['serialNumber'] as num).toInt() : 0,
      );
}

String _todayStr() {
  final now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
}
