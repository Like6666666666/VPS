import 'dart:convert';

import 'package:http/http.dart' as http;

/// 版本更新信息。
class UpdateInfo {
  final String version; // 远程最新版本号，如 0.6.0
  final String url; // Release 页面地址
  final String notes; // 更新说明
  final bool available; // 是否有可用更新

  const UpdateInfo({
    required this.version,
    required this.url,
    required this.notes,
    required this.available,
  });
}

/// 版本自动更新：启动时/手动检查 GitHub Releases 最新版。
/// 仓库：Like6666666666/VPS（由 GitHub Actions 自动构建并发布 Release）。
class UpdateService {
  static const String repoOwner = 'Like6666666666';
  static const String repoName = 'VPS';

  /// 当前应用版本（与 pubspec.yaml version 保持一致）。
  static const String currentVersion = '0.7.0';

  static const String _latestApi =
      'https://api.github.com/repos/$repoOwner/$repoName/releases/latest';

  /// 检查是否有新版本。网络失败或解析失败时返回 null（静默，不影响使用）。
  static Future<UpdateInfo?> check() async {
    try {
      final resp = await http
          .get(Uri.parse(_latestApi),
              headers: const {'User-Agent': 'VPS-LinkCollector/0.7.0'})
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return null;
      final j = jsonDecode(resp.body) as Map<String, dynamic>;
      final tag = (j['tag_name'] as String?) ?? '';
      final version = tag.replaceAll(RegExp(r'^v'), '').trim();
      if (version.isEmpty) return null;
      final url = (j['html_url'] as String?) ?? '';
      final notes = (j['body'] as String?) ?? '';
      final available = isNewerVersion(version, currentVersion);
      return UpdateInfo(
        version: version,
        url: url,
        notes: notes,
        available: available,
      );
    } catch (_) {
      return null; // 网络不可达或解析失败时静默跳过
    }
  }

  /// 版本号比较：语义化版本逐段比较，newVersion > currentVersion 为 true。
  static bool isNewerVersion(String newVersion, String current) {
    final a = _parse(newVersion);
    final b = _parse(current);
    if (a == null || b == null) return false;
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i] > b[i];
    }
    return false;
  }

  static List<int>? _parse(String v) {
    final parts = v.split('.');
    if (parts.length < 2) return null;
    final r = <int>[];
    for (final p in parts) {
      final n = int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), ''));
      if (n == null) return null;
      r.add(n);
    }
    while (r.length < 3) {
      r.add(0);
    }
    return r;
  }
}
