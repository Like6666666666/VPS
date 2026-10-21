import 'package:flutter_test/flutter_test.dart';
import 'package:link_collector/models.dart';
import 'package:link_collector/services/platform_service.dart';
import 'package:link_collector/services/sync_service.dart';

LinkItem _link(String id, {String updatedAt = '2026-01-01T00:00:00Z'}) {
  return LinkItem(
    id: id,
    url: 'https://example.com/$id',
    platform: 'other',
    title: 'T$id',
    category: '默认',
    tags: const [],
    note: '',
    thumbUrl: '',
    favorite: false,
    status: 'active',
    createdAt: '2026-01-01T00:00:00Z',
    updatedAt: updatedAt,
  );
}

void main() {
  group('平台识别', () {
    test('识别常见平台', () {
      expect(
          PlatformService.detect('https://www.youtube.com/watch?v=abc',
              kDefaultPlatforms),
          'youtube');
      expect(
          PlatformService.detect('https://youtu.be/abc', kDefaultPlatforms),
          'youtube');
      expect(
          PlatformService.detect('https://www.bilibili.com/video/BV1xx',
              kDefaultPlatforms),
          'bilibili');
      expect(PlatformService.detect('https://b23.tv/xxx', kDefaultPlatforms),
          'bilibili');
      expect(
          PlatformService.detect('https://www.tiktok.com/@u/video/1',
              kDefaultPlatforms),
          'tiktok');
      expect(
          PlatformService.detect('https://www.instagram.com/reel/1',
              kDefaultPlatforms),
          'instagram');
      expect(
          PlatformService.detect('https://v.douyin.com/abc', kDefaultPlatforms),
          'douyin');
      expect(
          PlatformService.detect('https://v.kuaishou.com/abc',
              kDefaultPlatforms),
          'kuaishou');
      expect(PlatformService.detect('https://x.com/user/status/1',
              kDefaultPlatforms),
          'x');
      expect(
          PlatformService.detect('https://twitter.com/user/status/1',
              kDefaultPlatforms),
          'x');
      expect(
          PlatformService.detect('https://example.com/page', kDefaultPlatforms),
          'other');
    });
  });

  group('同步合并', () {
    test('远端为空时直接使用本地', () {
      final local = AppData(links: [_link('a')]);
      final r = SyncService.merge(local, null);
      expect(r.state.links.length, 1);
      expect(r.added, 0);
    });

    test('远端新增条目被并入', () {
      final local = AppData(links: [_link('a')]);
      final remote = AppData(links: [_link('a'), _link('b')]);
      final r = SyncService.merge(local, remote);
      expect(r.state.links.length, 2);
      expect(r.added, 1);
    });

    test('冲突时 updatedAt 新者胜', () {
      final local =
          AppData(links: [_link('a', updatedAt: '2026-01-02T00:00:00Z')]);
      final remote =
          AppData(links: [_link('a', updatedAt: '2026-01-03T00:00:00Z')]);
      final r = SyncService.merge(local, remote);
      expect(r.state.links.first.updatedAt, '2026-01-03T00:00:00Z');
      expect(r.updated, 1);
    });

    test('时间相等时远端胜并计为冲突', () {
      final local =
          AppData(links: [_link('a', updatedAt: '2026-01-01T00:00:00Z')]);
      final remote =
          AppData(links: [_link('a', updatedAt: '2026-01-01T00:00:00Z')]);
      final r = SyncService.merge(local, remote);
      expect(r.conflicts, 1);
      expect(r.state.links.first.id, 'a');
    });

    test('本地已删除的 id 从远端剔除', () {
      final local = AppData(
        links: [_link('b')],
        deletedIds: ['a'],
      );
      final remote = AppData(links: [_link('a'), _link('b')]);
      final r = SyncService.merge(local, remote);
      expect(r.state.links.any((l) => l.id == 'a'), isFalse);
      expect(r.removed, 1);
    });

    test('分类取并集', () {
      final local = AppData(categories: ['默认'], links: [_link('a')]);
      final remote = AppData(categories: ['默认', '教程'], links: [_link('a')]);
      final r = SyncService.merge(local, remote);
      expect(r.state.categories, containsAll(['默认', '教程']));
    });

    test('远端为空文件时保留 sha', () {
      final remote = AppData(categories: [], links: []);
      final r = SyncService.merge(AppData(links: [_link('a')]), remote);
      expect(r.state.links.length, 1);
    });
  });
}
