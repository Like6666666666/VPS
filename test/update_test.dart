import 'package:flutter_test/flutter_test.dart';
import 'package:link_collector/models.dart';
import 'package:link_collector/services/update_service.dart';

void main() {
  group('UpdateService 版本比较', () {
    test('新版本号大于当前版本返回 true', () {
      expect(UpdateService.isNewerVersion('0.6.0', '0.5.0'), isTrue);
      expect(UpdateService.isNewerVersion('1.0.0', '0.9.9'), isTrue);
      expect(UpdateService.isNewerVersion('0.6.1', '0.6.0'), isTrue);
      expect(UpdateService.isNewerVersion('1.2.0', '1.1.10'), isTrue);
    });

    test('相同或更旧版本返回 false', () {
      expect(UpdateService.isNewerVersion('0.5.0', '0.6.0'), isFalse);
      expect(UpdateService.isNewerVersion('0.6.0', '0.6.0'), isFalse);
      expect(UpdateService.isNewerVersion('0.6.0', '1.0.0'), isFalse);
    });

    test('带 v 前缀或非纯数字段可解析', () {
      expect(UpdateService.isNewerVersion('v0.6.0', '0.5.0'), isTrue);
      expect(UpdateService.isNewerVersion('0.6.0', '0.5.0+1'), isTrue);
    });

    test('非法版本号返回 false', () {
      expect(UpdateService.isNewerVersion('abc', '0.6.0'), isFalse);
      expect(UpdateService.isNewerVersion('', '0.6.0'), isFalse);
      expect(UpdateService.isNewerVersion('0.6.0', ''), isFalse);
    });

    test('当前版本常量与 pubspec 一致为 0.7.0', () {
      expect(UpdateService.currentVersion, '0.7.0');
    });
  });

  group('内容类型扩展（电影/电视剧/纪录片/音乐）', () {
    test('kVideoTypes 包含新增类型', () {
      expect(kVideoTypes, contains('电影'));
      expect(kVideoTypes, contains('电视剧'));
      expect(kVideoTypes, contains('纪录片'));
      expect(kVideoTypes, contains('音乐'));
    });

    test('LinkItem 可保存新的 videoType', () {
      final item = LinkItem(
        id: '1',
        url: 'https://example.com/movie',
        platform: 'other',
        title: '一部电影',
        category: '默认',
        tags: const [],
        note: '',
        thumbUrl: '',
        favorite: false,
        status: 'active',
        videoType: '电影',
        createdAt: '2026-01-01T00:00:00.000Z',
        updatedAt: '2026-01-01T00:00:00.000Z',
      );
      final restored = LinkItem.fromJson(item.toJson());
      expect(restored.videoType, '电影');
    });

    test('GithubSettings 新字段 updateCheckEnabled 默认开启且可序列化', () {
      final s = GithubSettings();
      expect(s.updateCheckEnabled, isTrue);
      final restored = GithubSettings.fromJson(s.toJson());
      expect(restored.updateCheckEnabled, isTrue);
      final off = GithubSettings.fromJson({'updateCheckEnabled': false});
      expect(off.updateCheckEnabled, isFalse);
    });
  });
}
