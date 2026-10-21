import 'dart:io';

import 'package:link_collector/models.dart';
import 'package:link_collector/services/lan_service.dart';
import 'package:link_collector/services/sync_service.dart';

/// 独立运行的局域网同步服务（用于端到端验证）。
/// 用法：dart run bin/lan_server_standalone.dart [port] [token]
Future<void> main(List<String> args) async {
  final port = int.tryParse(args.isNotEmpty ? args[0] : '8731') ?? 8731;
  final token = args.length > 1 ? args[1] : '';
  AppData data = AppData(categories: ['默认'], links: [
    LinkItem(
      id: 'host-1',
      url: 'https://www.bilibili.com/video/BV1host001',
      platform: 'bilibili',
      title: '主机已有链接',
      category: '默认',
      tags: const [],
      note: '由 Flutter 局域网服务预置',
      thumbUrl: '',
      favorite: false,
      status: 'active',
      createdAt: '2026-01-01T00:00:00.000Z',
      updatedAt: '2026-01-01T00:00:00.000Z',
    ),
  ]);
  final server = LanServer(
    port: port,
    token: token,
    getData: () => data,
    mergeAndSave: (remote) async {
      final m = SyncService.merge(data, remote);
      data = m.state;
      return data;
    },
  );
  final addr = await server.start();
  stdout.writeln('LAN_SERVER_READY $addr links=${data.links.length}');
}
