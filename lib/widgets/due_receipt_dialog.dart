import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';
import 'person_avatar.dart';

Future<void> showDueReceiptDialog(
  BuildContext context, {
  required AppStore store,
  required String personName,
  required bool isPayment,
  required String dueType, // 'receivable' | 'payable' | 'deposit' | 'withdraw'
  required double txAmount,
  required double previousNet,
  required double currentNet,
  required String date,
  String method = '',
  String note = '',
  String section = 'dues',
  int? personSerial,
  String? customHeaderSubtitle,
  String? customBadgeText,
  String? customTxLabel,
  String? customPrevLabel,
  String? customBalanceLabel,
}) {
  return showDialog(
    context: context,
    builder: (ctx) => _DueReceiptDialog(
      store: store,
      personName: personName,
      isPayment: isPayment,
      dueType: dueType,
      txAmount: txAmount,
      previousNet: previousNet,
      currentNet: currentNet,
      date: date,
      method: method,
      note: note,
      section: section,
      personSerial: personSerial,
      customHeaderSubtitle: customHeaderSubtitle,
      customBadgeText: customBadgeText,
      customTxLabel: customTxLabel,
      customPrevLabel: customPrevLabel,
      customBalanceLabel: customBalanceLabel,
    ),
  );
}

class _DueReceiptDialog extends StatefulWidget {
  final AppStore store;
  final String personName;
  final bool isPayment;
  final String dueType;
  final double txAmount;
  final double previousNet;
  final double currentNet;
  final String date;
  final String method;
  final String note;
  final String section;
  final int? personSerial;
  final String? customHeaderSubtitle;
  final String? customBadgeText;
  final String? customTxLabel;
  final String? customPrevLabel;
  final String? customBalanceLabel;

  const _DueReceiptDialog({
    required this.store,
    required this.personName,
    required this.isPayment,
    required this.dueType,
    required this.txAmount,
    required this.previousNet,
    required this.currentNet,
    required this.date,
    required this.method,
    required this.note,
    required this.section,
    this.personSerial,
    this.customHeaderSubtitle,
    this.customBadgeText,
    this.customTxLabel,
    this.customPrevLabel,
    this.customBalanceLabel,
  });

  @override
  State<_DueReceiptDialog> createState() => _DueReceiptDialogState();
}

class _DueReceiptDialogState extends State<_DueReceiptDialog> {
  final GlobalKey _receiptKey = GlobalKey();
  bool _exporting = false;

  Future<void> _shareAsJpeg() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await Future.delayed(const Duration(milliseconds: 60));
      final boundary = _receiptKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        if (mounted) setState(() => _exporting = false);
        return;
      }

      final ui.Image uiImage = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        if (mounted) setState(() => _exporting = false);
        return;
      }

      final pngBytes = byteData.buffer.asUint8List();
      final decoded = img.decodePng(pngBytes);
      final jpgBytes = decoded != null ? img.encodeJpg(decoded, quality: 94) : pngBytes;

      final dir = await getTemporaryDirectory();
      final safeName = widget.personName.replaceAll(RegExp(r'[^\w\u0980-\u09FF]+'), '_');
      final file = File('${dir.path}/receipt_${safeName}_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await file.writeAsBytes(jpgBytes);

      final store = widget.store;
      final curRemText = store.formatAmount(widget.currentNet.abs(), section: widget.section);
      final txText = store.formatAmount(widget.txAmount, section: widget.section);
      final caption = widget.isPayment
          ? '${widget.personName} — পরিশোধ: $txText | বর্তমান বাকি: $curRemText'
          : '${widget.personName} — নতুন ধার: $txText | বর্তমান বাকি: $curRemText';

      await Share.shareXFiles([XFile(file.path, mimeType: 'image/jpeg')], text: caption);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('রসিদ তৈরি করতে সমস্যা হয়েছে। আবার চেষ্টা করুন।'), behavior: SnackBarBehavior.floating),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _editSupportWhatsapp() {
    final ctrl = TextEditingController(text: widget.store.supportWhatsapp);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('সাপোর্ট WhatsApp নম্বর'),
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
              widget.store.setSupportWhatsapp(ctrl.text);
              Navigator.pop(ctx);
              setState(() {});
            },
            child: const Text('সেভ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final preset = accentPresetFor(store.activeColor);
    final profile = store.getPersonProfile(widget.personName);
    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final bool isPayment = widget.isPayment;
    final bool isPayable = widget.dueType == 'payable';
    final Color statusColor = isPayment
        ? const Color(0xFF059669)
        : (isPayable ? const Color(0xFFE11D48) : const Color(0xFFD97706));

    // একক মুদ্রায় (রিয়াল হলে শুধু রিয়াল, টাকা হলে শুধু টাকা — কোনো কনভার্টেড বাংলা টাকা নয়)
    final String txAmountText = store.formatAmount(widget.txAmount, section: widget.section);
    final String prevRemText = store.formatAmount(widget.previousNet.abs(), section: widget.section);
    final String curRemText = store.formatAmount(widget.currentNet.abs(), section: widget.section);

    final String remStatusLabel = widget.currentNet > 0.005
        ? 'বর্তমান মোট বাকি (পাওনা)'
        : widget.currentNet < -0.005
            ? 'বর্তমান মোট বাকি (দেনা)'
            : 'সব হিসাব সম্পূর্ণ পরিশোধিত ✓';

    final String waTargetPhone = profile.phone.isNotEmpty ? profile.phone : store.supportWhatsapp;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ================= JPEG POSTER / RECEIPT CAPTURE AREA =================
            RepaintBoundary(
              key: _receiptKey,
              child: Container(
                width: 360,
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFBFF),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(65),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // ১. প্রিমিয়াম ডার্ক-নেভি ব্র্যান্ড হেডার
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [const Color(0xFF0B1224), preset.deep],
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2.5),
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(35),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.asset('assets/icon/app_icon.png', width: 38, height: 38),
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'আয়-ব্যয়ের হিসাব',
                                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  widget.customHeaderSubtitle ?? 'ডিজিটাল লেনদেন রসিদ',
                                  style: TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: statusColor,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              widget.customBadgeText ?? (isPayment ? '✓ পরিশোধ' : '+ নতুন ধার'),
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ২. মূল রসিদ বডি
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // ব্যক্তির প্রোফাইল (ছবি + নাম + মোবাইল + তারিখ)
                          Row(
                            children: [
                              PersonAvatar(
                                store: store,
                                personName: widget.personName,
                                radius: 22,
                                accentColor: statusColor,
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            widget.personName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Color(0xFF0F172A),
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        if ((widget.personSerial ?? 0) > 0) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFE2E8F0),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              '#${widget.personSerial}',
                                              style: const TextStyle(
                                                color: Color(0xFF334155),
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (profile.phone.isNotEmpty)
                                      Text(
                                        profile.phone,
                                        style: const TextStyle(
                                          color: Color(0xFF475569),
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    widget.date,
                                    style: const TextStyle(
                                      color: Color(0xFF334155),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    timeStr,
                                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 10.5),
                                  ),
                                ],
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          // সর্বশেষ লেনদেনের হাইলাইট কার্ড
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                            decoration: BoxDecoration(
                              color: statusColor.withAlpha(18),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: statusColor.withAlpha(75), width: 1.2),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  widget.customTxLabel ??
                                      (isPayment
                                          ? 'সর্বশেষ লেনদেন (পরিশোধ করা হয়েছে)'
                                          : (isPayable ? 'সর্বশেষ লেনদেন (নতুন দেনা)' : 'সর্বশেষ লেনদেন (নতুন ধার)')),
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    '${isPayment ? '−' : '+'} $txAmountText',
                                    style: TextStyle(
                                      color: statusColor,
                                      fontSize: 25,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                ),
                                if (widget.method.isNotEmpty || widget.note.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      if (widget.method.isNotEmpty) 'মাধ্যম: ${widget.method}',
                                      if (widget.note.isNotEmpty) widget.note,
                                    ].join(' • '),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xFF475569),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          // হিসাবের সারাংশ (পূর্বের বাকি ও সর্বশেষ লেনদেন)
                          Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              children: [
                                _summaryRow(widget.customPrevLabel ?? 'পূর্বের বাকি', prevRemText, const Color(0xFF334155)),
                                const SizedBox(height: 7),
                                _summaryRow(
                                  isPayment ? 'সর্বশেষ পরিশোধ' : 'সর্বশেষ ধার যোগ',
                                  '${isPayment ? '−' : '+'} $txAmountText',
                                  statusColor,
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 9),
                                  child: Divider(height: 1, color: Color(0xFFE2E8F0)),
                                ),
                                // বর্তমান মোট বাকি (সবচেয়ে স্পষ্ট)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0F172A),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          widget.customBalanceLabel ?? remStatusLabel,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Directionality(
                                        textDirection: TextDirection.ltr,
                                        child: Text(
                                          curRemText,
                                          style: const TextStyle(
                                            color: Color(0xFF34D399),
                                            fontSize: 18,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 13),

                          // ধন্যবাদ বার্তা
                          const Text(
                            'আমাদের সাথে সেবা নেওয়ার জন্য আপনাকে অনেক ধন্যবাদ।',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF1E293B),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),

                          const SizedBox(height: 10),

                          // WhatsApp যোগাযোগ বক্স (প্রফেশনাল গ্রিন ব্যাজসহ)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: const Color(0xFF25D366).withAlpha(130)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 30,
                                  height: 30,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF25D366),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.chat_rounded, color: Colors.white, size: 16),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'যেকোনো সেবা বা সমস্যায় WhatsApp-এ যোগাযোগ করুন',
                                        style: TextStyle(
                                          color: Color(0xFF065F46),
                                          fontSize: 10.8,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      if (store.supportWhatsapp.isNotEmpty)
                                        Text(
                                          'WhatsApp: ${store.supportWhatsapp}',
                                          style: const TextStyle(
                                            color: Color(0xFF047857),
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 10),
                          const Center(
                            child: Text(
                              'Powered by জাহিদ',
                              style: TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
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

            const SizedBox(height: 12),

            // ================= অ্যাকশন বাটন (ছবির বাইরে) =================
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _exporting ? null : _shareAsJpeg,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: _exporting
                        ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.share_rounded, size: 18),
                    label: Text(_exporting ? 'তৈরি হচ্ছে...' : 'JPEG শেয়ার করুন', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 8),
                // সরাসরি WhatsApp মেসেজ ওপেন বাটন
                FilledButton.icon(
                  onPressed: () async {
                    if (waTargetPhone.isEmpty) {
                      _editSupportWhatsapp();
                      return;
                    }
                    final msg = widget.isPayment
                        ? 'আসসালামু আলাইকুম ${widget.personName}, আপনার সর্বশেষ পরিশোধ: $txAmountText। বর্তমান বাকি: $curRemText। আমাদের সাথে সেবা নেওয়ার জন্য অনেক ধন্যবাদ।'
                        : 'আসসালামু আলাইকুম ${widget.personName}, আপনার নতুন হিসাব: $txAmountText। বর্তমান মোট বাকি: $curRemText। আমাদের সাথে সেবা নেওয়ার জন্য অনেক ধন্যবাদ।';
                    await openWhatsAppChat(waTargetPhone, message: msg);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.chat_rounded, size: 18),
                  label: const Text('WhatsApp', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: _editSupportWhatsapp,
                  style: TextButton.styleFrom(foregroundColor: Colors.white70),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: Text(
                    store.supportWhatsapp.isEmpty ? 'সাপোর্ট WhatsApp নম্বর যোগ করুন' : 'নম্বর এডিট',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  child: const Text('বন্ধ করুন', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value, Color valueColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFF64748B), fontSize: 12, fontWeight: FontWeight.w600)),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(value, style: TextStyle(color: valueColor, fontSize: 13.5, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}
