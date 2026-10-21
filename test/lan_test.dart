import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:link_collector/models.dart';
import 'package:link_collector/services/lan_service.dart';
import 'package:link_collector/services/sync_service.dart';

LinkItem _link(String id, String title, String updatedAt) => LinkItem(
      id: id,
      url: 'https://example.com/$id',
      platform: 'other',
      title: title,
      category: '默认',
      tags: const [],
      note: '',
      thumbUrl: '',
      favorite: false,
      status: 'active',
      createdAt: '2026-01-01T00:00:00.000Z',
      updatedAt: updatedAt,
    );

void main() {
  group('局域网同步服务', () {
    test('健康检查与空数据拉取', () async {
      AppData host = AppData();
      final server = LanServer(
        port: 18731,
        token: '',
        getData: () => host,
        mergeAndSave: (remote) async {
          final m = SyncService.merge(host, remote);
          host = m.state;
          return host;
        },
      );
      await server.start();
      try {
        final info = await LanClient.health('http://127.0.0.1:18731');
        expect(info, contains('已连接'));
        final fetched = await LanClient.fetch('http://127.0.0.1:18731');
        expect(fetched.links, isEmpty);
      } finally {
        await server.stop();
      }
    });

    test('推送后按 updatedAt 合并，双向数据一致', () async {
      AppData host = AppData(
          categories: ['默认'],
          links: [_link('a', '主机链接', '2026-02-01T00:00:00.000Z')]);
      final server = LanServer(
        port: 18732,
        token: 'secret',
        getData: () => host,
        mergeAndSave: (remote) async {
          final m = SyncService.merge(host, remote);
          host = m.state;
          return host;
        },
      );
      await server.start();
      try {
        final client = AppData(
            categories: ['默认', '教程'],
            links: [_link('b', '客户端链接', '2026-03-01T00:00:00.000Z')]);
        // 错误令牌应被拒绝
        await expectLater(
            LanClient.push('http://127.0.0.1:18732', client, token: 'wrong'),
            throwsException);
        // 正确令牌推送：主机合并后返回
        final merged = await LanClient.push('http://127.0.0.1:18732', client,
            token: 'secret');
        expect(merged.links.length, 2);
        expect(merged.categories, containsAll(['默认', '教程']));
        // 主机侧也应已合并（含客户端链接）
        expect(host.links.length, 2);
        // 客户端数据也应与返回一致
        expect(merged.links.map((l) => l.id).toSet(),
            {'a', 'b'});
      } finally {
        await server.stop();
      }
    });

    test('同 id 冲突时 updatedAt 新者胜', () async {
      AppData host = AppData(
          links: [_link('x', '旧标题', '2026-01-01T00:00:00.000Z')]);
      final server = LanServer(
        port: 18733,
        token: '',
        getData: () => host,
        mergeAndSave: (remote) async {
          final m = SyncService.merge(host, remote);
          host = m.state;
          return host;
        },
      );
      await server.start();
      try {
        final client = AppData(
            links: [_link('x', '新标题', '2026-05-01T00:00:00.000Z')]);
        final merged = await LanClient.push('http://127.0.0.1:18733', client);
        expect(merged.links.single.title, '新标题');
        expect(host.links.single.title, '新标题');
      } finally {
        await server.stop();
      }
    });

    test('数据可序列化往返（与 GitHub links.json 同格式）', () {
      final data = AppData(
          categories: ['默认', '教程'],
          links: [_link('a', '标题', '2026-01-01T00:00:00.000Z')]);
      final json = data.encode();
      final decoded = AppData.fromJson(
          jsonDecode(json) as Map<String, dynamic>);
      expect(decoded.categories, ['默认', '教程']);
      expect(decoded.links.single.title, '标题');
    });
  });
}
