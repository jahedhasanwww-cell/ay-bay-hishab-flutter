import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../state/app_store.dart';

class PersonAvatar extends StatelessWidget {
  final AppStore store;
  final String personName;
  final double radius;
  final Color accentColor;
  final VoidCallback? onTap;

  const PersonAvatar({
    super.key,
    required this.store,
    required this.personName,
    this.radius = 21,
    this.accentColor = const Color(0xFF10B981),
    this.onTap,
  });

  Uint8List? _decodePhoto(String b64) {
    if (b64.isEmpty) return null;
    try {
      final raw = b64.contains(',') ? b64.split(',').last : b64;
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final prof = store.getPersonProfile(personName);
    final bytes = _decodePhoto(prof.photoBase64);
    final initial = personName.trim().isNotEmpty ? personName.trim()[0].toUpperCase() : '?';

    Widget avatar = Container(
      padding: const EdgeInsets.all(1.8),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: accentColor.withAlpha(140), width: 1.5),
      ),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: accentColor.withAlpha(32),
        backgroundImage: bytes != null ? MemoryImage(bytes) : null,
        child: bytes == null
            ? Text(
                initial,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: radius * 0.78,
                  color: accentColor,
                ),
              )
            : null,
      ),
    );

    if (onTap == null) return avatar;
    return GestureDetector(onTap: onTap, child: avatar);
  }
}

Future<bool> openWhatsAppChat(String rawPhone, {String message = ''}) async {
  final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return false;
  final encoded = Uri.encodeComponent(message);
  final uri = Uri.parse(
    message.isNotEmpty ? 'https://wa.me/$digits?text=$encoded' : 'https://wa.me/$digits',
  );
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

void showEditPersonProfileSheet(BuildContext context, AppStore store, String personName) {
  final existing = store.getPersonProfile(personName);
  final phoneCtrl = TextEditingController(text: existing.phone);
  String photoB64 = existing.photoBase64;
  final picker = ImagePicker();

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        Uint8List? previewBytes;
        if (photoB64.isNotEmpty) {
          try {
            previewBytes = base64Decode(photoB64.contains(',') ? photoB64.split(',').last : photoB64);
          } catch (_) {}
        }

        Future<void> pick(ImageSource source) async {
          try {
            final file = await picker.pickImage(
              source: source,
              maxWidth: 260,
              maxHeight: 260,
              imageQuality: 74,
            );
            if (file == null) return;
            final bytes = await file.readAsBytes();
            setS(() => photoB64 = base64Encode(bytes));
          } catch (_) {}
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '$personName — প্রোফাইল সেটিংস',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              Center(
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    CircleAvatar(
                      radius: 44,
                      backgroundColor: Theme.of(ctx).colorScheme.primary.withAlpha(32),
                      backgroundImage: previewBytes != null ? MemoryImage(previewBytes) : null,
                      child: previewBytes == null
                          ? Text(
                              personName.trim().isNotEmpty ? personName.trim()[0].toUpperCase() : '?',
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: Theme.of(ctx).colorScheme.primary,
                              ),
                            )
                          : null,
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: Theme.of(ctx).colorScheme.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: IconButton(
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        padding: EdgeInsets.zero,
                        onPressed: () => pick(ImageSource.gallery),
                        icon: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 16),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => pick(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined, size: 16),
                    label: const Text('গ্যালারি', style: TextStyle(fontSize: 12)),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => pick(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined, size: 16),
                    label: const Text('ক্যামেরা', style: TextStyle(fontSize: 12)),
                  ),
                  if (photoB64.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'ছবি মুছুন',
                      onPressed: () => setS(() => photoB64 = ''),
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'মোবাইল / WhatsApp নম্বর',
                  hintText: 'যেমন: +9665XXXXXXXX বা +88017XXXXXXXX',
                  prefixIcon: const Icon(Icons.phone_outlined, size: 19),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  store.updatePersonProfile(
                    personName,
                    phone: phoneCtrl.text.trim(),
                    photoBase64: photoB64,
                  );
                  Navigator.pop(ctx);
                },
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
                child: const Text('প্রোফাইল সেভ করুন', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      },
    ),
  );
}
