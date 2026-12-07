import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';

/// GitHub Contents API 封装（与 Web 版一致：私有仓库 + fine-grained PAT）。
class GithubService {
  final GithubSettings settings;

  GithubService(this.settings);

  Map<String, String> get _headers => {
        'Authorization': 'Bearer ${settings.pat}',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'Content-Type': 'application/json',
        'User-Agent': 'VPS-LinkCollector/0.7.0',
      };

  String get _contentsUrl =>
      'https://api.github.com/repos/${Uri.encodeComponent(settings.owner)}/'
      '${Uri.encodeComponent(settings.repo)}/contents/'
      '${Uri.encodeComponent(settings.filePath)}';

  /// 读取远程文件；不存在时返回 (null, null)。
  Future<({AppData? data, String? sha})> fetchFile() async {
    final url = Uri.parse(
        '$_contentsUrl?ref=${Uri.encodeQueryComponent(settings.branch)}');
    final res = await http.get(url, headers: _headers);
    if (res.statusCode == 404) return (data: null, sha: null);
    if (res.statusCode != 200) {
      throw GithubException(res.statusCode, _message(res));
    }
    final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final content = base64Decode((j['content'] as String).replaceAll(RegExp(r'\s'), ''));
    final parsed = jsonDecode(utf8.decode(content));
    return (
      data: AppData.fromJson(parsed as Map<String, dynamic>),
      sha: j['sha'] as String?,
    );
  }

  /// 推送（整体重写）文件。sha 非空表示更新既有文件。
  Future<void> pushFile(AppData data, String? sha) async {
    final body = {
      'message': 'sync ${DateTime.now().toUtc().toIso8601String()}',
      'content': base64Encode(utf8.encode(data.encode())),
      'branch': settings.branch,
      if (sha != null) 'sha': sha,
    };
    final res = await http.put(Uri.parse(_contentsUrl),
        headers: _headers, body: jsonEncode(body));
    if (res.statusCode != 200 && res.statusCode != 201) {
      throw GithubException(res.statusCode, _message(res));
    }
  }

  /// 测试连接，返回仓库信息文本。
  Future<String> testConnection() async {
    final url = Uri.parse(
        'https://api.github.com/repos/${Uri.encodeComponent(settings.owner)}/'
        '${Uri.encodeComponent(settings.repo)}');
    final res = await http.get(url, headers: _headers);
    if (res.statusCode != 200) {
      throw GithubException(res.statusCode, _message(res));
    }
    final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    return '${j['full_name']}（${j['private'] == true ? '私有' : '公开'}仓库，默认分支 ${j['default_branch']}）';
  }

  String _message(http.Response res) {
    try {
      final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      return (j['message'] as String?) ?? 'HTTP ${res.statusCode}';
    } catch (_) {
      return 'HTTP ${res.statusCode}';
    }
  }
}

class GithubException implements Exception {
  final int statusCode;
  final String message;
  GithubException(this.statusCode, this.message);
  @override
  String toString() => 'HTTP $statusCode $message';
}
