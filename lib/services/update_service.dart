import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateInfo {
  final String version;
  final String releaseNotes;
  final String downloadUrl;

  UpdateInfo({
    required this.version,
    required this.releaseNotes,
    required this.downloadUrl,
  });
}

class UpdateService {
  UpdateService._();
  static final UpdateService instance = UpdateService._();

  // مستودع GitHub الخاص بالتطبيق
  static const String _repoOwner = 'alisof11';
  static const String _repoName = 'repair_shop';

  Future<String> getCurrentVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }

  /// مقارنة الإصدارات (مثلاً 1.0.1 أحدث من 1.0.0)
  bool _isNewerVersion(String latest, String current) {
    final cleanLatest = latest.replaceAll(RegExp(r'[^0-9.]'), '');
    final cleanCurrent = current.replaceAll(RegExp(r'[^0-9.]'), '');

    final latestParts =
        cleanLatest.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final currentParts =
        cleanCurrent.split('.').map((e) => int.tryParse(e) ?? 0).toList();

    final maxLen = latestParts.length > currentParts.length
        ? latestParts.length
        : currentParts.length;

    for (var i = 0; i < maxLen; i++) {
      final l = i < latestParts.length ? latestParts[i] : 0;
      final c = i < currentParts.length ? currentParts[i] : 0;
      if (l > c) return true;
      if (l < c) return false;
    }
    return false;
  }

  /// فحص أحدث إصدار على GitHub Releases
  Future<UpdateInfo?> checkForUpdate() async {
    final url = Uri.parse(
      'https://api.github.com/repos/$_repoOwner/$_repoName/releases/latest',
    );

    final response = await http.get(
      url,
      headers: {'Accept': 'application/vnd.github+json'},
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      return null;
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final tagName = (data['tag_name'] ?? '').toString().trim();
    final currentVersion = await getCurrentVersion();

    if (tagName.isEmpty || !_isNewerVersion(tagName, currentVersion)) {
      return null;
    }

    final assets = (data['assets'] as List<dynamic>? ?? []);
    String? apkUrl;

    // البحث أولاً عن نسخة arm64-v8a المناسبة لمعظم الهواتف الحديثة
    for (final asset in assets) {
      final name = (asset['name'] ?? '').toString().toLowerCase();
      final downloadUrl = (asset['browser_download_url'] ?? '').toString();
      if (name.endsWith('.apk') && name.contains('arm64-v8a')) {
        apkUrl = downloadUrl;
        break;
      }
    }

    // في حال عدم وجودها نأخذ أول ملف APK متاح
    if (apkUrl == null) {
      for (final asset in assets) {
        final name = (asset['name'] ?? '').toString().toLowerCase();
        final downloadUrl = (asset['browser_download_url'] ?? '').toString();
        if (name.endsWith('.apk')) {
          apkUrl = downloadUrl;
          break;
        }
      }
    }

    // إذا لم يُرفق ملف APK مباشر نفتح صفحة الإصدار على GitHub
    final fallbackUrl = (data['html_url'] ?? '').toString();
    final finalUrl = (apkUrl != null && apkUrl.isNotEmpty) ? apkUrl : fallbackUrl;

    if (finalUrl.isEmpty) {
      return null;
    }

    return UpdateInfo(
      version: tagName,
      releaseNotes: (data['body'] ?? 'تحسينات وإصلاحات عامة.').toString(),
      downloadUrl: finalUrl,
    );
  }

  /// فتح رابط التحميل المباشر في متصفح الهاتف
  Future<void> downloadAndInstall(
    BuildContext context,
    UpdateInfo info,
  ) async {
    try {
      final uri = Uri.parse(info.downloadUrl);
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذر فتح رابط التحديث في المتصفح.'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Color(0xFFDC2626),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('حدث خطأ أثناء فتح التحديث: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    }
  }
}