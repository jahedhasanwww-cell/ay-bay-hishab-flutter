import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../models/finance_models.dart';
import '../state/app_store.dart';

Future<void> showAddEntryBottomSheet(
  BuildContext context,
  AppStore store, {
  ExpenseEntry? existing,
  String initialType = 'expense',
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _AddEntrySheetContent(
      store: store,
      existing: existing,
      initialType: existing?.type ?? initialType,
    ),
  );
}

class _AddEntrySheetContent extends StatefulWidget {
  final AppStore store;
  final ExpenseEntry? existing;
  final String initialType;

  const _AddEntrySheetContent({
    required this.store,
    this.existing,
    required this.initialType,
  });

  @override
  State<_AddEntrySheetContent> createState() => _AddEntrySheetContentState();
}

class _AddEntrySheetContentState extends State<_AddEntrySheetContent> {
  late String _type;
  late String _category;
  late String _wallet;
  late String _date;
  late TextEditingController _nameCtrl;
  late TextEditingController _amtCtrl;
  String _receiptBase64 = '';
  bool _isRecurring = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    final cats = _type == 'income' ? widget.store.incomeCategories : widget.store.expenseCategories;
    _category = (widget.existing != null && cats.contains(widget.existing!.category))
        ? widget.existing!.category
        : cats.first;
    _wallet = widget.existing?.wallet ?? 'ক্যাশ';
    _date = widget.existing?.date ?? widget.store.todayStr();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _amtCtrl = TextEditingController(
      text: widget.existing != null ? widget.existing!.amount.toString() : '',
    );
    _receiptBase64 = widget.existing?.receiptBase64 ?? '';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amtCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickReceipt(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, maxWidth: 800, imageQuality: 70);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      setState(() {
        _receiptBase64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      });
      HapticFeedback.lightImpact();
    } catch (_) {}
  }

  void _addChip(double val) {
    final cur = double.tryParse(_amtCtrl.text.trim()) ?? 0;
    _amtCtrl.text = (cur + val).toStringAsFixed(0);
    HapticFeedback.selectionClick();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final amt = double.tryParse(_amtCtrl.text.trim()) ?? 0;
    if (name.isEmpty) {
      setState(() => _error = 'অনুগ্রহ করে বিবরণ বা নাম লিখুন।');
      return;
    }
    if (amt <= 0) {
      setState(() => _error = 'সঠিক টাকার পরিমাণ লিখুন।');
      return;
    }

    final alertMsg = widget.store.addOrUpdateExpense(
      editId: widget.existing?.id,
      name: name,
      amount: amt,
      category: _category,
      type: _type,
      date: _date,
      wallet: _wallet,
      receiptBase64: _receiptBase64,
      isRecurring: _isRecurring,
    );

    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(alertMsg ?? (widget.existing != null ? 'এন্ট্রি আপডেট হয়েছে।' : 'সফলভাবে যোগ করা হয়েছে!')),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cats = _type == 'income' ? widget.store.incomeCategories : widget.store.expenseCategories;
    if (!cats.contains(_category)) _category = cats.first;

    Uint8List? previewBytes;
    if (_receiptBase64.isNotEmpty) {
      try {
        final raw = _receiptBase64.contains(',') ? _receiptBase64.split(',').last : _receiptBase64;
        previewBytes = base64Decode(raw);
      } catch (_) {}
    }

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withAlpha(110),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              widget.existing != null ? 'লেনদেন এডিট করুন' : 'নতুন লেনদেন যোগ করুন',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'expense', label: Text('খরচ (−)')),
                ButtonSegment(value: 'income', label: Text('আয় (+)')),
              ],
              selected: {_type},
              onSelectionChanged: (s) {
                setState(() {
                  _type = s.first;
                  final newCats = _type == 'income' ? widget.store.incomeCategories : widget.store.expenseCategories;
                  _category = newCats.first;
                });
              },
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: _type == 'income' ? 'কিসের থেকে আয়?' : 'কীসে খরচ করেছেন?',
                hintText: _type == 'income' ? 'যেমন: বেতন, বোনাস' : 'যেমন: বাজার, বাস ভাড়া',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amtCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'পরিমাণ (${widget.store.currencySymbol('home')})',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [50.0, 100.0, 500.0, 1000.0]
                  .map((v) => ActionChip(
                        label: Text('+${v.toInt()}'),
                        onPressed: () => _addChip(v),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _category,
                    decoration: InputDecoration(
                      labelText: 'ক্যাটাগরি',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    items: cats.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (v) => setState(() => _category = v ?? cats.first),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _wallet,
                    decoration: InputDecoration(
                      labelText: 'ওয়ালেট',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    items: widget.store.wallets.map((w) => DropdownMenuItem(value: w, child: Text(w))).toList(),
                    onChanged: (v) => setState(() => _wallet = v ?? 'ক্যাশ'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: DateTime.tryParse(_date) ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setState(() {
                          _date = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                        });
                      }
                    },
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text(_date),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => _pickReceipt(ImageSource.gallery),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: Text(previewBytes != null ? 'রিসিট ✓' : 'রিসিট ছবি'),
                ),
              ],
            ),
            if (previewBytes != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(previewBytes, width: 52, height: 52, fit: BoxFit.cover),
                  ),
                  const SizedBox(width: 10),
                  TextButton.icon(
                    onPressed: () => setState(() => _receiptBase64 = ''),
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                    label: const Text('ছবি মুছুন', style: TextStyle(color: Colors.redAccent)),
                  ),
                ],
              ),
            ],
            if (widget.existing == null) ...[
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _isRecurring,
                onChanged: (v) => setState(() => _isRecurring = v ?? false),
                title: const Text('প্রতি মাসে এই তারিখে অটো যোগ হবে (রিকারিং বিল)', style: TextStyle(fontSize: 13)),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: Text(
                widget.existing != null ? 'আপডেট করুন' : 'সেভ করুন',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
