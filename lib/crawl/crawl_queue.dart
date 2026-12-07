import 'dart:async';
import 'dart:io';

import 'crawl_archive.dart';
import 'crawl_engine.dart';
import 'crawl_models.dart';
import 'crawl_platforms.dart';
import 'crawl_store.dart';
import 'crawl_watchlist.dart';

/// 下载队列：并发控制、去重、进度节流、取消/重试、归档串联。
/// 移植自 StudyVault electron/crawl/queue.js（去掉 AI 摘要，主题直接作为分类）。
class CrawlQueue {
  final CrawlStore store;
  final CrawlEngine engine;
  final String dataDir;
  final void Function(String event, CrawlJob job)? onEvent;

  late final String stagingDir;
  late final String libraryDir;

  final Map<String, CrawlJob> running = {};
  final Map<String, Process> _processes = {};
  final Set<String> _canceled = {};
  final Map<String, DateTime> _lastEmit = {};
  bool _pumping = false;

  CrawlQueue({
    required this.store,
    required this.engine,
    required this.dataDir,
    this.onEvent,
  }) {
    stagingDir = '$dataDir${Platform.pathSeparator}staging';
    libraryDir = '$dataDir${Platform.pathSeparator}library';
  }

  List<CrawlJob> get jobs => store.jobs;

  Map<String, int> stats() {
    final by = {'queued': 0, 'running': 0, 'done': 0, 'failed': 0, 'canceled': 0};
    for (final j in jobs) {
      by[j.status] = (by[j.status] ?? 0) + 1;
    }
    return {
      'total': jobs.length,
      ...by,
      'runningIds': running.length,
    };
  }

  void _emit(CrawlJob job, {bool force = false}) {
    store.save();
    final now = DateTime.now();
    final last = _lastEmit[job.id];
    if (!force && job.status == 'running' && last != null && now.difference(last).inMilliseconds < 350) {
      return;
    }
    _lastEmit[job.id] = now;
    onEvent?.call('job', job);
  }

  CrawlJob? _findActiveByUrl(String url) {
    final k = crawlKeyOf(url);
    for (final j in jobs) {
      if (j.key == k && (j.status == 'queued' || j.status == 'running')) return j;
    }
    return null;
  }

  CrawlEnqueueResult enqueue(
    String url, {
    String title = '',
    List<String> tags = const [],
    String subject = '',
    String note = '',
    bool serial = false,
    int? seq,
  }) {
    final trimmed = url.trim();
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      return CrawlEnqueueResult(ok: false, reason: '不是有效的 http(s) 链接');
    }
    final block = crawlBlocked(trimmed, store.settings);
    if (block != null) {
      return CrawlEnqueueResult(
          ok: false, reason: '${block.name}：${block.reason}。${block.workaround}');
    }
    if (_findActiveByUrl(trimmed) != null) {
      return CrawlEnqueueResult(ok: false, reason: '这个链接已经在队列里');
    }

    final now = crawlNowIso();
    final job = CrawlJob(
      id: '${crawlKeyOf(trimmed)}-${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}',
      key: crawlKeyOf(trimmed),
      url: trimmed,
      title: title.trim(),
      platform: crawlPlatformsFor(trimmed).isNotEmpty
          ? crawlPlatformsFor(trimmed).first.name
          : '网页视频',
      status: 'queued',
      tags: List<String>.from(tags),
      subject: subject.trim(),
      note: note.trim(),
      category: subject.trim(),
      serial: serial,
      seq: seq,
      createdAt: now,
      updatedAt: now,
    );
    jobs.insert(0, job);
    store.save();
    _emit(job, force: true);
    pump();
    return CrawlEnqueueResult(ok: true, job: job);
  }

  List<Map<String, dynamic>> enqueueMany(List<String> urls, {List<String> tags = const [], Map<String, dynamic> extra = const {}}) {
    final added = <CrawlJob>[];
    final skipped = <Map<String, String>>[];
    for (final u in urls) {
      final r = enqueue(u,
          title: (extra['title'] as String?) ?? '',
          tags: tags,
          subject: (extra['subject'] as String?) ?? '',
          note: (extra['note'] as String?) ?? '',
          serial: (extra['serial'] as bool?) ?? false,
          seq: extra['seq'] as int?);
      if (r.ok && r.job != null) {
        added.add(r.job!);
      } else {
        skipped.add({'url': u, 'reason': r.reason});
      }
    }
    return [
      for (final j in added) {'job': j},
      ...skipped.map((s) => {'skipped': s}),
    ];
  }

  bool cancel(String id) {
    final j = jobs.where((x) => x.id == id).cast<CrawlJob?>().firstOrNull;
    if (j == null) return false;
    if (j.status == 'queued') {
      j.status = 'canceled';
      j.updatedAt = crawlNowIso();
      _emit(j, force: true);
      return true;
    }
    if (j.status == 'running') {
      _canceled.add(id);
      j.status = 'canceled';
      j.updatedAt = crawlNowIso();
      final p = _processes[id];
      if (p != null) {
        try {
          p.kill(ProcessSignal.sigkill);
        } catch (_) {}
      }
      _emit(j, force: true);
      return true;
    }
    return false;
  }

  bool retry(String id) {
    final j = jobs.where((x) => x.id == id).cast<CrawlJob?>().firstOrNull;
    if (j == null) return false;
    if (j.status == 'running' || j.status == 'queued') return false;
    j.status = 'queued';
    j.error = '';
    j.progress = 0;
    j.updatedAt = crawlNowIso();
    _emit(j, force: true);
    pump();
    return true;
  }

  bool remove(String id) {
    final i = jobs.indexWhere((x) => x.id == id);
    if (i < 0) return false;
    if (jobs[i].status == 'running') cancel(id);
    jobs.removeAt(i);
    store.save();
    onEvent?.call('remove', jobs[i]);
    return true;
  }

  bool clearFinished() {
    store.jobs = jobs.where((j) => j.status == 'running' || j.status == 'queued').toList();
    store.save();
    onEvent?.call('reset', CrawlJob(id: '', key: '', url: '', createdAt: '', updatedAt: ''));
    return true;
  }

  Future<void> pump() async {
    if (_pumping) return;
    _pumping = true;
    try {
      final limit = store.settings.concurrency.clamp(1, 4);
      while (running.length < limit) {
        final serialRunning = running.values.any((j) => j.serial);
        final next = jobs
            .where((j) => j.status == 'queued')
            .where((j) => !(j.serial && serialRunning))
            .toList()
          ..sort((a, b) {
            final sa = a.seq ?? 1 << 30;
            final sb = b.seq ?? 1 << 30;
            if (sa != sb) return sa.compareTo(sb);
            return a.createdAt.compareTo(b.createdAt);
          });
        if (next.isEmpty) break;
        unawaited(_run(next.first));
        if (running.length >= limit) break;
        await Future.delayed(const Duration(milliseconds: 30));
      }
    } finally {
      _pumping = false;
    }
  }

  Future<void> _run(CrawlJob job) async {
    job.status = 'running';
    job.startedAt = crawlNowIso();
    job.attempts += 1;
    _canceled.remove(job.id);
    running[job.id] = job;
    _emit(job, force: true);

    final dir = '$stagingDir${Platform.pathSeparator}${job.id}';
    try {
      // 1) 探测元数据（顺便确认能抓）
      if (job.title.isEmpty) {
        try {
          final info = await engine.probe(job.url, store.settings);
          if (info.kind == 'video') {
            job.title = info.title;
            job.videoId = info.id;
            job.uploader = info.uploader;
            job.duration = info.duration;
            job.thumbnail = info.thumbnail;
            job.description = info.description;
            _emit(job, force: true);
          } else {
            throw CrawlException('这是播放列表/频道链接，请逐个链接加入');
          }
        } on CrawlException catch (e) {
          if (e.code != 'BLOCKED') {
            job.error = e.message;
            job.status = 'failed';
            job.updatedAt = crawlNowIso();
            running.remove(job.id);
            _emit(job, force: true);
            unawaited(pump());
            return;
          }
          rethrow;
        }
      }

      if (_canceled.contains(job.id)) {
        throw CrawlException('已取消', code: 'CANCELED');
      }

      // 2) 下载
      final result = await engine.download(job.url, dir, store.settings,
          onProgress: (p) {
            job.progress = p.percent;
            job.downloaded = p.downloaded;
            job.total = p.total;
            job.speed = p.speed;
            job.eta = p.eta;
            _emit(job);
          }, onSpawn: (proc) {
        _processes[job.id] = proc;
      });

      job.file = result.file;
      job.progress = 100;
      job.speed = 0;
      job.eta = 0;

      // 3) 归档（本地或 WebDAV/OpenList）
      final archived = await CrawlArchive.archive(
        file: result.file,
        meta: job,
        settings: store.settings,
        libraryDir: libraryDir,
      );
      job.archivedPath = archived.path;
      job.archivedMode = archived.mode;
      if (archived.error.isNotEmpty) job.error = archived.error;
      try {
        final f = File(result.file);
        if (f.existsSync()) job.size = f.lengthSync();
      } catch (_) {}

      job.status = 'done';
      job.finishedAt = crawlNowIso();
      job.updatedAt = job.finishedAt!;

      store.library.insert(
          0,
          CrawlLibraryItem(
            id: job.id,
            title: job.title,
            url: job.url,
            platform: job.platform,
            file: archived.path,
            mode: archived.mode,
            category: job.category,
            tags: job.tags,
            at: job.finishedAt!,
          ));
      if (store.library.length > 500) {
        store.library = store.library.sublist(0, 500);
      }
      store.seen[crawlKeyOf(job.url)] = job.finishedAt!;
    } catch (e) {
      if (_canceled.contains(job.id) || (e is CrawlException && e.code == 'CANCELED')) {
        job.status = 'canceled';
      } else {
        job.status = 'failed';
        job.error = e is CrawlException ? e.message : '$e';
        if (e is CrawlException && e.code == 'TIMEOUT') {
          job.error = '下载超时（可在设置里调大超时时间）';
        }
      }
      job.updatedAt = crawlNowIso();
    } finally {
      _processes.remove(job.id);
      running.remove(job.id);
      _emit(job, force: true);
      try {
        final d = Directory(dir);
        if (d.existsSync()) d.deleteSync(recursive: true);
      } catch (_) {}
      unawaited(pump());
    }
  }
}

extension _FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull {
    final it = iterator;
    return it.moveNext() ? it.current : null;
  }
}
