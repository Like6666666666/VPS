import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';

/// 平台识别与轻量元数据获取（支持用户自定义平台）。
class PlatformService {
  /// 根据 URL 识别平台 key（遍历自定义平台定义列表）。
  static String detect(String url, List<PlatformDef> platforms) {
    final lower = url.toLowerCase();
    for (final p in platforms) {
      if (p.pattern.isNotEmpty &&
          RegExp(p.pattern, caseSensitive: false).hasMatch(lower)) {
        return p.key;
      }
    }
    return 'other';
  }

  /// 平台显示名。
  static String label(String key, List<PlatformDef> platforms) {
    for (final p in platforms) {
      if (p.key == key) return p.name;
    }
    return '其他';
  }

  /// 内置平台对应的本地 SVG 资产（无则返回 null，使用图标 URL 或文字徽章兜底）。
  static String? assetIcon(String key) {
    const builtin = {
      'youtube',
      'bilibili',
      'tiktok',
      'instagram',
      'kuaishou',
      'x',
    };
    if (builtin.contains(key)) return 'assets/icons/$key.svg';
    return null;
  }

  /// 轻量元数据：YouTube / TikTok 走官方 oEmbed；其余返回 null。
  /// 返回 (title, author, thumbUrl)。
  static Future<({String title, String author, String thumb})?> fetchMeta(
      String url, String platform) async {
    String? endpoint;
    if (platform == 'youtube') {
      endpoint =
          'https://www.youtube.com/oembed?url=${Uri.encodeQueryComponent(url)}&format=json';
    } else if (platform == 'tiktok') {
      endpoint =
          'https://www.tiktok.com/oembed?url=${Uri.encodeQueryComponent(url)}';
    } else {
      return null;
    }
    try {
      final res = await http
          .get(Uri.parse(endpoint))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      return (
        title: (j['title'] as String?) ?? '',
        author: (j['author_name'] as String?) ?? '',
        thumb: (j['thumbnail_url'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }
}
