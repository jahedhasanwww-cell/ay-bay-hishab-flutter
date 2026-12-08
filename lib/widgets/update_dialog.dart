import 'package:flutter/material.dart';
import '../services/update_manager.dart';

Future<void> showInAppUpdateDialog(BuildContext context) {
  final updater = UpdateManager.instance;
  return showDialog(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => AnimatedBuilder(
      animation: updater,
      builder: (ctx, _) {
        final pct = (updater.progress * 100).round();
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: [
              const Icon(Icons.system_update_rounded, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  updater.hasUpdate ? 'নতুন আপডেট v${updater.latestVersion}' : 'অ্যাপ আপডেট',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'বর্তমান ভার্সন: v${updater.currentVersion}',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 10),
              Text(updater.statusMessage, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              if (updater.isDownloading || updater.progress > 0) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: updater.totalBytes > 0 ? updater.progress : null,
                    minHeight: 10,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  updater.readyApkPath != null
                      ? '১০০% সম্পন্ন — ইনস্টল করতে প্রস্তুত'
                      : '$pct% ডাউনলোড হয়েছে (ব্যাকগ্রাউন্ডে গেলেও ডাউনলোড চালু থাকবে)',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(updater.isDownloading ? 'ব্যাকগ্রাউন্ডে চালান' : 'পরে'),
            ),
            if (updater.hasUpdate)
              FilledButton(
                onPressed: updater.isDownloading ? null : () => updater.startOrResumeDownloadAndInstall(),
                child: Text(
                  updater.readyApkPath != null
                      ? 'এখনই ইনস্টল করুন'
                      : updater.isDownloading
                          ? 'ডাউনলোড হচ্ছে...'
                          : 'ডাউনলোড ও আপডেট',
                ),
              ),
          ],
        );
      },
    ),
  );
}
