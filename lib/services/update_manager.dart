import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:package_info_plus/package_info_plus.dart';

class UpdateManager extends ChangeNotifier {
  UpdateManager._internal();
  static final UpdateManager instance = UpdateManager._internal();

  String currentVersion = '1.1.0';
  String latestVersion = '';
  String releaseNotes = '';
  String downloadUrl = '';
  bool hasUpdate = false;
  bool isChecking = false;
  bool isDownloading = false;
  double progress = 0.0;
  int downloadedBytes = 0;
  int totalBytes = 0;
  String statusMessage = '';
  String? readyApkPath;

  Future<void> loadCurrentVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      currentVersion = info.version;
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> checkForUpdate(String repoSlug, {bool silent = false}) async {
    if (isChecking || isDownloading) return hasUpdate;
    final slug = repoSlug.trim();
    if (!slug.contains('/')) return false;

    isChecking = true;
    if (!silent) statusMessage = 'আপডেট খোঁজা হচ্ছে...';
    notifyListeners();

    try {
      await loadCurrentVersion();
      final uri = Uri.parse('https://api.github.com/repos/$slug/releases/latest');
      final res = await http.get(uri, headers: {'Accept': 'application/vnd.github+json'});
      if (res.statusCode != 200) {
        if (!silent) statusMessage = 'আপডেট চেক করা যায়নি (Repo: $slug)';
        isChecking = false;
        notifyListeners();
        return false;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final tag = (data['tag_name'] ?? '').toString().replaceFirst(RegExp(r'^[vV]'), '');
      final assets = (data['assets'] as List?) ?? [];
      String apkUrl = '';
      for (final a in assets) {
        if (a is Map && (a['name'] ?? '').toString().toLowerCase().endsWith('.apk')) {
          apkUrl = (a['browser_download_url'] ?? '').toString();
          break;
        }
      }

      latestVersion = tag;
      releaseNotes = (data['body'] ?? '').toString();
      downloadUrl = apkUrl;
      hasUpdate = apkUrl.isNotEmpty && _isNewer(tag, currentVersion);

      if (hasUpdate) {
        final cached = await _getApkFile(tag);
        if (await cached.exists() && await cached.length() > 1000000) {
          readyApkPath = cached.path;
          progress = 1.0;
          statusMessage = 'নতুন আপডেট v$tag ডাউনলোড করা আছে! ইনস্টল করতে ট্যাপ করুন।';
        } else {
          readyApkPath = null;
          statusMessage = 'নতুন ভার্সন v$tag পাওয়া গেছে!';
        }
      } else {
        if (!silent) statusMessage = 'আপনার অ্যাপটি সর্বশেষ ভার্সনে (v$currentVersion) আছে।';
      }
    } catch (_) {
      if (!silent) statusMessage = 'ইন্টারনেট সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।';
    } finally {
      isChecking = false;
      notifyListeners();
    }
    return hasUpdate;
  }

  Future<void> startOrResumeDownloadAndInstall() async {
    if (downloadUrl.isEmpty || latestVersion.isEmpty) return;

    // যদি ইতিমধ্যেই ডাউনলোড হয়ে থাকে, সরাসরি ইনস্টল খুলবে (পুনরায় ডাউনলোড হবে না)
    final finalFile = await _getApkFile(latestVersion);
    if (await finalFile.exists() && await finalFile.length() > 1000000) {
      readyApkPath = finalFile.path;
      progress = 1.0;
      notifyListeners();
      await OpenFilex.open(finalFile.path);
      return;
    }

    // যদি ব্যাকগ্রাউন্ডে ইতিমধ্যেই ডাউনলোড চলতে থাকে, নতুন করে শুরু করবে না!
    if (isDownloading) return;

    isDownloading = true;
    statusMessage = 'ডাউনলোড শুরু হচ্ছে...';
    notifyListeners();

    final partFile = File('${finalFile.path}.part');
    http.Client? client;
    IOSink? sink;

    try {
      int existingLen = 0;
      if (await partFile.exists()) {
        existingLen = await partFile.length();
      }

      client = http.Client();
      final req = http.Request('GET', Uri.parse(downloadUrl));
      if (existingLen > 0) {
        req.headers['Range'] = 'bytes=$existingLen-';
      }

      final resp = await client.send(req);
      final isResume = resp.statusCode == 206 && existingLen > 0;
      if (resp.statusCode != 200 && resp.statusCode != 206) {
        throw Exception('HTTP ${resp.statusCode}');
      }

      final contentLen = resp.contentLength ?? 0;
      totalBytes = isResume ? (existingLen + contentLen) : contentLen;
      downloadedBytes = isResume ? existingLen : 0;
      if (!isResume && await partFile.exists()) {
        await partFile.delete();
      }

      sink = partFile.openWrite(mode: isResume ? FileMode.append : FileMode.write);
      int lastNotifyMs = 0;

      await for (final chunk in resp.stream) {
        sink.add(chunk);
        downloadedBytes += chunk.length;
        if (totalBytes > 0) {
          progress = (downloadedBytes / totalBytes).clamp(0.0, 1.0);
        }
        final now = DateTime.now().millisecondsSinceEpoch;
        if (now - lastNotifyMs > 180) {
          lastNotifyMs = now;
          final mbDone = (downloadedBytes / (1024 * 1024)).toStringAsFixed(1);
          final mbTot = totalBytes > 0 ? (totalBytes / (1024 * 1024)).toStringAsFixed(1) : '?';
          statusMessage = 'ডাউনলোড হচ্ছে: $mbDone MB / $mbTot MB (${(progress * 100).round()}%)';
          notifyListeners();
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      await partFile.rename(finalFile.path);
      readyApkPath = finalFile.path;
      progress = 1.0;
      isDownloading = false;
      statusMessage = 'ডাউনলোড সম্পন্ন! ইনস্টলার খোলা হচ্ছে...';
      notifyListeners();

      await OpenFilex.open(finalFile.path);
    } catch (_) {
      isDownloading = false;
      statusMessage = 'ডাউনলোড থেমে গেছে — আবার ট্যাপ করলে যেখানে থেমেছিল সেখান থেকেই শুরু হবে।';
      notifyListeners();
    } finally {
      try {
        await sink?.close();
      } catch (_) {}
      client?.close();
    }
  }

  Future<File> _getApkFile(String version) async {
    final dir = await getTemporaryDirectory();
    final safe = version.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    return File('${dir.path}/ay_bay_update_$safe.apk');
  }

  bool _isNewer(String remote, String local) {
    final rParts = remote.split('.').map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).toList();
    final lParts = local.split('.').map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).toList();
    final len = rParts.length > lParts.length ? rParts.length : lParts.length;
    for (int i = 0; i < len; i++) {
      final rv = i < rParts.length ? rParts[i] : 0;
      final lv = i < lParts.length ? lParts[i] : 0;
      if (rv > lv) return true;
      if (rv < lv) return false;
    }
    return false;
  }
}
