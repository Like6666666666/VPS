import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models.dart';

/// 本地存储：links.json（数据）+ settings.json（同步设置）。
/// 与 Web 版共享同一文件格式，可互相迁移。
class StorageService {
  Future<File> _dataFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/links.json');
  }

  Future<File> _settingsFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/settings.json');
  }

  Future<AppData> loadData() async {
    try {
      final f = await _dataFile();
      if (!await f.exists()) return AppData();
      final text = await f.readAsString();
      final j = jsonDecode(text);
      return AppData.fromJson(j as Map<String, dynamic>);
    } catch (_) {
      return AppData();
    }
  }

  Future<void> saveData(AppData data) async {
    final f = await _dataFile();
    await f.writeAsString(jsonEncode(data.toJson()));
  }

  Future<GithubSettings> loadSettings() async {
    try {
      final f = await _settingsFile();
      if (!await f.exists()) return GithubSettings();
      final j = jsonDecode(await f.readAsString());
      return GithubSettings.fromJson(j as Map<String, dynamic>);
    } catch (_) {
      return GithubSettings();
    }
  }

  Future<void> saveSettings(GithubSettings s) async {
    final f = await _settingsFile();
    await f.writeAsString(jsonEncode(s.toJson()));
  }

  /// 导出备份：backup-YYYY-MM-DD.json，返回文件路径。
  Future<String> exportBackup(AppData data) async {
    final dir = await getApplicationDocumentsDirectory();
    final now = DateTime.now().toIso8601String().substring(0, 10);
    final f = File('${dir.path}/backup-$now.json');
    await f.writeAsString(
        const JsonEncoder.withIndent('  ').convert(data.toJson()));
    return f.path;
  }
}
