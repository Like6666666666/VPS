import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../services/platform_service.dart';
import '../services/update_service.dart';
import '../state/app_state.dart';

/// 设置页：GitHub 同步配置、测试、备份导出。
class SettingsPage extends StatefulWidget {
  final AppState state;
  const SettingsPage({super.key, required this.state});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _owner;
  late final TextEditingController _repo;
  late final TextEditingController _branch;
  late final TextEditingController _path;
  late final TextEditingController _pat;
  late final TextEditingController _lanPort;
  late final TextEditingController _lanToken;
  late final TextEditingController _lanPeerUrl;
  late final TextEditingController _lanPeerToken;

  late bool _lanServerEnabled;
  late bool _lanPeerEnabled;
  late bool _updateCheckEnabled;

  bool _testing = false;
  String? _result;
  bool _resultOk = false;
  bool _testingLan = false;
  String? _lanResult;
  bool _lanResultOk = false;

  bool _checkingUpdate = false;
  String? _updateResult;
  bool _updateResultOk = false;

  @override
  void initState() {
    super.initState();
    final s = widget.state.settings;
    _owner = TextEditingController(text: s.owner);
    _repo = TextEditingController(text: s.repo);
    _branch = TextEditingController(text: s.branch);
    _path = TextEditingController(text: s.filePath);
    _pat = TextEditingController(text: s.pat);
    _lanPort = TextEditingController(text: s.lanPort.toString());
    _lanToken = TextEditingController(text: s.lanToken);
    _lanPeerUrl = TextEditingController(text: s.lanPeerUrl);
    _lanPeerToken = TextEditingController(text: s.lanPeerToken);
    _lanServerEnabled = s.lanServerEnabled;
    _lanPeerEnabled = s.lanPeerEnabled;
    _updateCheckEnabled = s.updateCheckEnabled;
  }

  @override
  void dispose() {
    _owner.dispose();
    _repo.dispose();
    _branch.dispose();
    _path.dispose();
    _pat.dispose();
    _lanPort.dispose();
    _lanToken.dispose();
    _lanPeerUrl.dispose();
    _lanPeerToken.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = widget.state.settings;
    s.owner = _owner.text.trim();
    s.repo = _repo.text.trim();
    s.branch = _branch.text.trim().isEmpty ? 'main' : _branch.text.trim();
    s.filePath = _path.text.trim().isEmpty ? 'links.json' : _path.text.trim();
    s.pat = _pat.text.trim();
    s.lanServerEnabled = _lanServerEnabled;
    s.lanPort = int.tryParse(_lanPort.text.trim()) ?? 8731;
    s.lanToken = _lanToken.text.trim();
    s.lanPeerEnabled = _lanPeerEnabled;
    s.lanPeerUrl = _lanPeerUrl.text.trim();
    s.lanPeerToken = _lanPeerToken.text.trim();
    s.updateCheckEnabled = _updateCheckEnabled;
    if (!s.configured && !s.lanServerEnabled && !s.lanPeerConfigured) {
      setState(() {
        _result = '请至少配置一项：GitHub 同步，或局域网服务/对端地址';
        _resultOk = false;
      });
      return;
    }
    await widget.state.saveSettings();
    // 按开关状态启停本机局域网服务
    if (s.lanServerEnabled && widget.state.lanServer == null) {
      await widget.state.startLanServer();
    } else if (!s.lanServerEnabled && widget.state.lanServer != null) {
      await widget.state.stopLanServer();
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _test() async {
    final s = widget.state.settings;
    s.owner = _owner.text.trim();
    s.repo = _repo.text.trim();
    s.branch = _branch.text.trim().isEmpty ? 'main' : _branch.text.trim();
    s.filePath = _path.text.trim().isEmpty ? 'links.json' : _path.text.trim();
    s.pat = _pat.text.trim();
    if (!s.configured) {
      setState(() {
        _result = '请先填写所有者、仓库名与令牌';
        _resultOk = false;
      });
      return;
    }
    setState(() {
      _testing = true;
      _result = null;
    });
    try {
      final info = await widget.state.testConnection();
      setState(() {
        _result = '连接成功：$info';
        _resultOk = true;
      });
    } catch (e) {
      setState(() {
        _result = '连接失败：$e';
        _resultOk = false;
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _testLanPeer() async {
    widget.state.settings.lanPeerUrl = _lanPeerUrl.text.trim();
    widget.state.settings.lanPeerToken = _lanPeerToken.text.trim();
    if (widget.state.settings.lanPeerUrl.isEmpty) {
      setState(() {
        _lanResult = '请先填写对端地址（如 http://192.168.1.5:8731）';
        _lanResultOk = false;
      });
      return;
    }
    setState(() {
      _testingLan = true;
      _lanResult = null;
    });
    try {
      final info = await widget.state.testLanPeer();
      setState(() {
        _lanResult = '测试成功：$info';
        _lanResultOk = true;
      });
    } catch (e) {
      setState(() {
        _lanResult = '测试失败：$e（请确认对端已开启局域网服务、且两台设备在同一网络）';
        _lanResultOk = false;
      });
    } finally {
      if (mounted) setState(() => _testingLan = false);
    }
  }

  Future<void> _export() async {
    try {
      final path = await widget.state.exportBackup();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('已导出备份：$path')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('导出失败：$e')));
      }
    }
  }

  /// 手动检查版本更新。
  Future<void> _checkUpdateNow() async {
    setState(() {
      _checkingUpdate = true;
      _updateResult = null;
    });
    final info = await UpdateService.check();
    if (!mounted) return;
    setState(() {
      _checkingUpdate = false;
      if (info == null) {
        _updateResult = '检查失败：无法连接 GitHub（请检查网络后重试）';
        _updateResultOk = false;
      } else if (info.available) {
        _updateResult =
            '发现新版本 v${info.version}（当前 v${UpdateService.currentVersion}）';
        _updateResultOk = true;
      } else {
        _updateResult = '已是最新版本 v${UpdateService.currentVersion}';
        _updateResultOk = true;
      }
    });
    if (info != null && info.available) {
      _showUpdateGo(info);
    }
  }

  void _showUpdateGo(UpdateInfo info) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('发现新版本'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('最新版本：v${info.version}'),
              if (info.notes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    info.notes.length > 300
                        ? '${info.notes.substring(0, 300)}…'
                        : info.notes,
                    style: const TextStyle(fontSize: 12.5, height: 1.5),
                  ),
                ),
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text('更新只替换程序本体，本机收集的链接与设置会保留，不会清空。',
                    style: TextStyle(fontSize: 12, color: Color(0xFF2F7A46))),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(info.url,
                    style:
                        const TextStyle(fontSize: 10.5, color: Color(0x8A1D1D1F))),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('以后再说')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              launchUrl(Uri.parse(info.url),
                  mode: LaunchMode.externalApplication);
            },
            child: const Text('下载更新'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('GitHub 同步设置')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFBF1E0),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFEAD9B4)),
            ),
            child: const Text(
              '安全提示：令牌（PAT）保存在本机应用存储中，请使用只授权这一个仓库的 '
              'fine-grained PAT（Contents: Read and write）。请勿把令牌提交到任何代码仓库。',
              style: TextStyle(fontSize: 13, color: Color(0xFF7A5416)),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _owner,
            decoration: const InputDecoration(
              labelText: '仓库所有者（用户名/组织）',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _repo,
            decoration: const InputDecoration(
              labelText: '仓库名',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _branch,
            decoration: const InputDecoration(
              labelText: '分支',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _path,
            decoration: const InputDecoration(
              labelText: '数据文件路径',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pat,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Personal Access Token',
              hintText: 'github_pat_…',
              border: OutlineInputBorder(),
            ),
          ),
          if (_result != null) ...[
            const SizedBox(height: 12),
            Text(
              _result!,
              style: TextStyle(
                fontSize: 13,
                color: _resultOk ? const Color(0xFF2E7D32) : Colors.redAccent,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              OutlinedButton(
                onPressed: _testing ? null : _test,
                child: _testing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('测试连接'),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: _export,
                child: const Text('导出备份'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _save,
            child: const Text('保存设置'),
          ),
          const SizedBox(height: 28),
          const Divider(),
          const SizedBox(height: 8),
          Text('局域网同步（同一网络设备直连）',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary)),
          const SizedBox(height: 6),
          Text(
            '两台设备连同一个 Wi-Fi/路由器时，可绕开 GitHub 直接互相同步。'
            '开启本机服务后，其他设备填写这里的地址即可连接；也可填写对端地址主动同步。',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('开启本机局域网服务（作为主机）'),
            subtitle: const Text('同网络设备通过下方地址访问本机数据'),
            value: _lanServerEnabled,
            onChanged: (v) => setState(() => _lanServerEnabled = v),
          ),
          if (_lanServerEnabled) ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _lanPort,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '服务端口',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _lanToken,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: '局域网访问令牌（可选，留空则不校验）',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ListenableBuilder(
              listenable: widget.state,
              builder: (context, _) => Text(
                '服务状态：${widget.state.lanStatus}',
                style: TextStyle(
                    fontSize: 12,
                    color: widget.state.lanServer != null
                        ? const Color(0xFF2E7D32)
                        : Colors.grey.shade600),
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _lanPeerUrl,
            decoration: const InputDecoration(
              labelText: '对端地址（http://IP:端口）',
              hintText: '如 http://192.168.1.5:8731',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _lanPeerToken,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: '对端令牌（若对端设置了令牌）',
              border: OutlineInputBorder(),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('启用对端同步'),
            subtitle: const Text('开启后，首页「同步」按钮优先走局域网对端，其次 GitHub'),
            value: _lanPeerEnabled,
            onChanged: (v) => setState(() => _lanPeerEnabled = v),
          ),
          if (_lanResult != null) ...[
            const SizedBox(height: 4),
            Text(
              _lanResult!,
              style: TextStyle(
                fontSize: 13,
                color: _lanResultOk ? const Color(0xFF2E7D32) : Colors.redAccent,
              ),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _testingLan ? null : _testLanPeer,
            child: _testingLan
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('测试对端连接'),
          ),
          const SizedBox(height: 24),
          ListenableBuilder(
            listenable: widget.state,
            builder: (context, _) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  widget.state.syncLog.isEmpty
                      ? '尚未同步过。同步会把本机数据合并后写入仓库中的 '
                          '${widget.state.settings.filePath} 文件。'
                      : widget.state.syncLog,
                  style: const TextStyle(fontSize: 12),
                ),
              );
            },
          ),
          const SizedBox(height: 28),
          const Divider(),
          const SizedBox(height: 8),
          Text('视频平台管理',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary)),
          const SizedBox(height: 6),
          Text(
            '自定义要识别的视频平台：填写平台名称、URL 识别域名（支持正则）与图标 URL。'
            '已定义平台可随时修改；内置平台不可删除。',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: widget.state,
            builder: (context, _) {
              final platforms = widget.state.data.platforms;
              return Column(
                children: [
                  for (final p in platforms)
                    _PlatformTile(
                        state: widget.state,
                        def: p,
                        onEdit: () => _showPlatformDialog(context, existing: p),
                        onDelete: () {
                          widget.state.removePlatform(p.key);
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('已删除平台「${p.name}」')));
                        }),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _showPlatformDialog(context),
                      icon: const Icon(Icons.add),
                      label: const Text('添加平台'),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 28),
          const Divider(),
          const SizedBox(height: 8),
          Text('版本与更新',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary)),
          const SizedBox(height: 6),
          Text(
            '当前版本 v${UpdateService.currentVersion}。应用启动时自动检查 '
            'GitHub Releases 是否有新版本；也可手动检查。',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('启动时自动检查更新'),
            value: _updateCheckEnabled,
            onChanged: (v) => setState(() => _updateCheckEnabled = v),
          ),
          if (_updateResult != null) ...[
            const SizedBox(height: 4),
            Text(
              _updateResult!,
              style: TextStyle(
                fontSize: 13,
                color: _updateResultOk
                    ? const Color(0xFF2E7D32)
                    : Colors.redAccent,
              ),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _checkingUpdate ? null : _checkUpdateNow,
            icon: _checkingUpdate
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.system_update_alt, size: 20),
            label: const Text('检查更新'),
          ),
          ],
          ),
        ),
      ),
    );
  }

  /// 平台编辑/新增弹窗。
  Future<void> _showPlatformDialog(BuildContext context,
      {PlatformDef? existing}) async {
    final nameCtrl =
        TextEditingController(text: existing?.name ?? '');
    final patternCtrl =
        TextEditingController(text: existing?.pattern ?? '');
    final iconCtrl =
        TextEditingController(text: existing?.iconUrl ?? '');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? '添加平台' : '编辑平台'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                  labelText: '平台名称', hintText: '如：我的视频站'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: patternCtrl,
              decoration: const InputDecoration(
                  labelText: 'URL 识别域名（正则）',
                  hintText: '如：myvideo.com'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: iconCtrl,
              decoration: const InputDecoration(
                  labelText: '图标 URL（可留空）',
                  hintText: 'https://…/icon.png'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消')),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              final pattern = patternCtrl.text.trim();
              if (name.isEmpty || pattern.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
                    content: Text('平台名称与识别域名不能为空')));
                return;
              }
              if (existing == null) {
                widget.state.addPlatform(PlatformDef(
                  key: 'custom-${DateTime.now().microsecondsSinceEpoch}',
                  name: name,
                  pattern: pattern,
                  iconUrl: iconCtrl.text.trim(),
                ));
              } else {
                widget.state.updatePlatform(PlatformDef(
                  key: existing.key,
                  name: name,
                  pattern: pattern,
                  iconUrl: iconCtrl.text.trim(),
                  builtin: existing.builtin,
                ));
              }
              Navigator.pop(ctx);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }
}

/// 平台列表项：图标预览 + 名称 + 识别域名 + 编辑/删除。
class _PlatformTile extends StatelessWidget {
  final AppState state;
  final PlatformDef def;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _PlatformTile({
    required this.state,
    required this.def,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: Colors.grey.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        leading: _IconPreview(def: def),
        title: Text(def.name,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          '识别：${def.pattern}${def.builtin ? ' · 内置' : ''}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: '编辑',
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: onEdit,
            ),
            if (def.builtin)
              const Icon(Icons.lock_outline,
                  size: 16, color: Color(0x8A000000))
            else
              IconButton(
                tooltip: '删除',
                icon: const Icon(Icons.delete_outline,
                    size: 20, color: Colors.redAccent),
                onPressed: onDelete,
              ),
          ],
        ),
      ),
    );
  }
}

/// 平台图标预览（优先网络图标 URL，其次内置 SVG 资产，最后文字徽章）。
class _IconPreview extends StatelessWidget {
  final PlatformDef def;
  const _IconPreview({required this.def});

  @override
  Widget build(BuildContext context) {
    const size = 30.0;
    if (def.iconUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          def.iconUrl,
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => _fallback(size),
        ),
      );
    }
    final asset = PlatformService.assetIcon(def.key);
    if (asset != null) {
      return SvgPicture.asset(asset, width: size, height: size);
    }
    return _fallback(size);
  }

  Widget _fallback(double size) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFF1D1D1F),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        def.name.isNotEmpty ? def.name.characters.first : '链',
        style: const TextStyle(
            fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
      ),
    );
  }
}
