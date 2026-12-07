import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'crawl_models.dart';
import 'crawl_platforms.dart';

class CrawlEngineLoc {
  final String cmd;
  final List<String> prefixArgs;
  final String kind; // path | local | system | python
  String version;
  CrawlEngineLoc({
    required this.cmd,
    required this.prefixArgs,
    required this.kind,
    this.version = '',
  });
}

class CrawlDownloadResult {
  final String file;
  CrawlDownloadResult(this.file);
}

class _RunResult {
  final int code;
  final String stdout;
  final String stderr;
  final Process process;
  _RunResult(this.code, this.stdout, this.stderr, this.process);
}

/// 抓取引擎：定位/自动下载 yt-dlp，探测链接，下载并回报进度。
/// 移植自 StudyVault electron/crawl/engine.js，使用 dart:io 子进程。
class CrawlEngine {
  final String userData;
  final String resourcesPath;
  late final String binDir;
  CrawlEngineLoc? _cached;
  Future<CrawlEngineLoc>? _downloading;

  CrawlEngine({required this.userData, this.resourcesPath = ''}) {
    binDir = '$userData${Platform.pathSeparator}bin';
  }

  static const Map<String, String> _downloadUrls = {
    'macos': 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos',
    'windows': 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp.exe',
    'linux': 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp',
  };

  String get _binName => Platform.isWindows ? 'yt-dlp.exe' : 'yt-dlp';

  CrawlEngineLoc? locate() {
    if (_cached != null) return _cached;

    final envBin = Platform.environment['SV_YTDLP_PATH'];
    if (envBin != null && envBin.isNotEmpty && File(envBin).existsSync()) {
      _cached = CrawlEngineLoc(cmd: envBin, prefixArgs: const [], kind: 'path');
      return _cached;
    }

    final candidates = <String>[
      if (resourcesPath.isNotEmpty)
        '$resourcesPath${Platform.pathSeparator}bin${Platform.pathSeparator}$_binName',
      '$binDir${Platform.pathSeparator}$_binName',
    ];
    for (final c in candidates) {
      if (File(c).existsSync() && (Platform.isWindows || _exeOk(c))) {
        _cached = CrawlEngineLoc(cmd: c, prefixArgs: const [], kind: 'local');
        return _cached;
      }
    }

    final sys = _which(Platform.isWindows ? 'yt-dlp' : 'yt-dlp');
    if (sys.isNotEmpty) {
      _cached = CrawlEngineLoc(cmd: sys, prefixArgs: const [], kind: 'system');
      return _cached;
    }

    final py = _pythonModule();
    if (py != null) {
      _cached = CrawlEngineLoc(
          cmd: py.$1, prefixArgs: const ['-m', 'yt_dlp'], kind: 'python', version: py.$2);
      return _cached;
    }
    return null;
  }

  bool _exeOk(String p) {
    try {
      return File(p).existsSync();
    } catch (_) {
      return false;
    }
  }

  String _which(String name) {
    try {
      final r = Process.runSync(
          Platform.isWindows ? 'where' : 'which', [name]);
      if (r.exitCode == 0) {
        final out = (r.stdout as String).trim().split(RegExp(r'\r?\n')).first.trim();
        return out;
      }
    } catch (_) {}
    return '';
  }

  (String, String)? _pythonModule() {
    for (final py in ['python3', 'python']) {
      if (_which(py).isEmpty) continue;
      try {
        final r = Process.runSync(py, ['-c', 'import yt_dlp,sys;sys.stdout.write(yt_dlp.version.__version__)']);
        if (r.exitCode == 0) {
          final v = (r.stdout as String).trim();
          if (v.isNotEmpty) return (py, v);
        }
      } catch (_) {}
    }
    return null;
  }

  String? ffmpegPath() {
    final env = Platform.environment['SV_FFMPEG_PATH'];
    if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
    final candidates = <String>[
      if (resourcesPath.isNotEmpty)
        '$resourcesPath${Platform.pathSeparator}bin${Platform.pathSeparator}${Platform.isWindows ? 'ffmpeg.exe' : 'ffmpeg'}',
      '$binDir${Platform.pathSeparator}${Platform.isWindows ? 'ffmpeg.exe' : 'ffmpeg'}',
    ];
    for (final c in candidates) {
      if (File(c).existsSync()) return c;
    }
    final sys = _which('ffmpeg');
    return sys.isEmpty ? null : sys;
  }

  Future<String> version() async {
    final loc = locate();
    if (loc == null) return '';
    if (loc.version.isNotEmpty) return loc.version;
    try {
      final r = await Process.run(loc.cmd, [...loc.prefixArgs, '--version']);
      final line = (r.stdout as String).trim().split(RegExp(r'\r?\n')).first;
      loc.version = line.replaceFirst(RegExp(r'^yt-dlp\s*', caseSensitive: false), '').trim();
      return loc.version;
    } catch (_) {
      return '';
    }
  }

  CrawlEngineStatus status() {
    final loc = locate();
    return CrawlEngineStatus(
      ready: loc != null,
      kind: loc?.kind ?? '',
      path: loc?.cmd ?? '',
      version: loc?.version ?? '',
      ffmpeg: ffmpegPath() ?? '',
      downloadUrl: _downloadUrls[Platform.operatingSystem] ?? '',
    );
  }

  /// 下载官方二进制到 userData/bin；已有可用二进制则直接返回。
  Future<CrawlEngineLoc> ensureBinary({void Function(int got, int total)? onProgress}) async {
    final existing = locate();
    if (existing != null && existing.kind != 'python') return existing;
    if (_downloading != null) return _downloading!;

    final url = _downloadUrls[Platform.operatingSystem];
    if (url == null) {
      throw CrawlException('当前平台没有可下载的 yt-dlp 二进制', code: 'NO_BINARY');
    }

    _downloading = () async {
      final dir = Directory(binDir);
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final target = File('$binDir${Platform.pathSeparator}$_binName');
      final tmp = File('${target.path}.part');

      final client = HttpClient();
      try {
        final req = await client.getUrl(Uri.parse(url));
        final resp = await req.close();
        if (resp.statusCode != 200) {
          throw CrawlException('下载 yt-dlp 失败：HTTP ${resp.statusCode}', code: 'ENGINE_DL');
        }
        final total = resp.contentLength;
        final sink = tmp.openWrite();
        var got = 0;
        await for (final chunk in resp) {
          sink.add(chunk);
          got += chunk.length;
          onProgress?.call(got, total > 0 ? total : got);
        }
        await sink.close();
        if (target.existsSync()) target.deleteSync();
        tmp.renameSync(target.path);
        if (!Platform.isWindows) {
          Process.runSync('chmod', ['755', target.path]);
        }
        final check = Process.runSync(target.path, ['--version']);
        if (check.exitCode != 0) {
          throw CrawlException('yt-dlp 二进制无法执行：${(check.stderr as String).toString().slice(0, 200)}', code: 'ENGINE_EXEC');
        }
        _cached = CrawlEngineLoc(
            cmd: target.path, prefixArgs: const [], kind: 'local', version: (check.stdout as String).trim());
        return _cached!;
      } finally {
        client.close(force: true);
        _downloading = null;
      }
    }();
    return _downloading!;
  }

  List<String> _baseArgs(CrawlSettings s, String url) {
    final a = <String>[
      '--no-warnings', '--no-color', '--socket-timeout', '15',
      '--retries', '2', '--fragment-retries', '2',
    ];
    final proxy = s.proxy.trim();
    final scope = s.proxyScope;
    final wantProxy = scope == 'all'
        ? true
        : scope == 'off'
            ? false
            : crawlNeedsProxy(url);
    if (proxy.isNotEmpty && (wantProxy == true || (wantProxy == null && scope != 'off'))) {
      a.addAll(['--proxy', proxy]);
    }
    if (s.cookiesBrowser.isNotEmpty) {
      final b = s.cookiesBrowser.toLowerCase();
      a.add('--cookies-from-browser');
      a.add(s.cookiesProfile.isNotEmpty ? '$b:${s.cookiesProfile}' : b);
    }
    final ff = ffmpegPath();
    if (ff != null) a.addAll(['--ffmpeg-location', ff]);
    return a;
  }

  Future<_RunResult> _run(
    CrawlEngineLoc loc,
    List<String> args, {
    void Function(String line)? onLine,
    void Function(Process process)? onSpawn,
    int timeoutMs = 60000,
    String? cwd,
  }) {
    final completer = Completer<_RunResult>();
    var stdout = '';
    var stderr = '';
    var killed = false;
    Timer? timer;

    Process.start(loc.cmd, [...loc.prefixArgs, ...args],
            workingDirectory: cwd, mode: ProcessStartMode.normal)
        .then((p) {
      onSpawn?.call(p);
      if (timeoutMs > 0) {
        timer = Timer(Duration(milliseconds: timeoutMs), () {
          killed = true;
          try {
            p.kill(ProcessSignal.sigkill);
          } catch (_) {}
        });
      }
      p.stdout.transform(utf8.decoder).listen((chunk) {
        stdout += chunk;
        if (onLine != null) {
          for (final line in chunk.split(RegExp(r'\r?\n'))) {
            if (line.trim().isNotEmpty) onLine(line);
          }
        }
      });
      p.stderr.transform(utf8.decoder).listen((chunk) {
        stderr += chunk;
        if (onLine != null) {
          for (final line in chunk.split(RegExp(r'\r?\n'))) {
            if (line.trim().isNotEmpty) onLine(line);
          }
        }
      });
      p.exitCode.then((code) {
        timer?.cancel();
        if (killed) {
          if (!completer.isCompleted) {
            completer.completeError(CrawlException('下载超时', code: 'TIMEOUT', stderr: stderr));
          }
          return;
        }
        if (!completer.isCompleted) {
          completer.complete(_RunResult(code, stdout, stderr, p));
        }
      });
    }).catchError((e) {
      timer?.cancel();
      if (!completer.isCompleted) {
        completer.completeError(CrawlException('无法启动抓取引擎：$e', code: 'NO_ENGINE'));
      }
    });

    return completer.future;
  }

  String lastError(String text) {
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final bad = lines
        .where((l) =>
            RegExp(r'^ERROR:|^WARNING:', caseSensitive: false).hasMatch(l) ||
            RegExp(r'cookies|Sign in|Unsupported|Unable|HTTP Error|not available', caseSensitive: false)
                .hasMatch(l))
        .toList();
    final pick = (bad.isNotEmpty ? bad : lines).takeLast(2).join(' ');
    return pick.replaceFirst(RegExp(r'^ERROR:\s*', caseSensitive: false), '').slice(0, 300);
  }

  /// 探测链接：单视频返回元数据，频道/播放列表返回条目摘要。
  Future<ProbeInfo> probe(String url, CrawlSettings settings) async {
    final loc = locate();
    if (loc == null) throw CrawlException('抓取引擎未就绪', code: 'NO_ENGINE');
    final block = crawlBlocked(url, settings);
    if (block != null) {
      throw CrawlException('${block.name}：${block.reason}', code: 'BLOCKED');
    }
    final args = [..._baseArgs(settings, url), '-J', '--flat-playlist', url];
    final r = await _run(loc, args,
        timeoutMs: (settings.timeoutSec.clamp(10, 120)) * 1000);
    Map<String, dynamic>? data;
    try {
      data = jsonDecode(r.stdout) as Map<String, dynamic>;
    } catch (_) {}
    if (data == null || r.code != 0) {
      final tail = lastError(r.stderr) + (lastError(r.stdout).isNotEmpty ? ' ${lastError(r.stdout)}' : '');
      throw CrawlException(tail.isEmpty ? '解析失败' : tail, code: 'PROBE_FAILED', stderr: r.stderr);
    }

    if (data['_type'] == 'playlist' || data['entries'] is List) {
      final entries = (data['entries'] as List?)?.whereType<Map>().toList() ?? [];
      return ProbeInfo(
        kind: 'playlist',
        title: (data['title'] as String?) ?? '播放列表',
        uploader: (data['uploader'] as String?) ?? (data['channel'] as String?) ?? '',
        count: entries.length,
        entries: entries.take(30).map((e) => ProbeEntry(
              id: (e['id'] as String?) ?? '',
              title: (e['title'] as String?) ?? '',
              url: (e['url'] as String?) ?? (e['webpage_url'] as String?) ?? '',
              duration: (e['duration'] as num?)?.toInt() ?? 0,
            )).toList(),
      );
    }

    final formats = ((data['formats'] as List?) ?? [])
        .whereType<Map>()
        .where((f) => (f['vcodec'] as String?) != null && f['vcodec'] != 'none')
        .map((f) {
          final label = [
            if ((f['height'] as num?) != null) '${(f['height'] as num).toInt()}p',
            (f['ext'] as String?) ?? '',
            if ((f['filesize'] as num?) != null)
              '${((f['filesize'] as num).toDouble() / 1048576).toStringAsFixed(0)}MB',
          ].where((s) => s.isNotEmpty).join(' · ');
          return ProbeFormat(id: (f['format_id'] as String?) ?? '', label: label);
        })
        .where((f) => f.label.isNotEmpty)
        .toSet()
        .toList()
        .take(8)
        .toList();

    return ProbeInfo(
      kind: 'video',
      id: (data['id'] as String?) ?? '',
      title: (data['title'] as String?) ?? '',
      uploader: (data['uploader'] as String?) ?? (data['channel'] as String?) ?? '',
      duration: (data['duration'] as num?)?.toInt() ?? 0,
      thumbnail: (data['thumbnail'] as String?) ?? '',
      description: ((data['description'] as String?) ?? '').slice(0, 2000),
      webpageUrl: (data['webpage_url'] as String?) ?? url,
      extractor: (data['extractor_key'] as String?) ?? (data['extractor'] as String?) ?? '',
      formats: formats,
      hasFfmpeg: ffmpegPath() != null,
    );
  }

  /// 下载单个视频到 destDir。
  Future<CrawlDownloadResult> download(
    String url,
    String destDir,
    CrawlSettings settings, {
    void Function(CrawlProgress p)? onProgress,
    void Function(Process process)? onSpawn,
  }) async {
    final loc = locate();
    if (loc == null) throw CrawlException('抓取引擎未就绪', code: 'NO_ENGINE');
    final block = crawlBlocked(url, settings);
    if (block != null) {
      throw CrawlException('${block.name}：${block.reason}', code: 'BLOCKED');
    }
    final dir = Directory(destDir);
    if (!dir.existsSync()) dir.createSync(recursive: true);

    final hasFf = ffmpegPath() != null;
    final args = [
      ..._baseArgs(settings, url),
      '--no-playlist',
      '--newline',
      '--progress-template',
      '__SVPROG__%(progress._percent_str)s|%(progress.downloaded_bytes)s|%(progress.total_bytes)s|%(progress.total_bytes_estimate)s|%(progress._speed_str)s|%(progress.eta)s',
      '-f', hasFf ? 'bv*+ba/b' : 'best[ext=mp4]/best',
      '--merge-output-format', 'mp4',
      '-o', '$destDir${Platform.pathSeparator}%(title).80B [%(id)s].%(ext)s',
      url,
    ];

    final r = await _run(loc, args,
        timeoutMs: settings.timeoutSec * 1000,
        onSpawn: onSpawn,
        onLine: (line) {
          final idx = line.indexOf('__SVPROG__');
          if (idx >= 0 && onProgress != null) {
            final parts = line
                .slice(idx + '__SVPROG__'.length)
                .split('|')
                .map((x) => x.trim())
                .toList();
            int num(String v) =>
                (v.isEmpty || v == 'NA' || v == 'None') ? 0 : (double.tryParse(v.replaceAll('%', ''))?.toInt() ?? 0);
            int bytes(String v) {
              final m = RegExp(r'([\d.]+)\s*([KMGT]?)i?B', caseSensitive: false).firstMatch(v);
              if (m == null) return 0;
              const mul = {'': 1, 'K': 1024, 'M': 1024 * 1024, 'G': 1024 * 1024 * 1024, 'T': 1024 * 1024 * 1024 * 1024};
              final unit = m.group(2)!.toUpperCase();
              return ((double.tryParse(m.group(1)!) ?? 0) * (mul[unit] ?? 1)).round();
            }

            onProgress(CrawlProgress(
              percent: (num(parts.isNotEmpty ? parts[0] : '0')).clamp(0, 100),
              downloaded: num(parts.length > 1 ? parts[1] : '0'),
              total: num(parts.length > 2 ? parts[2] : '0') != 0
                  ? num(parts[2])
                  : num(parts.length > 3 ? parts[3] : '0'),
              speed: bytes(parts.length > 4 ? parts[4] : '0'),
              eta: num(parts.length > 5 ? parts[5] : '0'),
            ));
          }
        });

    if (r.code != 0) {
      final tail = lastError(r.stderr) + (lastError(r.stdout).isNotEmpty ? ' ${lastError(r.stdout)}' : '');
      throw CrawlException(tail.isEmpty ? '下载失败' : tail,
          code: 'DOWNLOAD_FAILED', stderr: r.stderr.slice(-1500));
    }
    final file = await pickOutput(destDir);
    if (file.isEmpty) throw CrawlException('下载完成但未找到输出文件', code: 'NO_OUTPUT');
    return CrawlDownloadResult(file);
  }

  Future<String> pickOutput(String dir) async {
    final d = Directory(dir);
    if (!d.existsSync()) return '';
    const mediaExt = {'.mp4', '.mkv', '.webm', '.mov', '.m4a', '.mp3', '.opus', '.flac', '.wav'};
    final cands = <File>[];
    await for (final e in d.list(recursive: false)) {
      if (e is! File) continue;
      final name = e.uri.pathSegments.last;
      if (name.startsWith('.') || name.startsWith('_')) continue;
      if (name.endsWith('.part') || name.endsWith('.ytdl') || name.endsWith('.temp')) continue;
      final ext = name.contains('.') ? name.substring(name.lastIndexOf('.')).toLowerCase() : '';
      if (!mediaExt.contains(ext)) continue;
      cands.add(e);
    }
    if (cands.isEmpty) return '';
    cands.sort((a, b) => b.lengthSync().compareTo(a.lengthSync()));
    return cands.first.path;
  }
}

class CrawlProgress {
  final int percent;
  final int downloaded;
  final int total;
  final int speed;
  final int eta;
  CrawlProgress({
    required this.percent,
    required this.downloaded,
    required this.total,
    required this.speed,
    required this.eta,
  });
}

extension _StringSlice on String {
  String slice(int start, [int? end]) {
    if (start < 0) start = 0;
    if (start >= length) return '';
    return end == null ? substring(start) : substring(start, end.clamp(start, length));
  }
}

extension _ListTakeLast<T> on List<T> {
  List<T> takeLast(int n) {
    if (n <= 0) return <T>[];
    return skip(length - n < 0 ? 0 : length - n).toList();
  }
}
