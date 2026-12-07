import 'package:flutter/material.dart';

import '../crawl/crawl_controller.dart';
import '../crawl/crawl_models.dart';
import '../crawl/crawl_platforms.dart';
import '../models.dart';
import '../state/app_state.dart';

/// 视频爬取页：采集 / 清单 / 任务 / 设置 四个页签。
/// 移植自 StudyVault 视频采集能力，引擎为 yt-dlp（桌面端）。
class CrawlPage extends StatefulWidget {
  final AppState? appState;
  const CrawlPage({super.key, this.appState});

  @override
  State<CrawlPage> createState() => _CrawlPageState();
}

class _CrawlPageState extends State<CrawlPage> with SingleTickerProviderStateMixin {
  final CrawlController c = CrawlController();
  late final TabController _tab;

  final _urlCtrl = TextEditingController();
  final _watchUrl = TextEditingController();
  final _watchSubject = TextEditingController();
  final _watchNote = TextEditingController();
  final _proxyCtrl = TextEditingController();
  final _timeoutCtrl = TextEditingController();
  final _concurrencyCtrl = TextEditingController();
  final _webdavBase = TextEditingController();
  final _webdavUser = TextEditingController();
  final _webdavPass = TextEditingController();
  final _webdavRoot = TextEditingController();

  String _cookiesBrowser = '';
  String _proxyScope = 'smart';
  String _storageBackend = 'local';
  bool _autoUpload = false;

  ProbeInfo? _probe;
  String? _probeError;
  bool _probing = false;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 4, vsync: this);
    c.init().then((_) => _syncSettings());
  }

  void _syncSettings() {
    final s = c.settings;
    _proxyCtrl.text = s.proxy;
    _timeoutCtrl.text = '${s.timeoutSec}';
    _concurrencyCtrl.text = '${s.concurrency}';
    _webdavBase.text = s.webdavBaseUrl;
    _webdavUser.text = s.webdavUsername;
    _webdavPass.text = '';
    _webdavRoot.text = s.webdavRoot;
    setState(() {
      _cookiesBrowser = s.cookiesBrowser;
      _proxyScope = s.proxyScope;
      _storageBackend = s.storageBackend;
      _autoUpload = s.autoUpload;
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    _urlCtrl.dispose();
    _watchUrl.dispose();
    _watchSubject.dispose();
    _watchNote.dispose();
    _proxyCtrl.dispose();
    _timeoutCtrl.dispose();
    _concurrencyCtrl.dispose();
    _webdavBase.dispose();
    _webdavUser.dispose();
    _webdavPass.dispose();
    _webdavRoot.dispose();
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('视频爬取'),
        bottom: TabBar(
          controller: _tab,
          isScrollable: true,
          tabs: const [
            Tab(text: '采集'),
            Tab(text: '清单'),
            Tab(text: '任务'),
            Tab(text: '设置'),
          ],
        ),
      ),
      body: c.initialized
          ? TabBarView(controller: _tab, children: [
              _buildCollect(),
              _buildWatch(),
              _buildJobs(),
              _buildSettings(),
            ])
          : Center(
              child: c.initError != null
                  ? Text('初始化失败：${c.initError}', style: const TextStyle(color: Colors.redAccent))
                  : const Column(mainAxisSize: MainAxisSize.min, children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('正在初始化爬取引擎…'),
                    ]),
            ),
    );
  }

  Widget _card(Widget child) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x22000000)),
      ),
      child: child,
    );
  }

  // ---------------- 采集 ----------------
  Widget _buildCollect() {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final st = c.engineStatus;
        return ListView(
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(st.ready ? Icons.verified : Icons.error_outline,
                    color: st.ready ? Colors.green : Colors.orange),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    st.ready
                        ? '引擎就绪 ${st.version.isNotEmpty ? 'v${st.version}' : ''} · ffmpeg ${st.ffmpeg.isNotEmpty ? '有' : '无（高清合流受限）'}'
                        : '抓取引擎未就绪，可点右侧按钮自动下载 yt-dlp',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                if (!st.ready)
                  FilledButton.icon(
                    onPressed: c.engineBusy ? null : () => c.ensureEngine(),
                    icon: c.engineBusy
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.download, size: 16),
                    label: const Text('准备引擎'),
                  ),
              ]),
              if (c.engineError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(c.engineError!,
                      style: const TextStyle(fontSize: 12, color: Colors.redAccent)),
                ),
            ])),
            _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('粘贴视频链接', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              TextField(
                controller: _urlCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: '支持 YouTube / B站 / AcFun / 优酷 / 爱奇艺 / 腾讯 / 抖音(需cookies) 等',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Row(children: [
                OutlinedButton.icon(
                  onPressed: _probing ? null : _runProbe,
                  icon: _probing
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.search, size: 16),
                  label: const Text('探测'),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: _enqueue,
                  icon: const Icon(Icons.download, size: 16),
                  label: const Text('加入队列'),
                ),
              ]),
              if (_probeError != null) ...[
                const SizedBox(height: 10),
                Text(_probeError!, style: const TextStyle(color: Colors.redAccent, fontSize: 12.5)),
              ],
              if (_probe != null) _probeCard(_probe!),
            ])),
            _buildSupportCard(),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                '说明：视频号、快手、微视、好看、网易云音乐等平台解析器层面不支持，'
                '请在 App 内保存视频后导入；抖音/小红书/X/Instagram 等需在「设置」选择浏览器 cookies。',
                style: TextStyle(fontSize: 12, color: Color(0x991D1D1F)),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _probeCard(ProbeInfo p) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F8FF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(p.title.isEmpty ? p.webpageUrl : p.title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 4),
        Text('${p.uploader} · ${p.duration}s · ${p.extractor}',
            style: const TextStyle(fontSize: 12, color: Color(0x991D1D1F))),
        if (p.kind == 'playlist')
          Text('播放列表，共 ${p.count} 条（请逐条加入）', style: const TextStyle(fontSize: 12.5))
        else if (p.formats.isNotEmpty)
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final f in p.formats)
              Chip(label: Text(f.label, style: const TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact),
          ]),
      ]),
    );
  }

  Widget _buildSupportCard() {
    final cap = c.capability;
    if (cap == null) return const SizedBox.shrink();
    return _card(Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text('支持平台范围  ✅${cap.openCount} · 🔑${cap.cookiesCount} · ⛔${cap.closedCount}',
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
        children: [
          _platformGroup('✅ 直接可抓', cap.open, Colors.green),
          _platformGroup('🔑 需浏览器 cookies', cap.cookies, Colors.orange),
          _platformGroup('⛔ 暂不支持（可本地导入）', cap.closed, Colors.redAccent),
        ],
      ),
    ));
  }

  Widget _platformGroup(String title, List<CrawlPlatform> list, Color color) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color)),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final p in list)
              Tooltip(
                message: p.note,
                child: Chip(
                  label: Text(p.name, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                ),
              ),
          ]),
        ]),
      ),
    );
  }

  Future<void> _runProbe() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) return;
    setState(() {
      _probing = true;
      _probeError = null;
      _probe = null;
    });
    try {
      final p = await c.probe(url);
      if (mounted) setState(() => _probe = p);
    } catch (e) {
      if (mounted) setState(() => _probeError = '$e');
    } finally {
      if (mounted) setState(() => _probing = false);
    }
  }

  void _enqueue() {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) return;
    final r = c.enqueueUrl(url);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(r.ok ? '已加入下载队列' : '无法加入：${r.reason}'),
    ));
    if (r.ok) {
      _urlCtrl.clear();
      _tab.animateTo(2);
    }
  }

  // ---------------- 清单 ----------------
  Widget _buildWatch() {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final items = c.watch;
        return ListView(
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('加入下载清单（可备注主题，按顺序下载）',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              const SizedBox(height: 8),
              TextField(
                controller: _watchUrl,
                decoration: const InputDecoration(hintText: '视频链接', border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _watchSubject,
                    decoration: const InputDecoration(hintText: '主题（如 Kotlin 教程）', border: OutlineInputBorder(), isDense: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _watchNote,
                    decoration: const InputDecoration(hintText: '备注', border: OutlineInputBorder(), isDense: true),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                FilledButton.icon(
                  onPressed: _addWatch,
                  icon: const Icon(Icons.playlist_add, size: 16),
                  label: const Text('加入清单'),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: items.isEmpty ? null : _clearWatch,
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('清空'),
                ),
              ]),
            ])),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0071E3)),
                    onPressed: items.isEmpty ? null : _runAllWatch,
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: const Text('按顺序爬取'),
                  ),
                ),
              ]),
            ),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('清单为空，先在上方添加链接', style: TextStyle(color: Color(0x8A1D1D1F)))),
              ),
            for (var i = 0; i < items.length; i++) _watchTile(items[i], i),
          ],
        );
      },
    );
  }

  Widget _watchTile(WatchItem it, int index) {
    return _card(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Column(children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.keyboard_arrow_up, size: 20),
          onPressed: index == 0 ? null : () => c.watchMove(it.id, 'up'),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.keyboard_arrow_down, size: 20),
          onPressed: index == c.watch.length - 1 ? null : () => c.watchMove(it.id, 'down'),
        ),
      ]),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(it.subject.isNotEmpty ? it.subject : '未命名主题',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
            _statusChip(it.status),
          ]),
          const SizedBox(height: 2),
          Text(it.url, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: Color(0x8A1D1D1F))),
          if (it.note.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 2), child: Text('备注：${it.note}', style: const TextStyle(fontSize: 12))),
          Row(children: [
            TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: EdgeInsets.zero),
              onPressed: () => _editWatch(it),
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: const Text('编辑', style: TextStyle(fontSize: 12)),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: EdgeInsets.zero),
              onPressed: () => c.watchRemove(it.id),
              icon: const Icon(Icons.delete_outline, size: 15, color: Colors.redAccent),
              label: const Text('删除', style: TextStyle(fontSize: 12, color: Colors.redAccent)),
            ),
          ]),
        ]),
      ),
    ]));
  }

  Widget _statusChip(String status) {
    final map = {
      'idle': ('未爬', Colors.grey),
      'queued': ('排队中', Colors.blue),
      'skipped': ('已跳过', Colors.orange),
      'done': ('已完成', Colors.green),
      'failed': ('失败', Colors.redAccent),
    };
    final m = map[status] ?? ('未爬', Colors.grey);
    return Chip(
      label: Text(m.$1, style: const TextStyle(fontSize: 10.5)),
      visualDensity: VisualDensity.compact,
      backgroundColor: m.$2.withValues(alpha: 0.12),
      labelStyle: TextStyle(color: m.$2),
      side: BorderSide.none,
    );
  }

  void _addWatch() {
    final url = _watchUrl.text.trim();
    if (url.isEmpty) return;
    final r = c.watchAdd(url: url, subject: _watchSubject.text.trim(), note: _watchNote.text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r['ok'] == true ? '已加入清单' : '${r['reason']}')));
    if (r['ok'] == true) {
      _watchUrl.clear();
      _watchSubject.clear();
      _watchNote.clear();
    }
  }

  Future<void> _runAllWatch() async {
    final r = await c.watchRunAll();
    if (!mounted) return;
    final added = r['added'] as int? ?? 0;
    final skipped = (r['skipped'] as List?) ?? [];
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('已入队 $added 条${skipped.isNotEmpty ? '，跳过 ${skipped.length} 条' : ''}'),
    ));
    if (added > 0) _tab.animateTo(2);
  }

  Future<void> _clearWatch() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空清单？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('清空', style: TextStyle(color: Colors.redAccent))),
        ],
      ),
    );
    if (ok == true) c.watchClear();
  }

  Future<void> _editWatch(WatchItem it) async {
    final subject = TextEditingController(text: it.subject);
    final note = TextEditingController(text: it.note);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('编辑清单条目'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: subject, decoration: const InputDecoration(labelText: '主题')),
          const SizedBox(height: 8),
          TextField(controller: note, decoration: const InputDecoration(labelText: '备注')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              c.watchPatch(it.id, subject: subject.text, note: note.text);
              Navigator.pop(ctx);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  // ---------------- 任务 ----------------
  Widget _buildJobs() {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final jobs = c.jobs;
        final stats = c.queue.stats();
        return ListView(
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            _card(Row(children: [
              _stat('排队', stats['queued'] ?? 0, Colors.blue),
              _stat('运行', stats['running'] ?? 0, Colors.orange),
              _stat('完成', stats['done'] ?? 0, Colors.green),
              _stat('失败', stats['failed'] ?? 0, Colors.redAccent),
              _stat('取消', stats['canceled'] ?? 0, Colors.grey),
              const Spacer(),
              TextButton.icon(
                onPressed: jobs.any((j) => j.status == 'done' || j.status == 'failed' || j.status == 'canceled')
                    ? () => c.clearFinished()
                    : null,
                icon: const Icon(Icons.cleaning_services_outlined, size: 16),
                label: const Text('清除已结束'),
              ),
            ])),
            if (jobs.isEmpty)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: Text('暂无任务，去「采集」或「清单」添加链接', style: TextStyle(color: Color(0x8A1D1D1F)))),
              ),
            for (final j in jobs) _jobTile(j),
          ],
        );
      },
    );
  }

  Widget _stat(String label, int value, Color color) {
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: Column(children: [
        Text('$value', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color)),
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0x991D1D1F))),
      ]),
    );
  }

  Widget _jobTile(CrawlJob j) {
    final running = j.status == 'running';
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(j.title.isEmpty ? j.url : j.title,
            maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
        _jobStatusChip(j.status),
      ]),
      const SizedBox(height: 2),
      Text('${j.platform} · ${j.url}', maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: Color(0x8A1D1D1F))),
      if (running) ...[
        const SizedBox(height: 8),
        LinearProgressIndicator(value: j.progress / 100, minHeight: 6, borderRadius: BorderRadius.circular(4)),
        const SizedBox(height: 4),
        Text('${j.progress}% · ${crawlFormatSpeed(j.speed)} · 剩余 ${crawlFormatEta(j.eta)} · ${crawlFormatBytes(j.downloaded)}/${crawlFormatBytes(j.total)}',
            style: const TextStyle(fontSize: 11, color: Color(0x991D1D1F))),
      ],
      if (j.error.isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(j.error,
            style: const TextStyle(fontSize: 11.5, color: Colors.redAccent))),
      Wrap(spacing: 4, children: [
        if (j.status == 'queued' || running)
          TextButton.icon(onPressed: () => c.jobCancel(j.id), icon: const Icon(Icons.stop, size: 15), label: const Text('取消')),
        if (j.status == 'failed' || j.status == 'canceled')
          TextButton.icon(onPressed: () => c.jobRetry(j.id), icon: const Icon(Icons.refresh, size: 15), label: const Text('重试')),
        if (j.status == 'done')
          TextButton.icon(onPressed: () => c.openPath(j.archivedPath.isNotEmpty ? j.archivedPath : j.file),
              icon: const Icon(Icons.folder_open, size: 15), label: const Text('打开文件')),
        if (j.status == 'done' && widget.appState != null)
          TextButton.icon(onPressed: () => _saveToLinks(j), icon: const Icon(Icons.bookmark_add_outlined, size: 15), label: const Text('存入链接库')),
        TextButton.icon(onPressed: () => c.jobRemove(j.id), icon: const Icon(Icons.delete_outline, size: 15, color: Colors.redAccent), label: const Text('删除')),
      ]),
    ]));
  }

  Widget _jobStatusChip(String status) {
    final map = {
      'queued': ('排队中', Colors.blue),
      'running': ('下载中', Colors.orange),
      'done': ('已完成', Colors.green),
      'failed': ('失败', Colors.redAccent),
      'canceled': ('已取消', Colors.grey),
    };
    final m = map[status] ?? (status, Colors.grey);
    return Chip(
      label: Text(m.$1, style: const TextStyle(fontSize: 10.5)),
      visualDensity: VisualDensity.compact,
      backgroundColor: m.$2.withValues(alpha: 0.12),
      labelStyle: TextStyle(color: m.$2),
      side: BorderSide.none,
    );
  }

  void _saveToLinks(CrawlJob j) {
    final app = widget.appState;
    if (app == null) return;
    final item = LinkItem(
      id: 'crawl-${j.key}',
      url: j.url,
      platform: j.platform,
      title: j.title.isEmpty ? j.url : j.title,
      category: j.category.isNotEmpty ? j.category : '视频',
      tags: j.tags,
      note: j.note,
      thumbUrl: j.thumbnail,
      favorite: false,
      status: 'active',
      videoType: '',
      createdAt: j.createdAt,
      updatedAt: crawlNowIso(),
    );
    app.addLink(item);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已存入链接收集库')));
  }

  // ---------------- 设置 ----------------
  Widget _buildSettings() {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('浏览器 Cookies（登录态平台）', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _cookiesBrowser,
                decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                items: [
                  const DropdownMenuItem(value: '', child: Text('不启用 cookies')),
                  for (final b in kCrawlCookieBrowsers)
                    DropdownMenuItem(value: b, child: Text(b)),
                ],
                onChanged: (v) => setState(() => _cookiesBrowser = v ?? ''),
              ),
              const SizedBox(height: 6),
              const Text('选择前请先完全退出对应浏览器，否则 cookie 库被锁定。', style: TextStyle(fontSize: 11.5, color: Color(0x991D1D1F))),
            ])),
            _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('代理与下载', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              const SizedBox(height: 8),
              TextField(
                controller: _proxyCtrl,
                decoration: const InputDecoration(hintText: 'http://127.0.0.1:7897（留空不使用代理）', border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _proxyScope,
                decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                items: const [
                  DropdownMenuItem(value: 'smart', child: Text('智能分流（境外走代理，国内直连）')),
                  DropdownMenuItem(value: 'all', child: Text('全部走代理')),
                  DropdownMenuItem(value: 'off', child: Text('不走代理')),
                ],
                onChanged: (v) => setState(() => _proxyScope = v ?? 'smart'),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: TextField(controller: _timeoutCtrl, keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '单任务超时(秒)', border: OutlineInputBorder(), isDense: true))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: _concurrencyCtrl, keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '并发数(1-4)', border: OutlineInputBorder(), isDense: true))),
              ]),
            ])),
            _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('归档 / OpenList(WebDAV)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _storageBackend,
                decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                items: const [
                  DropdownMenuItem(value: 'local', child: Text('保存到本地视频目录')),
                  DropdownMenuItem(value: 'webdav', child: Text('上传到 OpenList / WebDAV')),
                ],
                onChanged: (v) => setState(() => _storageBackend = v ?? 'local'),
              ),
              if (_storageBackend == 'webdav') ...[
                const SizedBox(height: 8),
                TextField(controller: _webdavBase, decoration: const InputDecoration(labelText: '服务地址，如 http://127.0.0.1:5244', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: TextField(controller: _webdavUser, decoration: const InputDecoration(labelText: '用户名', border: OutlineInputBorder(), isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: _webdavPass, obscureText: true, decoration: const InputDecoration(labelText: '密码/令牌（留空则不修改）', border: OutlineInputBorder(), isDense: true))),
                ]),
                const SizedBox(height: 8),
                TextField(controller: _webdavRoot, decoration: const InputDecoration(labelText: '上传根目录，如 /我的阿里云盘(资料)', border: OutlineInputBorder(), isDense: true)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('下载完成后自动上传', style: TextStyle(fontSize: 13)),
                  value: _autoUpload,
                  onChanged: (v) => setState(() => _autoUpload = v),
                ),
              ],
            ])),
            Padding(
              padding: const EdgeInsets.all(14),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                onPressed: _saveSettings,
                icon: const Icon(Icons.save, size: 18),
                label: const Text('保存设置'),
              ),
            ),
          ],
        );
      },
    );
  }

  void _saveSettings() {
    final next = CrawlSettings(
      cookiesBrowser: _cookiesBrowser,
      proxy: _proxyCtrl.text.trim(),
      proxyScope: _proxyScope,
      timeoutSec: int.tryParse(_timeoutCtrl.text.trim()) ?? 600,
      concurrency: (int.tryParse(_concurrencyCtrl.text.trim()) ?? 2).clamp(1, 4),
      storageBackend: _storageBackend,
      webdavBaseUrl: _webdavBase.text.trim(),
      webdavUsername: _webdavUser.text.trim(),
      webdavPassword: _webdavPass.text.trim().isEmpty ? c.settings.webdavPassword : _webdavPass.text.trim(),
      webdavRoot: _webdavRoot.text.trim().isEmpty ? '/videos' : _webdavRoot.text.trim(),
      autoUpload: _autoUpload,
    );
    c.saveSettings(next);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('设置已保存')));
  }
}
