import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models.dart';
import '../services/github_service.dart';
import '../services/lan_service.dart';
import '../services/storage_service.dart';
import '../services/sync_service.dart';

/// 全局状态：数据、设置、同步状态。UI 通过 ListenableBuilder 监听。
class AppState extends ChangeNotifier {
  final StorageService storage = StorageService();

  AppData data = AppData();
  GithubSettings settings = GithubSettings();

  bool syncing = false;
  bool? lastSyncOk;
  String? lastSyncAt;
  String syncLog = '';
  String? lastError;

  // 局域网同步状态
  LanServer? lanServer;
  String lanAddress = '';
  String lanStatus = '未开启';

  /// 启动时加载本地数据与设置。
  Future<void> load() async {
    data = await storage.loadData();
    settings = await storage.loadSettings();
    if (data.categories.isEmpty) data.categories = ['默认'];
    if (settings.lanServerEnabled) {
      await startLanServer();
    } else {
      lanStatus = '未开启';
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    await storage.saveData(data);
    await storage.saveSettings(settings);
  }

  // ---- 增删改查 ----

  void addLink(LinkItem link) {
    data.links.add(link);
    if (!data.categories.contains(link.category)) {
      data.categories.add(link.category);
    }
    _persist();
    notifyListeners();
  }

  void updateLink(LinkItem updated) {
    final i = data.links.indexWhere((l) => l.id == updated.id);
    if (i >= 0) data.links[i] = updated;
    if (!data.categories.contains(updated.category)) {
      data.categories.add(updated.category);
    }
    _persist();
    notifyListeners();
  }

  void deleteLink(String id) {
    data.deletedIds.add(id);
    data.links.removeWhere((l) => l.id == id);
    _persist();
    notifyListeners();
  }

  void toggleFavorite(String id) {
    final l = _find(id);
    if (l != null) {
      l.favorite = !l.favorite;
      l.updatedAt = DateTime.now().toUtc().toIso8601String();
      _persist();
      notifyListeners();
    }
  }

  void toggleArchive(String id) {
    final l = _find(id);
    if (l != null) {
      l.status = l.archived ? 'active' : 'archived';
      l.updatedAt = DateTime.now().toUtc().toIso8601String();
      _persist();
      notifyListeners();
    }
  }

  void ensureCategory(String name) {
    if (name.isNotEmpty && !data.categories.contains(name)) {
      data.categories.add(name);
      _persist();
      notifyListeners();
    }
  }

  // ---- 自定义平台管理 ----

  /// 添加自定义平台。
  void addPlatform(PlatformDef p) {
    data.platforms.add(p);
    _persist();
    notifyListeners();
  }

  /// 更新平台定义（内置平台可改名称/识别规则/图标，不可删除）。
  void updatePlatform(PlatformDef p) {
    final i = data.platforms.indexWhere((x) => x.key == p.key);
    if (i >= 0) data.platforms[i] = p;
    _persist();
    notifyListeners();
  }

  /// 删除自定义平台。
  void removePlatform(String key) {
    data.platforms.removeWhere((p) => p.key == key && !p.builtin);
    _persist();
    notifyListeners();
  }

  LinkItem? _find(String id) {
    for (final l in data.links) {
      if (l.id == id) return l;
    }
    return null;
  }

  // ---- 局域网同步 ----

  /// 开启本机局域网同步服务（本机作为主机，同网络设备可直连）。
  Future<String> startLanServer() async {
    try {
      // 绑定到所有网卡（局域网可访问）时必须有令牌；为空则自动生成随机令牌并持久化。
      final bind = settings.lanBindAddress;
      var token = settings.lanToken;
      final bindsAll = bind == '0.0.0.0' || bind.isEmpty;
      if (bindsAll && token.isEmpty) {
        token = _randomToken(16);
        settings.lanToken = token;
        await storage.saveSettings(settings);
      }
      final server = LanServer(
        port: settings.lanPort,
        token: token,
        bindAddress: bind,
        getData: () => data,
        mergeAndSave: _mergeRemote,
      );
      lanAddress = await server.start();
      lanServer = server;
      lanStatus = '运行中 · $lanAddress';
      notifyListeners();
      return lanAddress;
    } catch (e) {
      lanServer = null;
      lanStatus = '启动失败：$e';
      notifyListeners();
      return lanStatus;
    }
  }

  /// 关闭本机局域网同步服务。
  Future<void> stopLanServer() async {
    await lanServer?.stop();
    lanServer = null;
    lanAddress = '';
    lanStatus = '已停止';
    notifyListeners();
  }

  /// 主机侧：合并对端推送的数据并持久化。
  Future<AppData> _mergeRemote(AppData remote) async {
    final merged = SyncService.merge(data, remote);
    data = merged.state;
    await _persist();
    notifyListeners();
    return data;
  }

  /// 局域网同步：连接对端主机，推送本机数据，由主机合并后取回结果。
  /// 一次请求完成双向合并（合并规则与 GitHub 同步一致：updatedAt 新者胜）。
  Future<void> lanSyncNow() async {
    if (!settings.lanPeerConfigured) {
      lastError = '请先在设置中配置局域网对端地址';
      notifyListeners();
      return;
    }
    syncing = true;
    lastError = null;
    notifyListeners();
    try {
      final merged = await LanClient.push(
          _normalizeBase(settings.lanPeerUrl), data,
          token: settings.lanPeerToken);
      data = merged;
      await _persist();
      lastSyncOk = true;
      lastSyncAt = DateTime.now().toIso8601String();
      syncLog = '局域网同步成功 ${_fmtTime(lastSyncAt)}\n'
          '共 ${data.links.length} 条链接 · 分类 ${data.categories.length} 个';
    } catch (e) {
      lastSyncOk = false;
      lastSyncAt = DateTime.now().toIso8601String();
      syncLog = '局域网同步失败 ${_fmtTime(lastSyncAt)}\n$e';
      lastError = '局域网同步失败：$e';
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  /// 测试局域网对端连接。
  Future<String> testLanPeer() async {
    return LanClient.health(_normalizeBase(settings.lanPeerUrl),
        token: settings.lanPeerToken);
  }

  String _randomToken(int len) {
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final r = Random.secure();
    return List.generate(len, (_) => chars[r.nextInt(chars.length)]).join();
  }

  String _normalizeBase(String url) {
    var u = url.trim();
    if (u.isEmpty) return u;
    if (!u.startsWith('http://') && !u.startsWith('https://')) {
      u = 'http://$u';
    }
    return u.replaceAll(RegExp(r'/+$'), '');
  }

  /// 同步入口：配置了局域网对端时走局域网直连同步，否则走 GitHub。
  Future<void> syncNow() async {
    if (settings.lanPeerConfigured) {
      await lanSyncNow();
      return;
    }
    if (!settings.configured) {
      lastError = '请先在设置中配置 GitHub（所有者、仓库名、令牌）或局域网对端地址';
      notifyListeners();
      return;
    }
    syncing = true;
    lastError = null;
    notifyListeners();
    try {
      final gh = GithubService(settings);
      final remote = await gh.fetchFile();
      final merged = SyncService.merge(data, remote.data,
          remoteSha: remote.sha);
      data = merged.state;
      await gh.pushFile(merged.state, merged.sha);
      lastSyncOk = true;
      lastSyncAt = DateTime.now().toIso8601String();
      syncLog = '同步成功 ${_fmtTime(lastSyncAt)}\n'
          '新增 ${merged.added} · 更新 ${merged.updated} · '
          '远端删除生效 ${merged.removed}'
          '${merged.conflicts > 0 ? ' · 冲突已按最新时间保留 ${merged.conflicts}' : ''}';
      await _persist();
    } catch (e) {
      lastSyncOk = false;
      lastSyncAt = DateTime.now().toIso8601String();
      syncLog = '同步失败 ${_fmtTime(lastSyncAt)}\n$e';
      lastError = '同步失败：$e';
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  Future<String> testConnection() async {
    final gh = GithubService(settings);
    return gh.testConnection();
  }

  Future<void> saveSettings() async {
    await storage.saveSettings(settings);
    notifyListeners();
  }

  Future<String> exportBackup() => storage.exportBackup(data);

  String _fmtTime(String? iso) {
    if (iso == null) return '—';
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.month)}/${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  String syncStatusText() {
    if (!settings.configured) return '未配置同步';
    if (syncing) return '同步中…';
    if (lastSyncOk == false) return '上次同步失败 · ${_fmtTime(lastSyncAt)}';
    if (lastSyncOk == true) return '已同步 · ${_fmtTime(lastSyncAt)}';
    return '已配置，待同步';
  }
}
