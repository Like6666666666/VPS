import 'crawl_models.dart';
import 'crawl_store.dart';

/// 入队结果（由队列提供）。
class CrawlEnqueueResult {
  final bool ok;
  final String reason;
  final CrawlJob? job;
  CrawlEnqueueResult({required this.ok, this.reason = '', this.job});
}

typedef CrawlEnqueueFn = Future<CrawlEnqueueResult> Function(
  String url, {
  String title,
  String subject,
  String note,
  bool serial,
  int? seq,
});

/// 视频链接收藏清单：先攒链接（备注/主题/排序），再按顺序一次性入队下载。
/// 移植自 StudyVault electron/crawl/watchlist.js。
class CrawlWatchlist {
  final CrawlStore store;
  final CrawlEnqueueFn enqueue;
  final void Function(List<WatchItem> items)? onChanged;

  CrawlWatchlist({required this.store, required this.enqueue, this.onChanged});

  List<WatchItem> get items => store.watch;

  List<WatchItem> sorted() {
    final list = List<WatchItem>.from(items);
    list.sort((a, b) => a.order.compareTo(b.order));
    return list;
  }

  List<WatchItem> list() => sorted().map((e) => WatchItem.fromJson(e.toJson())).toList();

  void _reorder() {
    for (var i = 0; i < items.length; i++) {
      items[i].order = i;
    }
  }

  Map<String, dynamic> add({
    required String url,
    String subject = '',
    String note = '',
    String title = '',
  }) {
    final u = url.trim();
    if (!u.startsWith('http://') && !u.startsWith('https://')) {
      return {'ok': false, 'reason': '不是有效的 http(s) 链接'};
    }
    final key = crawlKeyOf(u);
    if (items.any((it) => crawlKeyOf(it.url) == key)) {
      return {'ok': false, 'reason': '这个链接已经在清单里了'};
    }
    final now = crawlNowIso();
    final item = WatchItem(
      id: '$key-${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}',
      url: u,
      title: title.trim(),
      subject: subject.trim(),
      note: note.trim(),
      status: 'idle',
      addedAt: now,
      order: items.length,
      updatedAt: now,
    );
    items.add(item);
    store.save();
    onChanged?.call(list());
    return {'ok': true, 'item': item, 'total': items.length};
  }

  Map<String, dynamic> patch(String id, {String? subject, String? note, String? title, int? order}) {
    final it = items.where((x) => x.id == id).cast<WatchItem?>().firstOrNull;
    if (it == null) return {'ok': false, 'reason': '清单里没有这一条'};
    if (subject != null) it.subject = subject.trim();
    if (note != null) it.note = note.trim();
    if (title != null) it.title = title.trim();
    if (order != null) it.order = order;
    it.updatedAt = crawlNowIso();
    _reorder();
    store.save();
    onChanged?.call(list());
    return {'ok': true, 'item': it};
  }

  Map<String, dynamic> remove(String id) {
    final i = items.indexWhere((x) => x.id == id);
    if (i < 0) return {'ok': false, 'reason': '清单里没有这一条'};
    items.removeAt(i);
    _reorder();
    store.save();
    onChanged?.call(list());
    return {'ok': true};
  }

  Map<String, dynamic> move(String id, String dir) {
    final ordered = sorted();
    final i = ordered.indexWhere((x) => x.id == id);
    if (i < 0) return {'ok': false, 'reason': '清单里没有这一条'};
    final j = dir == 'up' ? i - 1 : i + 1;
    if (j < 0 || j >= ordered.length) {
      return {'ok': false, 'reason': dir == 'up' ? '已经在最上面了' : '已经在最下面了'};
    }
    final it = ordered.removeAt(i);
    ordered.insert(j, it);
    for (var k = 0; k < ordered.length; k++) {
      ordered[k].order = k;
    }
    store.watch = ordered;
    store.save();
    onChanged?.call(list());
    return {'ok': true};
  }

  Map<String, dynamic> clear() {
    final n = items.length;
    store.watch = [];
    store.save();
    onChanged?.call(list());
    return {'ok': true, 'removed': n};
  }

  /// 按清单顺序把全部链接入队；队列按 seq 逐条串行下载。
  Future<Map<String, dynamic>> runAll() async {
    final ordered = sorted();
    if (ordered.isEmpty) return {'added': 0, 'skipped': <Map<String, String>>[], 'reason': '清单是空的'};
    final added = <CrawlJob>[];
    final skipped = <Map<String, String>>[];
    for (var i = 0; i < ordered.length; i++) {
      final it = ordered[i];
      final r = await enqueue(it.url,
          title: it.title, subject: it.subject, note: it.note, serial: true, seq: i);
      if (r.ok && r.job != null) {
        added.add(r.job!);
        it.status = 'queued';
        it.lastRunAt = crawlNowIso();
      } else {
        skipped.add({'url': it.url, 'subject': it.subject, 'reason': r.reason});
        it.status = 'skipped';
      }
    }
    store.save();
    onChanged?.call(list());
    return {'added': added.length, 'skipped': skipped, 'jobs': added.map((j) => j.id).toList()};
  }
}

extension _FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull {
    final it = iterator;
    return it.moveNext() ? it.current : null;
  }
}
