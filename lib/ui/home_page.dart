import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../services/platform_service.dart';
import '../services/update_service.dart';
import '../state/app_state.dart';
import 'add_edit_page.dart';
import 'crawl_page.dart';
import 'notes_page.dart';
import 'settings_page.dart';

/// 首页：搜索、分类筛选、链接列表（白色液态玻璃卡片）。
class HomePage extends StatefulWidget {
  final AppState state;
  const HomePage({super.key, required this.state});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String _query = '';
  String _cat = '全部';
  bool _showArchived = false;
  bool _updateChecked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdate());
  }

  /// 启动后自动检查版本更新（可在设置中关闭；失败时静默）。
  Future<void> _checkUpdate() async {
    if (_updateChecked) return;
    _updateChecked = true;
    if (!widget.state.settings.updateCheckEnabled) return;
    final info = await UpdateService.check();
    if (!mounted || info == null || !info.available) return;
    _showUpdateDialog(info);
  }

  void _showUpdateDialog(UpdateInfo info) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('发现新版本'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('当前版本：v${UpdateService.currentVersion}',
                  style: const TextStyle(fontSize: 13, color: Color(0x8A1D1D1F))),
              Text('最新版本：v${info.version}',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (info.notes.isNotEmpty)
                Text(
                  info.notes.length > 400
                      ? '${info.notes.substring(0, 400)}…'
                      : info.notes,
                  style: const TextStyle(fontSize: 12.5, height: 1.5),
                ),
              const SizedBox(height: 10),
              const Text('更新只替换程序本体，本机收集的链接与设置会保留，不会清空。',
                  style: TextStyle(fontSize: 12, color: Color(0xFF2F7A46))),
              const SizedBox(height: 6),
              Text(info.url,
                  style: const TextStyle(fontSize: 10.5, color: Color(0x8A1D1D1F))),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('以后再说')),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              launchUrl(Uri.parse(info.url),
                  mode: LaunchMode.externalApplication);
            },
            icon: const Icon(Icons.download, size: 18),
            label: const Text('下载更新'),
          ),
        ],
      ),
    );
  }

  List<LinkItem> get _filtered {
    final q = _query.toLowerCase();
    final list = widget.state.data.links.where((l) {
      if (!_showArchived && l.archived) return false;
      if (_cat != '全部' && l.category != _cat) return false;
      if (q.isNotEmpty) {
        final hay = '${l.title} ${l.url} ${l.note} ${l.tags.join(' ')}'
            .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('VPS · 链接收集器',
            style: TextStyle(
                color: Color(0xFF1D1D1F), fontWeight: FontWeight.w700)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF1D1D1F)),
        actions: [
          IconButton(
            tooltip: '视频爬取',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => CrawlPage(appState: widget.state)),
            ),
            icon: const Icon(Icons.video_library_outlined, color: Color(0xFF1D1D1F)),
          ),
          ListenableBuilder(
            listenable: widget.state,
            builder: (context, _) {
              final noteCount = widget.state.data.links
                  .where((l) => l.note.trim().isNotEmpty)
                  .length;
              return IconButton(
                tooltip: '笔记',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => NotesPage(state: widget.state)),
                ),
                icon: Badge(
                  label: Text('$noteCount'),
                  isLabelVisible: noteCount > 0,
                  child: const Icon(Icons.sticky_note_2_outlined,
                      color: Color(0xFF1D1D1F)),
                ),
              );
            },
          ),
          ListenableBuilder(
            listenable: widget.state,
            builder: (context, _) {
              return IconButton(
                tooltip: '同步',
                onPressed:
                    widget.state.syncing ? null : () => _doSync(context),
                icon: widget.state.syncing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.cloud_sync_outlined,
                        color: Color(0xFF1D1D1F)),
              );
            },
          ),
          IconButton(
            tooltip: '设置',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => SettingsPage(state: widget.state)),
            ),
            icon: const Icon(Icons.settings_outlined, color: Color(0xFF1D1D1F)),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAdd(),
        backgroundColor: const Color(0xFF0071E3),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('添加链接'),
      ),
      body: Stack(
        children: [
          const _LightAuroraBackground(),
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: ListenableBuilder(
                listenable: widget.state,
                builder: (context, _) {
                  final s = widget.state;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 76),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                onChanged: (v) =>
                                    setState(() => _query = v.trim()),
                                style: const TextStyle(color: Color(0xFF1D1D1F)),
                                decoration: InputDecoration(
                                  hintText: '搜索标题、链接、标签、备注…',
                                  hintStyle: const TextStyle(
                                      color: Color(0x661D1D1F)),
                                  prefixIcon: const Icon(Icons.search,
                                      color: Color(0x8A1D1D1F)),
                                  isDense: true,
                                  filled: true,
                                  fillColor: Colors.white.withValues(alpha: 0.72),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: const BorderSide(
                                        color: Color(0x2E000000)),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: const BorderSide(
                                        color: Color(0x2E000000)),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            FilterChip(
                              label: const Text('已归档'),
                              selected: _showArchived,
                              onSelected: (v) =>
                                  setState(() => _showArchived = v),
                              selectedColor: const Color(0xFF0071E3),
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.72),
                              labelStyle: TextStyle(
                                  color: _showArchived
                                      ? Colors.white
                                      : const Color(0xCC1D1D1F),
                                  fontSize: 12.5),
                              side: const BorderSide(color: Color(0x2E000000)),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 44,
                        child: ListenableBuilder(
                          listenable: widget.state,
                          builder: (context, _) {
                            final counts = <String, int>{};
                            for (final l in s.data.links) {
                              counts[l.category] =
                                  (counts[l.category] ?? 0) + 1;
                            }
                            final cats = <String>['全部', ...s.data.categories];
                            return ListView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 4),
                              children: [
                                for (final c in cats)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(
                                          '$c ${c == '全部' ? s.data.links.length : (counts[c] ?? 0)}'),
                                      selected: _cat == c,
                                      onSelected: (_) =>
                                          setState(() => _cat = c),
                                      selectedColor: const Color(0xFF0071E3),
                                      backgroundColor: Colors.white
                                          .withValues(alpha: 0.72),
                                      labelStyle: TextStyle(
                                          color: _cat == c
                                              ? Colors.white
                                              : const Color(0xCC1D1D1F),
                                          fontSize: 12.5),
                                      side: const BorderSide(
                                          color: Color(0x2E000000)),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          '${s.syncStatusText()} · 共 ${s.data.links.length} 条 · 分类 ${s.data.categories.length} 个'
                          ' · 已归档 ${s.data.links.where((l) => l.archived).length} 条',
                          style: const TextStyle(
                              fontSize: 12, color: Color(0x8A1D1D1F)),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Expanded(child: _buildList(context)),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(BuildContext context) {
    final links = _filtered;
    if (links.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.link_off, size: 48, color: const Color(0x4D1D1D1F)),
            const SizedBox(height: 12),
            const Text('还没有链接',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1D1D1F))),
            const SizedBox(height: 6),
            Text(
              '点击「添加链接」，粘贴任意视频或网页链接即可开始收集。',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0x8A1D1D1F)),
            ),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      itemCount: links.length,
      itemBuilder: (context, i) =>
          LinkCard(state: widget.state, link: links[i]),
    );
  }

  Future<void> _doSync(BuildContext context) async {
    await widget.state.syncNow();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(widget.state.lastError ??
            widget.state.syncLog.split('\n').first),
      ));
    }
  }

  void _openAdd() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AddEditPage(state: widget.state)),
    );
  }
}

/// 浅色极光壁纸：为白色毛玻璃卡片提供模糊内容。
class _LightAuroraBackground extends StatelessWidget {
  const _LightAuroraBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEAF0F9), Color(0xFFF3EFF9), Color(0xFFEAF5F3)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -120,
            left: -80,
            child: _blob(const Color(0xFF7FB4FF).withValues(alpha: 0.35), 320),
          ),
          Positioned(
            bottom: -140,
            right: -100,
            child: _blob(const Color(0xFFC7A8FF).withValues(alpha: 0.32), 340),
          ),
          Positioned(
            top: 260,
            right: -60,
            child: _blob(const Color(0xFF8FE3D2).withValues(alpha: 0.30), 260),
          ),
        ],
      ),
    );
  }

  Widget _blob(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
  }
}

/// 单条链接卡片（白色液态玻璃 + 平台图标模糊底 + 笔记下滑展开）。
class LinkCard extends StatefulWidget {
  final AppState state;
  final LinkItem link;
  const LinkCard({super.key, required this.state, required this.link});

  @override
  State<LinkCard> createState() => _LinkCardState();
}

class _LinkCardState extends State<LinkCard> {
  bool _noteOpen = false;
  late final TextEditingController _noteCtrl;

  LinkItem get link => widget.link;

  @override
  void initState() {
    super.initState();
    _noteCtrl = TextEditingController(text: link.note);
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  void _toggleNote() {
    if (_noteOpen) _saveNote();
    setState(() => _noteOpen = !_noteOpen);
  }

  void _saveNote() {
    final text = _noteCtrl.text.trim();
    if (text == link.note) return;
    link.note = text;
    link.updatedAt = DateTime.now().toUtc().toIso8601String();
    widget.state.updateLink(link);
  }

  @override
  Widget build(BuildContext context) {
    final platforms = widget.state.data.platforms;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.72),
                  Colors.white.withValues(alpha: 0.44),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0x14000000),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Stack(
              children: [
                // 玻璃下层：对应平台图标的模糊影像
                Positioned(
                  right: -18,
                  bottom: -14,
                  child: _PlatformBlur(platformKey: link.platform, platforms: platforms),
                ),
                // 顶部高光
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 56,
                    decoration: BoxDecoration(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(20)),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: 0.65),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggleNote,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _Thumb(url: link.thumbUrl),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  InkWell(
                                    onTap: () => launchUrl(Uri.parse(link.url),
                                        mode: LaunchMode.externalApplication),
                                    child: Text(
                                      link.title.isEmpty ? link.url : link.title,
                                      style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF1D1D1F)),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    link.url,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 12, color: Color(0x8A1D1D1F)),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      _PlatformBadge(
                                          platformKey: link.platform,
                                          platforms: platforms),
                                      _CatChip(name: link.category),
                                      if (link.videoType.isNotEmpty)
                                        _TypeChip(name: link.videoType),
                                      for (final t in link.tags)
                                        _TagChip(name: t),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        // 笔记区：从卡片下方滑出（iOS 弹性动效）
                        AnimatedSize(
                          duration: const Duration(milliseconds: 420),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: _noteOpen
                              ? Container(
                                  margin: const EdgeInsets.only(top: 8),
                                  padding:
                                      const EdgeInsets.fromLTRB(10, 8, 6, 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color:
                                            Colors.white.withValues(alpha: 0.8)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.sticky_note_2_outlined,
                                          size: 17, color: Color(0x8A1D1D1F)),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: TextField(
                                          controller: _noteCtrl,
                                          minLines: 1,
                                          maxLines: 4,
                                          style: const TextStyle(
                                              fontSize: 13.5,
                                              color: Color(0xFF1D1D1F)),
                                          decoration: const InputDecoration(
                                            isDense: true,
                                            hintText: '添加笔记…',
                                            hintStyle: TextStyle(
                                                color: Color(0x661D1D1F)),
                                            border: InputBorder.none,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: '保存笔记',
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(Icons.check,
                                            size: 18,
                                            color: Color(0xFF0071E3)),
                                        onPressed: () {
                                          _saveNote();
                                          setState(() => _noteOpen = false);
                                        },
                                      ),
                                    ],
                                  ),
                                )
                              : const SizedBox(width: double.infinity),
                        ),
                        Row(
                          children: [
                            IconButton(
                              tooltip: '笔记',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                _noteOpen
                                    ? Icons.keyboard_arrow_up
                                    : Icons.sticky_note_2_outlined,
                                size: 20,
                                color: _noteOpen
                                    ? const Color(0xFF0071E3)
                                    : const Color(0xBF1D1D1F),
                              ),
                              onPressed: _toggleNote,
                            ),
                            IconButton(
                              tooltip: '编辑',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.edit_outlined,
                                  size: 20, color: Color(0xBF1D1D1F)),
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => AddEditPage(
                                        state: widget.state,
                                        editId: link.id)),
                              ),
                            ),
                            IconButton(
                              tooltip: link.favorite ? '取消收藏' : '收藏',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                link.favorite ? Icons.star : Icons.star_border,
                                size: 20,
                                color: link.favorite
                                    ? Colors.amber.shade700
                                    : const Color(0xBF1D1D1F),
                              ),
                              onPressed: () =>
                                  widget.state.toggleFavorite(link.id),
                            ),
                            IconButton(
                              tooltip: link.archived ? '取消归档' : '归档',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.archive_outlined,
                                  size: 20, color: Color(0xBF1D1D1F)),
                              onPressed: () =>
                                  widget.state.toggleArchive(link.id),
                            ),
                            IconButton(
                              tooltip: '复制链接',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.copy_outlined,
                                  size: 20, color: Color(0xBF1D1D1F)),
                              onPressed: () =>
                                  Clipboard.setData(ClipboardData(text: link.url)),
                            ),
                            const Spacer(),
                            Text(
                              _fmt(link.createdAt),
                              style: const TextStyle(
                                  fontSize: 11, color: Color(0x731D1D1F)),
                            ),
                            IconButton(
                              tooltip: '删除',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.delete_outline,
                                  size: 20, color: Colors.redAccent),
                              onPressed: () => _confirmDelete(context),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除这条链接？'),
        content: const Text('删除会在下次同步时从 GitHub 仓库移除。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child:
                  const Text('删除', style: TextStyle(color: Colors.redAccent))),
        ],
      ),
    );
    if (ok == true) widget.state.deleteLink(link.id);
  }

  String _fmt(String iso) {
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.month)}/${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }
}

/// 玻璃下层的平台图标模糊影像。
class _PlatformBlur extends StatelessWidget {
  final String platformKey;
  final List<PlatformDef> platforms;
  const _PlatformBlur({required this.platformKey, required this.platforms});

  @override
  Widget build(BuildContext context) {
    PlatformDef? def;
    for (final p in platforms) {
      if (p.key == platformKey) def = p;
    }
    const size = 190.0;
    Widget icon;
    if (def != null && def.iconUrl.isNotEmpty) {
      icon = Image.network(
        def.iconUrl,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _fallback(platformKey, size),
      );
    } else {
      final asset = PlatformService.assetIcon(platformKey);
      if (asset != null) {
        icon = SvgPicture.asset(
          asset,
          width: size,
          height: size,
          fit: BoxFit.contain,
        );
      } else {
        icon = _fallback(platformKey, size);
      }
    }
    return Opacity(
      opacity: 0.10,
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 34, sigmaY: 34),
        child: icon,
      ),
    );
  }

  Widget _fallback(String key, double size) {
    final name = PlatformService.label(key, platforms);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: const Color(0xFF1D1D1F),
      child: Text(
        name.isNotEmpty ? name.characters.first : '链',
        style: const TextStyle(
            fontSize: 90, fontWeight: FontWeight.w800, color: Colors.white),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  final String url;
  const _Thumb({required this.url});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: 104,
      height: 60,
      decoration: BoxDecoration(
        color: const Color(0x14000000),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: const Center(
        child: Icon(Icons.link, color: Color(0x661D1D1F), size: 22),
      ),
    );
    if (url.isEmpty) return placeholder;
    return Container(
      width: 104,
      height: 60,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: const Color(0x14000000),
      ),
      child: Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Center(
          child: Icon(Icons.link, color: Color(0x661D1D1F), size: 22),
        ),
      ),
    );
  }
}

/// 平台徽章（浅色液态玻璃风）。
class _PlatformBadge extends StatelessWidget {
  final String platformKey;
  final List<PlatformDef> platforms;
  const _PlatformBadge({required this.platformKey, required this.platforms});

  @override
  Widget build(BuildContext context) {
    final fg = switch (platformKey) {
      'youtube' => const Color(0xFFC3281D),
      'bilibili' => const Color(0xFF0077A8),
      'tiktok' => const Color(0xFF16181D),
      'instagram' => const Color(0xFFA62E74),
      'douyin' => const Color(0xFFD4264A),
      'kuaishou' => const Color(0xFFC64F05),
      'x' => const Color(0xFF1B6FB0),
      _ => const Color(0xFF6E6C66),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x33000000)),
      ),
      child: Text(PlatformService.label(platformKey, platforms),
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}

class _CatChip extends StatelessWidget {
  final String name;
  const _CatChip({required this.name});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0x2E2E5E4E),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(name,
          style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2E5E4E))),
    );
  }
}

/// 视频类型标签。
class _TypeChip extends StatelessWidget {
  final String name;
  const _TypeChip({required this.name});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0x2E5B3FA8),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(name,
          style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF5B3FA8))),
    );
  }
}

class _TagChip extends StatelessWidget {
  final String name;
  const _TagChip({required this.name});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0x1A1D1D1F),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(name,
          style: const TextStyle(fontSize: 12, color: Color(0xCC1D1D1F))),
    );
  }
}
