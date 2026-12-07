import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:link_collector/crawl/crawl_archive.dart';
import 'package:link_collector/crawl/crawl_engine.dart';
import 'package:link_collector/crawl/crawl_models.dart';
import 'package:link_collector/crawl/crawl_platforms.dart';
import 'package:link_collector/crawl/crawl_queue.dart';
import 'package:link_collector/crawl/crawl_store.dart';
import 'package:link_collector/crawl/crawl_watchlist.dart';

void main() {
  group('平台台账与拦截', () {
    test('抓不了的平台即使开 cookies 也拦截', () {
      expect(crawlBlocked('https://weixin.qq.com/r/abc', CrawlSettings())?.name,
          '微信视频号');
      expect(
          crawlBlocked('https://channels.weixin.qq.com/x', CrawlSettings())?.name,
          '微信视频号');
    });

    test('需 cookies 的平台在未配置时拦截，配置后放行', () {
      expect(crawlBlocked('https://www.douyin.com/video/1', CrawlSettings())?.name,
          '抖音');
      expect(
          crawlBlocked('https://www.douyin.com/video/1',
              CrawlSettings(cookiesBrowser: 'chrome')),
          isNull);
      expect(
          crawlBlocked('https://www.xiaohongshu.com/explore/1', CrawlSettings())
              ?.name,
          '小红书');
    });

    test('开放平台直接放行', () {
      expect(crawlBlocked('https://www.bilibili.com/video/BV1xx', CrawlSettings()),
          isNull);
      expect(crawlBlocked('https://www.acfun.cn/v/ac123', CrawlSettings()), isNull);
      expect(crawlBlocked('https://www.youtube.com/watch?v=abc', CrawlSettings()),
          isNull);
    });

    test('能力台账数量与分组', () {
      final cap = crawlCapability(CrawlSettings());
      expect(cap.openCount, greaterThan(15));
      expect(cap.cookiesCount, 7);
      expect(cap.closedCount, 7);
      expect(cap.open, isNotEmpty);
      expect(cap.cookies, isNotEmpty);
      expect(cap.closed, isNotEmpty);
    });
  });

  group('纯工具函数', () {
    test('crawlKeyOf 大小写不敏感且稳定', () {
      expect(crawlKeyOf('https://A.com/x'), crawlKeyOf('https://a.com/x'));
      expect(crawlKeyOf('https://a.com/x'), isNot(crawlKeyOf('https://a.com/y')));
    });

    test('crawlSafeName 清洗非法字符、空值兜底、截断', () {
      expect(crawlSafeName('a/b:c*d?e"f<g>h|i'), 'a_b_c_d_e_f_g_h_i');
      expect(crawlSafeName('   '), 'video');
      expect(crawlSafeName('x' * 200).length, 90);
    });

    test('字节与时间格式化', () {
      expect(crawlFormatBytes(1024), '1.0 KB');
      expect(crawlFormatEta(65), '1m05s');
      expect(crawlFormatEta(0), '--');
    });
  });

  group('CrawlStore 持久化往返', () {
    test('设置与任务写入后可重新读出', () async {
      final dir = await Directory.systemTemp.createTemp('crawl_store_test');
      addTearDown(() => dir.deleteSync(recursive: true));

      final s1 = CrawlStore(dir.path);
      s1.patchSettings({'proxy': 'http://127.0.0.1:7897', 'concurrency': 3});
      s1.jobs.add(CrawlJob(
          id: 'j1',
          key: 'k1',
          url: 'https://www.bilibili.com/video/BV1',
          title: '测试视频',
          createdAt: '2026-12-07T00:00:00Z',
          updatedAt: '2026-12-07T00:00:00Z'));
      await s1.flush();

      final s2 = CrawlStore(dir.path);
      expect(s2.settings.proxy, 'http://127.0.0.1:7897');
      expect(s2.settings.concurrency, 3);
      expect(s2.jobs.length, 1);
      expect(s2.jobs.first.title, '测试视频');
    });

    test('空密码不覆盖已有 WebDAV 密码', () async {
      final dir = await Directory.systemTemp.createTemp('crawl_pw_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final s = CrawlStore(dir.path);
      s.patchSettings({
        'storage': {'backend': 'webdav', 'password': 'secret123'}
      });
      s.patchSettings({'storage': {'password': ''}});
      expect(s.settings.webdavPassword, 'secret123');
    });
  });

  group('CrawlWatchlist 清单', () {
    test('去重、排序、移动、清空', () {
      final dir = Directory.systemTemp.createTempSync('crawl_watch_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = CrawlStore(dir.path);
      final wl = CrawlWatchlist(store: store, enqueue: (url,
              {String title = '',
              String subject = '',
              String note = '',
              bool serial = false,
              int? seq}) async =>
          CrawlEnqueueResult(
              ok: true,
              job: CrawlJob(
                  id: 'x',
                  key: crawlKeyOf(url),
                  url: url,
                  createdAt: '',
                  updatedAt: '')));

      expect(wl.add(url: 'https://a.com/1', subject: 'A')['ok'], true);
      expect(wl.add(url: 'https://a.com/1', subject: '重复')['ok'], false);
      expect(wl.add(url: 'https://a.com/2', subject: 'B')['ok'], true);
      expect(wl.list().map((e) => e.subject).toList(), ['A', 'B']);

      wl.move(wl.list().first.id, 'down');
      expect(wl.list().map((e) => e.subject).toList(), ['B', 'A']);

      wl.clear();
      expect(wl.list(), isEmpty);
    });

    test('runAll 按顺序串行入队并带 seq', () async {
      final dir = await Directory.systemTemp.createTemp('crawl_runall_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = CrawlStore(dir.path);
      final calls = <Map<String, dynamic>>[];
      final wl = CrawlWatchlist(
        store: store,
        enqueue: (url,
            {String title = '',
            String subject = '',
            String note = '',
            bool serial = false,
            int? seq}) async {
          calls.add({'url': url, 'serial': serial, 'seq': seq});
          return CrawlEnqueueResult(
              ok: true,
              job: CrawlJob(
                  id: 'x',
                  key: crawlKeyOf(url),
                  url: url,
                  createdAt: '',
                  updatedAt: ''));
        },
      );
      wl.add(url: 'https://a.com/1', subject: 'A');
      wl.add(url: 'https://a.com/2', subject: 'B');
      wl.add(url: 'https://a.com/3', subject: 'C');

      final res = await wl.runAll();
      expect(res['added'], 3);
      expect(calls.map((c) => c['seq']).toList(), [0, 1, 2]);
      expect(calls.every((c) => c['serial'] == true), isTrue);
    });
  });

  group('CrawlQueue 入队拦截与去重', () {
    test('不支持平台直接拒绝且不触发下载', () {
      final dir = Directory.systemTemp.createTempSync('crawl_q_block');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = CrawlStore(dir.path);
      final q = CrawlQueue(
          store: store, engine: CrawlEngine(userData: dir.path), dataDir: dir.path);
      final r = q.enqueue('https://weixin.qq.com/r/abc');
      expect(r.ok, false);
      expect(r.reason, contains('视频号'));
      expect(q.jobs, isEmpty);
    });

    test('重复活跃链接被去重', () {
      final dir = Directory.systemTemp.createTempSync('crawl_q_dup');
      addTearDown(() => dir.deleteSync(recursive: true));
      final url = 'https://www.bilibili.com/video/BV1dup';
      final store = CrawlStore(dir.path);
      store.jobs.add(CrawlJob(
          id: 'j1',
          key: crawlKeyOf(url),
          url: url,
          status: 'queued',
          createdAt: '',
          updatedAt: ''));
      final q = CrawlQueue(
          store: store, engine: CrawlEngine(userData: dir.path), dataDir: dir.path);
      final r = q.enqueue(url);
      expect(r.ok, false);
      expect(r.reason, contains('已经在队列'));
    });
  });
}
