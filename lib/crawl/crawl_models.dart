import 'dart:convert';

/// 视频爬取设置（对齐 StudyVault crawl.json 的 settings，裁剪为 Flutter 端所需）。
class CrawlSettings {
  /// 浏览器 cookies 来源：'' 不启用，或 chrome/edge/firefox/safari/brave/...
  String cookiesBrowser;
  String cookiesProfile;

  /// 下载代理，如 http://127.0.0.1:7897
  String proxy;

  /// smart=境外走代理/国内直连；all=全部走代理；off=不走代理
  String proxyScope;

  /// 单个下载硬超时（秒）
  int timeoutSec;

  /// 并发任务数（清单串行任务不受此限制，始终逐条）
  int concurrency;

  /// 下载根目录；空则使用应用文档目录/视频抓取
  String downloadDir;

  /// 归档后端：local | webdav（OpenList / WebDAV）
  String storageBackend;
  String webdavBaseUrl;
  String webdavUsername;
  String webdavPassword;
  String webdavRoot;

  /// 下载完成后是否自动上传到 WebDAV/OpenList
  bool autoUpload;

  CrawlSettings({
    this.cookiesBrowser = '',
    this.cookiesProfile = '',
    this.proxy = '',
    this.proxyScope = 'smart',
    this.timeoutSec = 600,
    this.concurrency = 2,
    this.downloadDir = '',
    this.storageBackend = 'local',
    this.webdavBaseUrl = '',
    this.webdavUsername = '',
    this.webdavPassword = '',
    this.webdavRoot = '/videos',
    this.autoUpload = false,
  });

  factory CrawlSettings.fromJson(Map<String, dynamic> j) {
    final storage = (j['storage'] as Map<String, dynamic>?) ?? const {};
    return CrawlSettings(
      cookiesBrowser: (j['cookiesBrowser'] as String?) ?? '',
      cookiesProfile: (j['cookiesProfile'] as String?) ?? '',
      proxy: (j['proxy'] as String?) ?? '',
      proxyScope: (j['proxyScope'] as String?) ?? 'smart',
      timeoutSec: (j['timeoutSec'] as num?)?.toInt() ?? 600,
      concurrency: (j['concurrency'] as num?)?.toInt() ?? 2,
      downloadDir: (j['downloadDir'] as String?) ?? '',
      storageBackend: (storage['backend'] as String?) ?? 'local',
      webdavBaseUrl: (storage['baseUrl'] as String?) ?? '',
      webdavUsername: (storage['username'] as String?) ?? '',
      webdavPassword: (storage['password'] as String?) ?? '',
      webdavRoot: (storage['root'] as String?) ?? '/videos',
      autoUpload: (j['autoUpload'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'cookiesBrowser': cookiesBrowser,
        'cookiesProfile': cookiesProfile,
        'proxy': proxy,
        'proxyScope': proxyScope,
        'timeoutSec': timeoutSec,
        'concurrency': concurrency,
        'downloadDir': downloadDir,
        'autoUpload': autoUpload,
        'storage': {
          'backend': storageBackend,
          'baseUrl': webdavBaseUrl,
          'username': webdavUsername,
          'password': webdavPassword,
          'root': webdavRoot,
        },
      };

  /// 对外可见的脱敏设置（密码不回显）。
  Map<String, dynamic> publicJson() {
    final m = toJson();
    final s = Map<String, dynamic>.from(m['storage'] as Map);
    s['password'] = webdavPassword.isEmpty ? '' : '******';
    m['storage'] = s;
    return m;
  }

  CrawlSettings copyWith({
    String? cookiesBrowser,
    String? cookiesProfile,
    String? proxy,
    String? proxyScope,
    int? timeoutSec,
    int? concurrency,
    String? downloadDir,
    String? storageBackend,
    String? webdavBaseUrl,
    String? webdavUsername,
    String? webdavPassword,
    String? webdavRoot,
    bool? autoUpload,
  }) {
    return CrawlSettings(
      cookiesBrowser: cookiesBrowser ?? this.cookiesBrowser,
      cookiesProfile: cookiesProfile ?? this.cookiesProfile,
      proxy: proxy ?? this.proxy,
      proxyScope: proxyScope ?? this.proxyScope,
      timeoutSec: timeoutSec ?? this.timeoutSec,
      concurrency: concurrency ?? this.concurrency,
      downloadDir: downloadDir ?? this.downloadDir,
      storageBackend: storageBackend ?? this.storageBackend,
      webdavBaseUrl: webdavBaseUrl ?? this.webdavBaseUrl,
      webdavUsername: webdavUsername ?? this.webdavUsername,
      webdavPassword: webdavPassword ?? this.webdavPassword,
      webdavRoot: webdavRoot ?? this.webdavRoot,
      autoUpload: autoUpload ?? this.autoUpload,
    );
  }
}

/// 爬取任务状态：queued / running / done / failed / canceled。
class CrawlJob {
  String id;
  String key;
  String url;
  String title;
  String platform;
  String status;
  int progress;
  int downloaded;
  int total;
  int speed;
  int eta;
  String error;
  String file;
  String videoId;
  String uploader;
  int duration;
  String thumbnail;
  String description;
  String category;
  List<String> tags;
  String subject;
  String note;
  bool serial;
  int? seq;
  int attempts;
  int size;
  String archivedPath;
  String archivedMode;
  String createdAt;
  String updatedAt;
  String? startedAt;
  String? finishedAt;

  CrawlJob({
    required this.id,
    required this.key,
    required this.url,
    this.title = '',
    this.platform = '网页视频',
    this.status = 'queued',
    this.progress = 0,
    this.downloaded = 0,
    this.total = 0,
    this.speed = 0,
    this.eta = 0,
    this.error = '',
    this.file = '',
    this.videoId = '',
    this.uploader = '',
    this.duration = 0,
    this.thumbnail = '',
    this.description = '',
    this.category = '',
    List<String>? tags,
    this.subject = '',
    this.note = '',
    this.serial = false,
    this.seq,
    this.attempts = 0,
    this.size = 0,
    this.archivedPath = '',
    this.archivedMode = '',
    required this.createdAt,
    required this.updatedAt,
    this.startedAt,
    this.finishedAt,
  }) : tags = tags ?? [];

  factory CrawlJob.fromJson(Map<String, dynamic> j) => CrawlJob(
        id: (j['id'] as String?) ?? '',
        key: (j['key'] as String?) ?? '',
        url: (j['url'] as String?) ?? '',
        title: (j['title'] as String?) ?? '',
        platform: (j['platform'] as String?) ?? '网页视频',
        status: (j['status'] as String?) ?? 'queued',
        progress: (j['progress'] as num?)?.toInt() ?? 0,
        downloaded: (j['downloaded'] as num?)?.toInt() ?? 0,
        total: (j['total'] as num?)?.toInt() ?? 0,
        speed: (j['speed'] as num?)?.toInt() ?? 0,
        eta: (j['eta'] as num?)?.toInt() ?? 0,
        error: (j['error'] as String?) ?? '',
        file: (j['file'] as String?) ?? '',
        videoId: (j['videoId'] as String?) ?? '',
        uploader: (j['uploader'] as String?) ?? '',
        duration: (j['duration'] as num?)?.toInt() ?? 0,
        thumbnail: (j['thumbnail'] as String?) ?? '',
        description: (j['description'] as String?) ?? '',
        category: (j['category'] as String?) ?? '',
        tags: (j['tags'] as List?)?.map((e) => e.toString()).toList() ?? [],
        subject: (j['subject'] as String?) ?? '',
        note: (j['note'] as String?) ?? '',
        serial: (j['serial'] as bool?) ?? false,
        seq: (j['seq'] as num?)?.toInt(),
        attempts: (j['attempts'] as num?)?.toInt() ?? 0,
        size: (j['size'] as num?)?.toInt() ?? 0,
        archivedPath: (j['archivedPath'] as String?) ?? '',
        archivedMode: (j['archivedMode'] as String?) ?? '',
        createdAt: (j['createdAt'] as String?) ?? '',
        updatedAt: (j['updatedAt'] as String?) ?? '',
        startedAt: j['startedAt'] as String?,
        finishedAt: j['finishedAt'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'key': key,
        'url': url,
        'title': title,
        'platform': platform,
        'status': status,
        'progress': progress,
        'downloaded': downloaded,
        'total': total,
        'speed': speed,
        'eta': eta,
        'error': error,
        'file': file,
        'videoId': videoId,
        'uploader': uploader,
        'duration': duration,
        'thumbnail': thumbnail,
        'description': description,
        'category': category,
        'tags': tags,
        'subject': subject,
        'note': note,
        'serial': serial,
        'seq': seq,
        'attempts': attempts,
        'size': size,
        'archivedPath': archivedPath,
        'archivedMode': archivedMode,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'startedAt': startedAt,
        'finishedAt': finishedAt,
      };
}

/// 视频链接收藏清单条目（可备注、标主题、排序、按顺序下载）。
class WatchItem {
  String id;
  String url;
  String title;
  String subject;
  String note;
  String status; // idle | queued | skipped | done | failed
  String lastRunAt;
  String addedAt;
  int order;
  String updatedAt;

  WatchItem({
    required this.id,
    required this.url,
    this.title = '',
    this.subject = '',
    this.note = '',
    this.status = 'idle',
    this.lastRunAt = '',
    required this.addedAt,
    this.order = 0,
    this.updatedAt = '',
  });

  factory WatchItem.fromJson(Map<String, dynamic> j) => WatchItem(
        id: (j['id'] as String?) ?? '',
        url: (j['url'] as String?) ?? '',
        title: (j['title'] as String?) ?? '',
        subject: (j['subject'] as String?) ?? '',
        note: (j['note'] as String?) ?? '',
        status: (j['status'] as String?) ?? 'idle',
        lastRunAt: (j['lastRunAt'] as String?) ?? '',
        addedAt: (j['addedAt'] as String?) ?? '',
        order: (j['order'] as num?)?.toInt() ?? 0,
        updatedAt: (j['updatedAt'] as String?) ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'url': url,
        'title': title,
        'subject': subject,
        'note': note,
        'status': status,
        'lastRunAt': lastRunAt,
        'addedAt': addedAt,
        'order': order,
        'updatedAt': updatedAt,
      };
}

/// 已归档视频库索引。
class CrawlLibraryItem {
  String id;
  String title;
  String url;
  String platform;
  String file;
  String mode;
  String summary;
  String category;
  List<String> tags;
  String at;

  CrawlLibraryItem({
    required this.id,
    required this.title,
    required this.url,
    this.platform = '',
    this.file = '',
    this.mode = 'local',
    this.summary = '',
    this.category = '',
    List<String>? tags,
    this.at = '',
  }) : tags = tags ?? [];

  factory CrawlLibraryItem.fromJson(Map<String, dynamic> j) =>
      CrawlLibraryItem(
        id: (j['id'] as String?) ?? '',
        title: (j['title'] as String?) ?? '',
        url: (j['url'] as String?) ?? '',
        platform: (j['platform'] as String?) ?? '',
        file: (j['file'] as String?) ?? '',
        mode: (j['mode'] as String?) ?? 'local',
        summary: (j['summary'] as String?) ?? '',
        category: (j['category'] as String?) ?? '',
        tags: (j['tags'] as List?)?.map((e) => e.toString()).toList() ?? [],
        at: (j['at'] as String?) ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'url': url,
        'platform': platform,
        'file': file,
        'mode': mode,
        'summary': summary,
        'category': category,
        'tags': tags,
        'at': at,
      };
}

/// 探测结果（单视频或播放列表摘要）。
class ProbeInfo {
  final String kind; // video | playlist
  final String id;
  final String title;
  final String uploader;
  final int duration;
  final String thumbnail;
  final String description;
  final String webpageUrl;
  final String extractor;
  final bool hasFfmpeg;
  final List<ProbeFormat> formats;
  final int count;
  final List<ProbeEntry> entries;

  ProbeInfo({
    required this.kind,
    this.id = '',
    this.title = '',
    this.uploader = '',
    this.duration = 0,
    this.thumbnail = '',
    this.description = '',
    this.webpageUrl = '',
    this.extractor = '',
    this.hasFfmpeg = false,
    List<ProbeFormat>? formats,
    this.count = 0,
    List<ProbeEntry>? entries,
  })  : formats = formats ?? [],
        entries = entries ?? [];

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'id': id,
        'title': title,
        'uploader': uploader,
        'duration': duration,
        'thumbnail': thumbnail,
        'description': description,
        'webpageUrl': webpageUrl,
        'extractor': extractor,
        'hasFfmpeg': hasFfmpeg,
        'formats': formats.map((f) => f.toJson()).toList(),
        'count': count,
        'entries': entries.map((e) => e.toJson()).toList(),
      };
}

class ProbeFormat {
  final String id;
  final String label;
  ProbeFormat({required this.id, required this.label});
  Map<String, dynamic> toJson() => {'id': id, 'label': label};
}

class ProbeEntry {
  final String id;
  final String title;
  final String url;
  final int duration;
  ProbeEntry(
      {required this.id,
      required this.title,
      required this.url,
      required this.duration});
  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'url': url, 'duration': duration};
}

class CrawlEngineStatus {
  final bool ready;
  final String kind; // path | local | system | python
  final String path;
  final String version;
  final String ffmpeg;
  final String downloadUrl;
  CrawlEngineStatus({
    required this.ready,
    this.kind = '',
    this.path = '',
    this.version = '',
    this.ffmpeg = '',
    this.downloadUrl = '',
  });

  Map<String, dynamic> toJson() => {
        'ready': ready,
        'kind': kind,
        'path': path,
        'version': version,
        'ffmpeg': ffmpeg,
        'downloadUrl': downloadUrl,
      };
}

/// 爬取模块统一异常，code 便于 UI 区分（NO_ENGINE/BLOCKED/PROBE_FAILED/...）。
class CrawlException implements Exception {
  final String message;
  final String code;
  final String stderr;
  CrawlException(this.message, {this.code = '', this.stderr = ''});

  @override
  String toString() => message;
}

/// 稳定的短哈希（不依赖 crypto 包），用于任务/清单去重键。
String crawlKeyOf(String url) {
  final s = url.trim().toLowerCase();
  var h = 0x811c9dc5;
  for (var i = 0; i < s.length; i++) {
    h ^= s.codeUnitAt(i);
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

String crawlNowIso() => DateTime.now().toUtc().toIso8601String();

String crawlPrettyTime(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.month)}/${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

String crawlFormatBytes(int bytes) {
  if (bytes <= 0) return '0 MB';
  const units = ['B', 'KB', 'MB', 'GB'];
  double v = bytes.toDouble();
  var u = 0;
  while (v >= 1024 && u < units.length - 1) {
    v /= 1024;
    u++;
  }
  return '${v.toStringAsFixed(u == 0 ? 0 : 1)} ${units[u]}';
}

String crawlFormatSpeed(int bytesPerSec) =>
    '${crawlFormatBytes(bytesPerSec)}/s';

String crawlFormatEta(int seconds) {
  if (seconds <= 0) return '--';
  final m = seconds ~/ 60;
  final s = seconds % 60;
  if (m <= 0) return '${s}s';
  return '${m}m${s.toString().padLeft(2, '0')}s';
}

/// 便于测试的 JSON 往返。
String crawlEncode(Object o) => jsonEncode(o);
