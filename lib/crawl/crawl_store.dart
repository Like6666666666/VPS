import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'crawl_models.dart';

/// 爬取数据持久化：设置、任务、清单、库索引。单文件 JSON + 防抖原子写。
/// 移植自 StudyVault electron/crawl/store.js。
class CrawlStore {
  final String dir;
  late final File file;

  CrawlSettings settings = CrawlSettings();
  List<CrawlJob> jobs = [];
  List<WatchItem> watch = [];
  List<CrawlLibraryItem> library = [];
  Map<String, String> seen = {};

  Timer? _saveTimer;
  Future<void> _writeChain = Future.value();

  CrawlStore(this.dir) {
    file = File('$dir${Platform.pathSeparator}crawl.json');
    load();
  }

  void load() {
    try {
      if (!file.existsSync()) {
        Directory(dir).createSync(recursive: true);
        return;
      }
      final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      settings = CrawlSettings.fromJson(
          (raw['settings'] as Map<String, dynamic>?) ?? const {});
      jobs = ((raw['jobs'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => CrawlJob.fromJson(e.cast<String, dynamic>()))
          .toList();
      watch = ((raw['watch'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => WatchItem.fromJson(e.cast<String, dynamic>()))
          .toList();
      library = ((raw['library'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => CrawlLibraryItem.fromJson(e.cast<String, dynamic>()))
          .toList();
      seen = ((raw['seen'] as Map?) ?? const {})
          .map((k, v) => MapEntry(k.toString(), v.toString()));
    } catch (_) {
      // 损坏文件不致命，从空数据开始
      try {
        Directory(dir).createSync(recursive: true);
      } catch (_) {}
    }
  }

  /// 防抖保存（400ms），高频进度更新不会打爆磁盘。
  void save() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), () {
      _saveTimer = null;
      unawaited(flush());
    });
  }

  /// 立即落盘（测试/退出时调用）。
  Future<void> flush() {
    _saveTimer?.cancel();
    final data = {
      'settings': settings.toJson(),
      'jobs': jobs.map((j) => j.toJson()).toList(),
      'watch': watch.map((w) => w.toJson()).toList(),
      'library': library.map((l) => l.toJson()).toList(),
      'seen': seen,
    };
    final encoded = const JsonEncoder.withIndent('  ').convert(data);
    _writeChain = _writeChain.then((_) async {
      try {
        final d = Directory(dir);
        if (!d.existsSync()) d.createSync(recursive: true);
        final tmp = File('${file.path}.tmp');
        await tmp.writeAsString(encoded, flush: true);
        if (file.existsSync()) file.deleteSync();
        await tmp.rename(file.path);
      } catch (_) {
        // 写失败不致命，下次再写
      }
    });
    return _writeChain;
  }

  /// 合并设置；密码/密钥留空表示不修改。
  CrawlSettings patchSettings(Map<String, dynamic> patch) {
    final merged = _deepMerge(settings.toJson(), patch);
    // 空密码不覆盖已有密码
    final storage = merged['storage'] as Map<String, dynamic>?;
    if (storage != null && (storage['password'] as String? ?? '').isEmpty) {
      storage['password'] = settings.webdavPassword;
    }
    settings = CrawlSettings.fromJson(merged);
    save();
    return settings;
  }

  Map<String, dynamic> _deepMerge(Map<String, dynamic> base, Map<String, dynamic> patch) {
    final out = Map<String, dynamic>.from(base);
    patch.forEach((k, v) {
      if (v is Map && base[k] is Map) {
        out[k] = _deepMerge((base[k] as Map).cast<String, dynamic>(), v.cast<String, dynamic>());
      } else if (v != null) {
        out[k] = v;
      }
    });
    return out;
  }

  /// 脱敏设置（密码不回显）。
  Map<String, dynamic> publicSettings() => settings.publicJson();
}
