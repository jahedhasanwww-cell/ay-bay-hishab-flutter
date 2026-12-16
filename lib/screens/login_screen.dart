import 'package:flutter/material.dart';
import '../services/cloud_sync_service.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';

class LoginScreen extends StatefulWidget {
  final AppStore store;
  final bool isModal;

  const LoginScreen({
    super.key,
    required this.store,
    this.isModal = false,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _showEmailForm = false;
  bool _isRegister = false;
  bool _obscure = true;
  String? _errorText;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleLogin() async {
    setState(() => _errorText = null);
    final err = await CloudSyncService.instance.signInWithGoogle();
    if (!mounted) return;
    if (err == null) {
      widget.store.markGuestMode(skipped: true);
      if (widget.isModal) {
        Navigator.pop(context, true);
      }
    } else if (err != 'cancelled') {
      setState(() => _errorText = err);
    }
  }

  Future<void> _handleEmailSubmit() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorText = 'সঠিক ইমেইল ঠিকানা লিখুন।');
      return;
    }
    if (pass.length < 6) {
      setState(() => _errorText = 'কমপক্ষে ৬ অক্ষরের পাসওয়ার্ড দিন।');
      return;
    }
    setState(() => _errorText = null);
    final err = _isRegister
        ? await CloudSyncService.instance.registerWithEmail(email, pass)
        : await CloudSyncService.instance.signInWithEmail(email, pass);
    if (!mounted) return;
    if (err == null) {
      widget.store.markGuestMode(skipped: true);
      if (widget.isModal) {
        Navigator.pop(context, true);
      }
    } else {
      setState(() => _errorText = err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cloud = CloudSyncService.instance;
    final preset = accentPresetFor(widget.store.activeColor);
    final isDark = isDarkThemeMode(widget.store.activeTheme);

    return AppBackground(
      themeMode: widget.store.activeTheme,
      accentKey: widget.store.activeColor,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: widget.isModal
            ? AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                title: const Text('অ্যাকাউন্ট লগইন', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
              )
            : null,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
              child: AnimatedBuilder(
                animation: cloud,
                builder: (context, _) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // লোগো ও পরিচিতি
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(26),
                          gradient: LinearGradient(colors: [preset.color, preset.deep]),
                          boxShadow: [
                            BoxShadow(
                              color: preset.color.withAlpha(90),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Image.asset('assets/icon/app_icon.png', width: 82, height: 82),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'আয়-ব্যয়ের হিসাব',
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'লগইন করলে আপনার সব পুরনো হিসাব অটোমেটিক চলে আসবে এবং ক্লাউডে সুরক্ষিত থাকবে।',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? Colors.white70 : Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 24),

                      GlassCard(
                        themeMode: widget.store.activeTheme,
                        padding: const EdgeInsets.all(18),
                        borderRadius: 24,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // ১. Google দিয়ে সরাসরি লগইন বাটন
                            SizedBox(
                              height: 50,
                              child: ElevatedButton(
                                onPressed: cloud.isBusy ? null : _handleGoogleLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isDark ? Colors.white : const Color(0xFF0F172A),
                                  foregroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                                ),
                                child: cloud.isBusy
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(strokeWidth: 2.5),
                                      )
                                    : Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Container(
                                            width: 24,
                                            height: 24,
                                            decoration: const BoxDecoration(
                                              color: Colors.white,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Center(
                                              child: Text(
                                                'G',
                                                style: TextStyle(
                                                  color: Color(0xFF4285F4),
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 15,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          const Text(
                                            'Google দিয়ে লগইন করুন',
                                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                                          ),
                                        ],
                                      ),
                              ),
                            ),

                            const SizedBox(height: 12),

                            // ২. ইমেইল ও পাসওয়ার্ড অপশন টগল
                            OutlinedButton.icon(
                              onPressed: () => setState(() {
                                _showEmailForm = !_showEmailForm;
                                _errorText = null;
                              }),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.email_outlined, size: 18),
                              label: Text(
                                _showEmailForm ? 'ইমেইল ফর্ম লুকান' : 'ইমেইল ও পাসওয়ার্ড দিয়ে লগইন',
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),

                            if (_showEmailForm) ...[
                              const SizedBox(height: 14),
                              TextField(
                                controller: _emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                decoration: InputDecoration(
                                  labelText: 'ইমেইল ঠিকানা',
                                  prefixIcon: const Icon(Icons.alternate_email_rounded, size: 19),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _passCtrl,
                                obscureText: _obscure,
                                decoration: InputDecoration(
                                  labelText: 'পাসওয়ার্ড',
                                  prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19),
                                  suffixIcon: IconButton(
                                    icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 19),
                                    onPressed: () => setState(() => _obscure = !_obscure),
                                  ),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: cloud.isBusy ? null : _handleEmailSubmit,
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 13),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                                ),
                                child: Text(
                                  _isRegister ? 'নতুন অ্যাকাউন্ট খুলুন' : 'লগইন করুন',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                                ),
                              ),
                              TextButton(
                                onPressed: () => setState(() => _isRegister = !_isRegister),
                                child: Text(
                                  _isRegister ? 'আগেই অ্যাকাউন্ট আছে? লগইন করুন' : 'অ্যাকাউন্ট নেই? নতুন খুলুন',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ],

                            if (_errorText != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.redAccent.withAlpha(28),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.redAccent.withAlpha(110)),
                                ),
                                child: Text(
                                  _errorText!,
                                  style: const TextStyle(fontSize: 12, color: Colors.redAccent, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      if (!widget.isModal) ...[
                        const SizedBox(height: 14),
                        TextButton.icon(
                          onPressed: () => widget.store.markGuestMode(skipped: true),
                          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                          label: const Text(
                            'আপাতত লগইন ছাড়াই চালিয়ে যান',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      const Text(
                        'Powered by জাহিদ',
                        style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
