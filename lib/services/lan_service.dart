import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../models.dart';

/// 局域网同步服务：本机作为主机，暴露 HTTP 接口，
/// 供同一网络下的手机 / 桌面 / 网页端直接拉取与推送数据。
///
/// 接口约定（与网页版共用）：
/// - GET  /api/health  → {ok, name, links}
/// - GET  /api/links   → {state: AppData}
/// - POST /api/links   → body {state: AppData}，服务端合并后返回 {state}
/// - 可选鉴权：请求头 X-Lan-Token
/// - 带 CORS 头，网页版浏览器可跨域访问
class LanServer {
  final int port;
  final String token;
  final String bindAddress;
  final AppData Function() getData;
  final Future<AppData> Function(AppData remote) mergeAndSave;
  HttpServer? _server;

  LanServer({
    required this.port,
    required this.token,
    required this.getData,
    required this.mergeAndSave,
    String? bindAddress,
  }) : bindAddress = bindAddress ??
            (token.isEmpty
                ? InternetAddress.loopbackIPv4.address
                : InternetAddress.anyIPv4.address);

  bool get running => _server != null;

  /// 启动服务，返回本机局域网访问地址（如 http://192.168.1.5:8731）。
  Future<String> start() async {
    await stop();
    _server = await HttpServer.bind(InternetAddress(bindAddress), port);
    _server!.listen(_handle);
    return localAddress();
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  /// 获取本机局域网地址（跳过回环与链路本地地址）。
  Future<String> localAddress() async {
    try {
      final ifaces = await NetworkInterface.list(
          type: InternetAddressType.IPv4, includeLoopback: false);
      for (final i in ifaces) {
        for (final a in i.addresses) {
          if (!a.isLoopback && !a.isLinkLocal) {
            return 'http://${a.address}:$port';
          }
        }
      }
    } catch (_) {}
    return 'http://127.0.0.1:$port';
  }

  static const int _maxBodyBytes = 8 * 1024 * 1024; // 请求体上限 8MB

  void _handle(HttpRequest req) async {
    try {
      final respH = req.response.headers;
      respH.add('Access-Control-Allow-Origin', '*');
      respH.add('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
      respH.add('Access-Control-Allow-Headers', 'Content-Type, X-Lan-Token');
      respH.add('X-Content-Type-Options', 'nosniff');
      respH.add('Referrer-Policy', 'no-referrer');
      respH.add('Cache-Control', 'no-store');
      if (req.method == 'OPTIONS') {
        req.response.statusCode = HttpStatus.noContent;
        await req.response.close();
        return;
      }
      if (token.isNotEmpty && (req.headers.value('X-Lan-Token') ?? '') != token) {
        _json(req.response, 401, {'error': '令牌无效'});
        return;
      }
      final path = req.uri.path;
      if (req.method == 'GET' && path == '/api/health') {
        _json(req.response, 200,
            {'ok': true, 'name': 'link-collector', 'links': getData().links.length});
      } else if (req.method == 'GET' && path == '/api/links') {
        _json(req.response, 200, {'state': getData().toJson()});
      } else if (req.method == 'POST' && path == '/api/links') {
        final raw = await _readBounded(req, _maxBodyBytes);
        if (raw == null) {
          _json(req.response, 413, {'error': '请求体过大（上限 8MB）'});
          return;
        }
        final body = jsonDecode(raw) as Map<String, dynamic>;
        final remote =
            AppData.fromJson((body['state'] as Map<String, dynamic>?) ?? {});
        final merged = await mergeAndSave(remote);
        _json(req.response, 200, {'state': merged.toJson()});
      } else {
        _json(req.response, 404, {'error': 'not found'});
      }
    } catch (_) {
      try {
        _json(req.response, 500, {'error': '服务器内部错误'});
      } catch (_) {}
    }
  }

  /// 有上限地读取请求体；超过上限返回 null。
  Future<String?> _readBounded(HttpRequest req, int maxBytes) async {
    final builder = BytesBuilder();
    var total = 0;
    await for (final chunk in req) {
      total += chunk.length;
      if (total > maxBytes) return null;
      builder.add(chunk);
    }
    return utf8.decode(builder.takeBytes());
  }

  void _json(HttpResponse r, int code, Object body) {
    r.statusCode = code;
    r.headers.contentType = ContentType.json;
    r.write(jsonEncode(body));
    r.close();
  }
}

/// 局域网同步客户端：连接同一网络下的对端主机。
/// 推送 = 把本机数据发给主机，由主机合并后返回合并结果（双向一次完成）。
class LanClient {
  /// 测试连接对端主机。
  static Future<String> health(String baseUrl, {String? token}) async {
    final c = HttpClient();
    try {
      final req = await c.getUrl(Uri.parse('$baseUrl/api/health'));
      if (token != null && token.isNotEmpty) {
        req.headers.set('X-Lan-Token', token);
      }
      final resp = await req.close();
      final body = jsonDecode(await utf8.decoder.bind(resp).join());
      if (resp.statusCode != 200) {
        throw Exception((body['error'] ?? '连接失败').toString());
      }
      return '已连接（对端链接数 ${body['links'] ?? 0}）';
    } finally {
      c.close(force: true);
    }
  }

  /// 从对端主机拉取数据。
  static Future<AppData> fetch(String baseUrl, {String? token}) async {
    final c = HttpClient();
    try {
      final req = await c.getUrl(Uri.parse('$baseUrl/api/links'));
      if (token != null && token.isNotEmpty) {
        req.headers.set('X-Lan-Token', token);
      }
      final resp = await req.close();
      final body = jsonDecode(await utf8.decoder.bind(resp).join());
      if (resp.statusCode != 200) {
        throw Exception((body['error'] ?? '拉取失败').toString());
      }
      return AppData.fromJson((body['state'] as Map<String, dynamic>?) ?? {});
    } finally {
      c.close(force: true);
    }
  }

  /// 推送本机数据到对端，由对端合并，返回合并后的最终数据。
  static Future<AppData> push(String baseUrl, AppData local,
      {String? token}) async {
    final c = HttpClient();
    try {
      final req = await c.postUrl(Uri.parse('$baseUrl/api/links'));
      if (token != null && token.isNotEmpty) {
        req.headers.set('X-Lan-Token', token);
      }
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({'state': local.toJson()}));
      final resp = await req.close();
      final body = jsonDecode(await utf8.decoder.bind(resp).join());
      if (resp.statusCode != 200) {
        throw Exception((body['error'] ?? '推送失败').toString());
      }
      return AppData.fromJson((body['state'] as Map<String, dynamic>?) ?? {});
    } finally {
      c.close(force: true);
    }
  }
}
