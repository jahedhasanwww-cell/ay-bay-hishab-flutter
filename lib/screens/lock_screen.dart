import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import '../state/app_store.dart';

class LockScreen extends StatefulWidget {
  final AppStore store;

  const LockScreen({super.key, required this.store});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _pin = '';
  String? _error;
  bool _showRecovery = false;
  final _recoveryCtrl = TextEditingController();
  final _newPinCtrl = TextEditingController();
  final _localAuth = LocalAuthentication();

  @override
  void initState() {
    super.initState();
    if (widget.store.biometricEnabled) {
      Future.delayed(const Duration(milliseconds: 350), _tryBiometric);
    }
  }

  @override
  void dispose() {
    _recoveryCtrl.dispose();
    _newPinCtrl.dispose();
    super.dispose();
  }

  Future<void> _tryBiometric() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics || await _localAuth.isDeviceSupported();
      if (!canCheck) return;
      final ok = await _localAuth.authenticate(
        localizedReason: 'আয়-ব্যয়ের হিসাব খুলতে ফিঙ্গারপ্রিন্ট বা Face ID দিন',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (ok) widget.store.unlockByBiometric();
    } catch (_) {}
  }

  void _onDigit(String d) {
    if (_pin.length >= 4) return;
    HapticFeedback.lightImpact();
    setState(() {
      _error = null;
      _pin += d;
    });
    if (_pin.length == 4) {
      Future.delayed(const Duration(milliseconds: 120), () {
        final ok = widget.store.verifyPin(_pin);
        if (!ok && mounted) {
          setState(() {
            _error = 'পিন সঠিক নয়, আবার চেষ্টা করুন।';
            _pin = '';
          });
        }
      });
    }
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF060B18),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset('assets/icon/app_icon.png', width: 76, height: 76),
                ),
                const SizedBox(height: 16),
                const Text(
                  'আয়-ব্যয়ের হিসাব',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                const SizedBox(height: 6),
                Text(
                  _showRecovery ? 'রিকভারি শব্দ দিয়ে নতুন পিন সেট করুন' : 'খুলতে আপনার ৪-ডিজিট পিন দিন',
                  style: TextStyle(fontSize: 13, color: Colors.white.withAlpha(180)),
                ),
                const SizedBox(height: 24),
                if (_showRecovery) ...[
                  TextField(
                    controller: _recoveryCtrl,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'গোপন রিকভারি শব্দ',
                      labelStyle: const TextStyle(color: Colors.white70),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _newPinCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    obscureText: true,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'নতুন ৪-ডিজিট পিন',
                      labelStyle: const TextStyle(color: Colors.white70),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  if (_error != null)
                    Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setState(() {
                            _showRecovery = false;
                            _error = null;
                          }),
                          child: const Text('ফিরে যান'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            final np = _newPinCtrl.text.trim();
                            if (!RegExp(r'^\d{4}$').hasMatch(np)) {
                              setState(() => _error = 'সঠিক ৪-ডিজিট পিন দিন।');
                              return;
                            }
                            final ok = widget.store.resetPinWithRecovery(_recoveryCtrl.text, np);
                            if (!ok) {
                              setState(() => _error = 'রিকভারি শব্দ সঠিক নয়।');
                            }
                          },
                          child: const Text('রিসেট করুন'),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(4, (i) {
                      final filled = i < _pin.length;
                      return Container(
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: filled ? Theme.of(context).colorScheme.primary : Colors.transparent,
                          border: Border.all(color: Colors.white54, width: 2),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  if (_error != null)
                    Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: 260,
                    child: GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 3,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      children: [
                        ...'123456789'.split('').map((d) => _keyBtn(d, () => _onDigit(d))),
                        _keyBtn('C', () => setState(() => _pin = '')),
                        _keyBtn('0', () => _onDigit('0')),
                        _keyBtn('⌫', _onBackspace),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (widget.store.biometricEnabled)
                    OutlinedButton.icon(
                      onPressed: _tryBiometric,
                      icon: const Icon(Icons.fingerprint, color: Colors.white),
                      label: const Text('ফিঙ্গারপ্রিন্ট / Face ID', style: TextStyle(color: Colors.white)),
                    ),
                  TextButton(
                    onPressed: () => setState(() {
                      _showRecovery = true;
                      _error = null;
                    }),
                    child: const Text('পিন ভুলে গেছেন?'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _keyBtn(String label, VoidCallback onTap) {
    return Material(
      color: Colors.white.withAlpha(24),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Center(
          child: Text(
            label,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
