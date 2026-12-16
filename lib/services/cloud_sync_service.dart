import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class CloudSyncService extends ChangeNotifier {
  CloudSyncService._();
  static final CloudSyncService instance = CloudSyncService._();

  static const String _webServerClientId =
      '916558198797-09fr7lm48mn57as8rffi3eto75d2hia8.apps.googleusercontent.com';

  static const FirebaseOptions _fallbackOptions = FirebaseOptions(
    apiKey: 'AIzaSyDWxknqOHXFIWeQDCW2qfDPovbmd-0KswU',
    appId: '1:916558198797:android:14d41949569ee94245bd44',
    messagingSenderId: '916558198797',
    projectId: 'ay-bay-hishab-f0e3b',
    storageBucket: 'ay-bay-hishab-f0e3b.firebasestorage.app',
    authDomain: 'ay-bay-hishab-f0e3b.firebaseapp.com',
  );

  bool _initialized = false;
  bool _isApplyingRemote = false;
  bool _busy = false;
  String syncStatus = 'offline'; // offline | syncing | synced | error
  String statusMessage = 'অফলাইন মোড';
  DateTime? lastSyncedAt;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _docSub;
  Timer? _uploadDebounce;

  void Function(Map<String, dynamic> data)? _onRemoteData;
  Map<String, dynamic> Function()? _getLocalPayload;

  User? get currentUser {
    if (!_initialized) return null;
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  bool get isSignedIn => currentUser != null;
  bool get isBusy => _busy;
  String get userEmail => currentUser?.email ?? '';
  String get userName {
    final name = currentUser?.displayName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    if (userEmail.contains('@')) return userEmail.split('@').first;
    return 'ব্যবহারকারী';
  }

  String? get userPhotoUrl => currentUser?.photoURL;

  Future<void> init({
    required void Function(Map<String, dynamic> data) onRemoteData,
    required Map<String, dynamic> Function() getLocalPayload,
  }) async {
    _onRemoteData = onRemoteData;
    _getLocalPayload = getLocalPayload;
    if (_initialized) return;

    try {
      if (Firebase.apps.isEmpty) {
        try {
          await Firebase.initializeApp();
        } catch (_) {
          await Firebase.initializeApp(options: _fallbackOptions);
        }
      }
      _initialized = true;

      _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user != null) {
          _attachUserListener(user.uid);
        } else {
          _docSub?.cancel();
          _docSub = null;
          syncStatus = 'offline';
          statusMessage = 'লগইন করা নেই (অফলাইন)';
          notifyListeners();
        }
      });

      final existing = FirebaseAuth.instance.currentUser;
      if (existing != null) {
        await _attachUserListener(existing.uid);
      }
    } catch (e) {
      syncStatus = 'offline';
      statusMessage = 'অফলাইন মোডে চলছে';
      notifyListeners();
    }
  }

  Future<void> _attachUserListener(String uid) async {
    await _docSub?.cancel();
    syncStatus = 'syncing';
    statusMessage = 'ক্লাউড থেকে ডেটা আনা হচ্ছে...';
    notifyListeners();

    final docRef = FirebaseFirestore.instance.collection('users').doc(uid);

    // প্রথমবার সরাসরি ডেটা চেক করা (অফলাইন এডিট যেন পুরনো ক্লাউড ডেটা দিয়ে মুছে না যায়)
    try {
      final snap = await docRef.get();
      final local = _getLocalPayload != null ? _getLocalPayload!() : <String, dynamic>{};
      final localHas = _hasMeaningfulData(local);
      final localMs = _extractUpdatedMs(local);
      final remoteRaw = snap.exists ? snap.data() : null;
      final remoteHas = remoteRaw != null && _hasMeaningfulData(remoteRaw);
      final remoteMs = remoteRaw != null ? _extractUpdatedMs(remoteRaw) : 0;

      if (localHas && localMs > remoteMs && remoteMs > 0) {
        await _uploadNow(uid, local);
      } else if (remoteHas && (!localHas || remoteMs >= localMs || localMs == 0)) {
        final hydrated = await _hydrateMedia(uid, remoteRaw);
        _applyRemoteSafely(hydrated);
      } else if (localHas) {
        await _uploadNow(uid, local);
      }
      syncStatus = 'synced';
      lastSyncedAt = DateTime.now();
      statusMessage = 'ক্লাউডের সাথে সিঙ্ক করা আছে';
      notifyListeners();
    } catch (_) {
      syncStatus = 'error';
      statusMessage = 'সিঙ্ক করতে সমস্যা হয়েছে (অফলাইনে সেভ আছে)';
      notifyListeners();
    }

    // লাইভ লিসেনার চালু করা যাতে অন্য ডিভাইস বা ওয়েব থেকে বদলালেও অটো আপডেট হয়
    _docSub = docRef.snapshots().listen(
      (snap) async {
        if (snap.metadata.hasPendingWrites) return;
        final data = snap.data();
        if (data != null && _hasMeaningfulData(data)) {
          final local = _getLocalPayload != null ? _getLocalPayload!() : <String, dynamic>{};
          final localMs = _extractUpdatedMs(local);
          final remoteMs = _extractUpdatedMs(data);
          if (_hasMeaningfulData(local) && localMs > remoteMs && remoteMs > 0) {
            return;
          }
          final hydrated = await _hydrateMedia(uid, data);
          _applyRemoteSafely(hydrated);
          syncStatus = 'synced';
          lastSyncedAt = DateTime.now();
          statusMessage = 'ক্লাউডের সাথে সিঙ্ক করা আছে';
          notifyListeners();
        }
      },
      onError: (_) {},
    );
  }

  void _applyRemoteSafely(Map<String, dynamic> data) {
    if (_onRemoteData == null) return;
    _isApplyingRemote = true;
    try {
      _onRemoteData!(data);
    } finally {
      _isApplyingRemote = false;
    }
  }

  int _extractUpdatedMs(Map<String, dynamic> d) {
    final v = d['localUpdatedAtMs'];
    if (v is num) return v.toInt();
    return 0;
  }

  Future<Map<String, dynamic>> _hydrateMedia(String uid, Map<String, dynamic> raw) async {
    if (raw['mediaOffloaded'] != true) return raw;
    try {
      final mediaSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('media')
          .doc('profile_photos')
          .get();
      final photos = mediaSnap.data()?['photos'];
      if (photos is Map && raw['personProfiles'] is Map) {
        final merged = Map<String, dynamic>.from(raw);
        final profiles = Map<String, dynamic>.from(raw['personProfiles'] as Map);
        photos.forEach((k, v) {
          final key = k.toString();
          if (profiles[key] is Map && v is String && v.isNotEmpty) {
            final prof = Map<String, dynamic>.from(profiles[key] as Map);
            if ((prof['photoBase64'] ?? '').toString().isEmpty) {
              prof['photoBase64'] = v;
              profiles[key] = prof;
            }
          }
        });
        merged['personProfiles'] = profiles;
        return merged;
      }
    } catch (_) {}
    return raw;
  }

  bool _hasMeaningfulData(Map<String, dynamic> d) {
    final keys = ['expenses', 'dues', 'savingsHistory', 'assets', 'ledgerAccounts', 'ledgerTransactions'];
    for (final k in keys) {
      if (d[k] is List && (d[k] as List).isNotEmpty) return true;
    }
    return false;
  }

  void scheduleUpload(Map<String, dynamic> payload) {
    if (!_initialized || _isApplyingRemote) return;
    final user = currentUser;
    if (user == null) return;

    _uploadDebounce?.cancel();
    syncStatus = 'syncing';
    statusMessage = 'ক্লাউডে সেভ হচ্ছে...';
    notifyListeners();

    _uploadDebounce = Timer(const Duration(milliseconds: 1400), () {
      _uploadNow(user.uid, payload);
    });
  }

  Future<bool> syncNow() async {
    final user = currentUser;
    if (!_initialized || user == null || _getLocalPayload == null) return false;
    return _uploadNow(user.uid, _getLocalPayload!());
  }

  Future<bool> _uploadNow(String uid, Map<String, dynamic> payload) async {
    try {
      final clean = Map<String, dynamic>.from(payload);
      // Firestore ১ MB সীমা সুরক্ষা: ডেটা ৭৫০ KB ছাড়ালে প্রোফাইল ছবি আলাদা ডকে অফলোড করা
      final approxBytes = utf8.encode(jsonEncode(clean)).length;
      if (approxBytes > 750 * 1024 && clean['personProfiles'] is Map) {
        final photosMap = <String, String>{};
        final strippedProfiles = <String, dynamic>{};
        (clean['personProfiles'] as Map).forEach((k, v) {
          if (v is Map) {
            final prof = Map<String, dynamic>.from(v);
            final b64 = (prof['photoBase64'] ?? '').toString();
            if (b64.isNotEmpty) {
              photosMap[k.toString()] = b64;
              prof['photoBase64'] = '';
            }
            strippedProfiles[k.toString()] = prof;
          }
        });
        if (photosMap.isNotEmpty) {
          try {
            await FirebaseFirestore.instance
                .collection('users')
                .doc(uid)
                .collection('media')
                .doc('profile_photos')
                .set({'photos': photosMap, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
            clean['mediaOffloaded'] = true;
          } catch (_) {}
          clean['personProfiles'] = strippedProfiles;
        }
      }
      clean['updatedAt'] = FieldValue.serverTimestamp();
      clean['lastSyncedPlatform'] = 'flutter-android';
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set(clean, SetOptions(merge: true));
      syncStatus = 'synced';
      lastSyncedAt = DateTime.now();
      statusMessage = 'ক্লাউডে সুরক্ষিত আছে';
      notifyListeners();
      return true;
    } catch (_) {
      syncStatus = 'error';
      statusMessage = 'ইন্টারনেট নেই — লোকাল মেমোরিতে সেভ আছে';
      notifyListeners();
      return false;
    }
  }

  Future<String?> signInWithGoogle() async {
    if (!_initialized) {
      return 'ক্লাউড সার্ভিস প্রস্তুত নয়। ইন্টারনেট চেক করে আবার চেষ্টা করুন।';
    }
    _busy = true;
    notifyListeners();
    try {
      final googleSignIn = GoogleSignIn(scopes: ['email', 'profile'], serverClientId: _webServerClientId);
      final account = await googleSignIn.signIn();
      if (account == null) {
        _busy = false;
        notifyListeners();
        return 'cancelled';
      }
      final auth = await account.authentication;
      final cred = GoogleAuthProvider.credential(
        accessToken: auth.accessToken,
        idToken: auth.idToken,
      );
      await FirebaseAuth.instance.signInWithCredential(cred);
      _busy = false;
      notifyListeners();
      return null;
    } catch (e) {
      _busy = false;
      notifyListeners();
      final msg = e.toString();
      if (msg.contains('ApiException: 12500')) {
        return 'Firebase Console → Authentication → Google-এ Support Email সেট করা নেই (কোড: 12500)।';
      }
      if (msg.contains('ApiException: 10')) {
        return 'SHA-1 বা google-services.json মিলছে না (কোড: 10)। Firebase Console-এ SHA-1 ও SHA-256 যুক্ত করে নতুন google-services.json ডাউনলোড করে রিপোতে দিন।';
      }
      if (msg.contains('ApiException: 7')) {
        return 'ইন্টারনেট সংযোগ দুর্বল বা বন্ধ আছে (কোড: 7)।';
      }
      return 'Google লগইন ব্যর্থ হয়েছে: ${e.toString().split('\n').first}';
    }
  }

  Future<String?> signInWithEmail(String email, String password) async {
    if (!_initialized) return 'ক্লাউড সার্ভিস প্রস্তুত নয়।';
    _busy = true;
    notifyListeners();
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      _busy = false;
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      _busy = false;
      notifyListeners();
      if (e.code == 'user-not-found') return 'এই ইমেইলে কোনো অ্যাকাউন্ট পাওয়া যায়নি।';
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        return 'ইমেইল বা পাসওয়ার্ড সঠিক নয়।';
      }
      return e.message ?? 'লগইন ব্যর্থ হয়েছে।';
    } catch (_) {
      _busy = false;
      notifyListeners();
      return 'লগইন করা যায়নি। ইন্টারনেট সংযোগ চেক করুন।';
    }
  }

  Future<String?> registerWithEmail(String email, String password) async {
    if (!_initialized) return 'ক্লাউড সার্ভিস প্রস্তুত নয়।';
    _busy = true;
    notifyListeners();
    try {
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      _busy = false;
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      _busy = false;
      notifyListeners();
      if (e.code == 'email-already-in-use') return 'এই ইমেইল দিয়ে আগেই অ্যাকাউন্ট খোলা আছে।';
      if (e.code == 'weak-password') return 'কমপক্ষে ৬ অক্ষরের পাসওয়ার্ড দিন।';
      return e.message ?? 'অ্যাকাউন্ট তৈরি ব্যর্থ হয়েছে।';
    } catch (_) {
      _busy = false;
      notifyListeners();
      return 'অ্যাকাউন্ট তৈরি করা যায়নি। ইন্টারনেট চেক করুন।';
    }
  }

  Future<void> signOut() async {
    try {
      await _docSub?.cancel();
      _docSub = null;
      try {
        await GoogleSignIn().signOut();
      } catch (_) {}
      if (_initialized) {
        await FirebaseAuth.instance.signOut();
      }
    } finally {
      syncStatus = 'offline';
      statusMessage = 'লগআউট করা হয়েছে';
      notifyListeners();
    }
  }
}
