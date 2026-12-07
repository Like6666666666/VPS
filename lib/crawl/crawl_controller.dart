import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'crawl_engine.dart';
import 'crawl_models.dart';
import 'crawl_platforms.dart';
import 'crawl_queue.dart';
import 'crawl_store.dart';
import 'crawl_watchlist.dart';

/// 视频爬取功能的全局控制器（ChangeNotifier），供 CrawlPage 监听。
class CrawlController extends ChangeNotifier {
  CrawlStore? _store;
  CrawlEngine? _engine;
  CrawlQueue? _queue;
  CrawlWatchlist? _watch;

  String dataDir = '';
  bool initialized = false;
  String? initError;

  CrawlEngineStatus engineStatus = CrawlEngineStatus(ready: false);
  bool engineBusy = false;
  String? engineError;
  List<CrawlJob> jobs = [];
  List<WatchItem> watch = [];
  List<CrawlLibraryItem> library = [];
  CrawlSettings settings = CrawlSettings();
  CrawlCapability? capability;

  CrawlStore get store => _store!;
  CrawlEngine get engine => _engine!;
  CrawlQueue get queue => _queue!;
  CrawlWatchlist get watchlist => _watch!;

  Future<void> init() async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      dataDir = '${docs.path}${Platform.pathSeparator}视频抓取';
      _store = CrawlStore(dataDir);
      _engine = CrawlEngine(userData: dataDir);
      _queue = CrawlQueue(
        store: _store!,
        engine: _engine!,
        dataDir: dataDir,
        onEvent: (_, __) {
          jobs = List<CrawlJob>.from(_store!.jobs);
          notifyListeners();
        },
      );
      _watch = CrawlWatchlist(
        store: _store!,
        enqueue: (url,
                {String title = '',
                String subject = '',
                String note = '',
                bool serial = false,
                int? seq}) async =>
            _queue!.enqueue(url,
                title: title, subject: subject, note: note, serial: serial, seq: seq),
        onChanged: (w) {
          watch = w;
          notifyListeners();
        },
      );

      settings = _store!.settings;
      jobs = List<CrawlJob>.from(_store!.jobs);
      watch = _watch!.list();
      library = List<CrawlLibraryItem>.from(_store!.library);
      capability = crawlCapability(settings);
      engineStatus = _engine!.status();
      initialized = true;
      notifyListeners();
    } catch (e) {
      initError = '$e';
      notifyListeners();
    }
  }

  Future<void> refreshEngineStatus() async {
    engineStatus = _engine!.status();
    notifyListeners();
  }

  Future<void> ensureEngine() async {
    engineBusy = true;
    engineError = null;
    notifyListeners();
    try {
      await _engine!.ensureBinary();
      engineStatus = _engine!.status();
    } catch (e) {
      engineError = '引擎准备失败：$e（移动端不支持子进程，请在 Windows/macOS/Linux 桌面端使用）';
    } finally {
      engineBusy = false;
      notifyListeners();
    }
  }

  Future<ProbeInfo> probe(String url) => _engine!.probe(url, settings);

  CrawlEnqueueResult enqueueUrl(String url,
          {String title = '', String subject = '', String note = ''}) =>
      _queue!.enqueue(url, title: title, subject: subject, note: note);

  // ---- 清单 ----
  Map<String, dynamic> watchAdd({required String url, String subject = '', String note = '', String title = ''}) =>
      _watch!.add(url: url, subject: subject, note: note, title: title);
  Map<String, dynamic> watchPatch(String id, {String? subject, String? note, String? title}) =>
      _watch!.patch(id, subject: subject, note: note, title: title);
  Map<String, dynamic> watchRemove(String id) => _watch!.remove(id);
  Map<String, dynamic> watchMove(String id, String dir) => _watch!.move(id, dir);
  Map<String, dynamic> watchClear() => _watch!.clear();
  Future<Map<String, dynamic>> watchRunAll() => _watch!.runAll();

  // ---- 任务 ----
  bool jobCancel(String id) => _queue!.cancel(id);
  bool jobRetry(String id) => _queue!.retry(id);
  bool jobRemove(String id) => _queue!.remove(id);
  bool clearFinished() => _queue!.clearFinished();

  // ---- 设置 ----
  void saveSettings(CrawlSettings next) {
    _store!.patchSettings(next.toJson());
    settings = _store!.settings;
    capability = crawlCapability(settings);
    notifyListeners();
  }

  /// 用系统默认程序打开已下载文件所在目录/文件。
  Future<void> openPath(String path) async {
    if (path.isEmpty) return;
    try {
      if (Platform.isWindows) {
        await Process.run('explorer', ['/select,', path]);
      } else if (Platform.isMacOS) {
        await Process.run('open', ['-R', path]);
      } else {
        await Process.run('xdg-open', [File(path).parent.path]);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    unawaited(_store?.flush());
    super.dispose();
  }
}
