import 'dart:convert';
import 'dart:io';

import 'crawl_models.dart';

/// 归档结果。
class CrawlArchiveResult {
  final bool ok;
  final String mode; // local | webdav
  final String path;
  final String error;
  CrawlArchiveResult({
    required this.ok,
    required this.mode,
    required this.path,
    this.error = '',
  });
}

/// 文件名清洗：替换非法字符、压缩空白、截断长度。
String crawlSafeName(String name, {String fallback = 'video', int max = 90}) {
  var cleaned = name
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.length > max) cleaned = cleaned.substring(0, max).trim();
  return cleaned.isEmpty ? fallback : cleaned;
}

class CrawlArchive {
  /// 归档：本地目录 或 WebDAV/OpenList。归档后写同名 .json 元数据。
  static Future<CrawlArchiveResult> archive({
    required String file,
    required CrawlJob meta,
    required CrawlSettings settings,
    required String libraryDir,
    String summary = '',
  }) async {
    final platformName = meta.platform.isEmpty ? 'other' : meta.platform;
    final ext = file.contains('.') ? file.substring(file.lastIndexOf('.')) : '.mp4';
    final vid = meta.videoId;
    final baseName = crawlSafeName(
        '${meta.title.isEmpty ? file.split(Platform.pathSeparator).last : meta.title}'
        '${vid.isNotEmpty ? ' [$vid]' : ''}');
    final fileName = '$baseName$ext';
    final sidecar = const JsonEncoder.withIndent('  ').convert({
      'title': meta.title,
      'url': meta.url,
      'platform': platformName,
      'uploader': meta.uploader,
      'duration': meta.duration,
      'summary': summary,
      'category': meta.category,
      'tags': meta.tags,
      'archivedAt': crawlNowIso(),
      'sourceFile': file.split(Platform.pathSeparator).last,
    });

    if (settings.storageBackend == 'webdav' && settings.webdavBaseUrl.isNotEmpty) {
      try {
        final remotePath = await _uploadWebdav(
          file: file,
          fileName: fileName,
          sidecar: sidecar,
          platformName: platformName,
          settings: settings,
        );
        return CrawlArchiveResult(ok: true, mode: 'webdav', path: remotePath);
      } catch (e) {
        final local = await _archiveLocal(file, fileName, sidecar, libraryDir, platformName);
        return CrawlArchiveResult(ok: true, mode: 'local', path: local.path, error: '云端归档失败，已存本地：$e');
      }
    }
    final local = await _archiveLocal(file, fileName, sidecar, libraryDir, platformName);
    return CrawlArchiveResult(ok: true, mode: 'local', path: local.path);
  }

  static Future<_LocalResult> _archiveLocal(
      String file, String fileName, String sidecar, String libraryDir, String platformName) async {
    final dir = Directory('$libraryDir${Platform.pathSeparator}${crawlSafeName(platformName, fallback: 'other')}');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final target = File('${dir.path}${Platform.pathSeparator}$fileName');
    try {
      await File(file).copy(target.path);
      await File(file).delete();
    } catch (_) {
      try {
        await File(file).rename(target.path);
      } catch (_) {}
    }
    try {
      await File('${target.path}.json').writeAsString(sidecar, flush: true);
    } catch (_) {}
    return _LocalResult(target.path);
  }

  static String _webdavRoot(CrawlSettings s) {
    var root = s.webdavRoot.trim();
    if (root.isEmpty) root = '/videos';
    if (!root.startsWith('/')) root = '/$root';
    root = root.replaceAll(RegExp(r'/+$'), '');
    return root;
  }

  static Map<String, String> _authHeaders(CrawlSettings s) {
    if (s.webdavUsername.isEmpty) return {};
    final token = base64Encode(utf8.encode('${s.webdavUsername}:${s.webdavPassword}'));
    return {'Authorization': 'Basic $token'};
  }

  static Future<void> _mkcol(String url, Map<String, String> headers) async {
    final client = HttpClient();
    try {
      final req = await client.openUrl('MKCOL', Uri.parse(url));
      headers.forEach((k, v) => req.headers.set(k, v));
      final resp = await req.close();
      // 405 = 目录已存在
      if (resp.statusCode != 201 && resp.statusCode != 200 && resp.statusCode != 405) {
        throw Exception('创建目录失败 ${resp.statusCode} $url');
      }
      await resp.drain<void>();
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> _putFile(String url, File file, Map<String, String> headers) async {
    final client = HttpClient();
    try {
      final req = await client.putUrl(Uri.parse(url));
      headers.forEach((k, v) => req.headers.set(k, v));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/octet-stream');
      req.headers.set(HttpHeaders.contentLengthHeader, file.lengthSync().toString());
      await req.addStream(file.openRead());
      final resp = await req.close();
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw Exception('上传失败 ${resp.statusCode} $url');
      }
      await resp.drain<void>();
    } finally {
      client.close(force: true);
    }
  }

  static Future<String> _uploadWebdav({
    required String file,
    required String fileName,
    required String sidecar,
    required String platformName,
    required CrawlSettings settings,
  }) async {
    final base = settings.webdavBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final root = _webdavRoot(settings);
    final headers = _authHeaders(settings);
    final platformDir = crawlSafeName(platformName, fallback: 'other');

    // 逐级创建目录：root / root/platform
    final rootUrl = '$base$root/';
    await _mkcol(rootUrl, headers);
    final dirUrl = '$base$root/$platformDir/';
    await _mkcol(dirUrl, headers);

    final encodedName = Uri.encodeComponent(fileName);
    await _putFile('$dirUrl$encodedName', File(file), headers);
    // 元数据 sidecar
    final client = HttpClient();
    try {
      final req = await client.putUrl(Uri.parse('$dirUrl$encodedName.json'));
      headers.forEach((k, v) => req.headers.set(k, v));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
      final bytes = utf8.encode(sidecar);
      req.headers.set(HttpHeaders.contentLengthHeader, bytes.length.toString());
      req.add(bytes);
      final resp = await req.close();
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw Exception('元数据上传失败 ${resp.statusCode}');
      }
      await resp.drain<void>();
    } finally {
      client.close(force: true);
    }
    return '$root/$platformDir/$fileName';
  }
}

class _LocalResult {
  final String path;
  _LocalResult(this.path);
}
