import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../services/platform_service.dart';
import '../state/app_state.dart';
import 'add_edit_page.dart';

/// 笔记管理页：汇总所有带笔记的收藏，可浏览、编辑、清空笔记，并快速打开原链接。
class NotesPage extends StatefulWidget {
  final AppState state;
  const NotesPage({super.key, required this.state});

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  String _query = '';

  List<LinkItem> get _noted {
    final q = _query.toLowerCase();
    return widget.state.data.links.where((l) {
      if (l.note.trim().isEmpty) return false;
      if (q.isNotEmpty) {
        final hay = '${l.title} ${l.note} ${l.url}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  @override
  Widget build(BuildContext context) {
    final notes = _noted;
    return Scaffold(
      appBar: AppBar(
        title: const Text('笔记'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${notes.length} 条',
                style: const TextStyle(fontSize: 13, color: Color(0x8A1D1D1F)),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                hintText: '搜索笔记内容…',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.72),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0x2E000000)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0x2E000000)),
                ),
              ),
            ),
          ),
          Expanded(
            child: notes.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.sticky_note_2_outlined,
                            size: 48, color: Color(0x4D1D1D1F)),
                        const SizedBox(height: 12),
                        const Text('还没有笔记',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        const Text('在链接卡片上点击笔记图标，或在编辑时填写备注。',
                            style:
                                TextStyle(fontSize: 13, color: Color(0x8A1D1D1F))),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: notes.length,
                    itemBuilder: (context, i) =>
                        _NoteCard(state: widget.state, link: notes[i]),
                  ),
          ),
        ],
      ),
    );
  }
}

/// 单条笔记卡片（白色液态玻璃风格，与首页卡片一致）。
class _NoteCard extends StatelessWidget {
  final AppState state;
  final LinkItem link;
  const _NoteCard({required this.state, required this.link});

  @override
  Widget build(BuildContext context) {
    final platforms = state.data.platforms;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.78),
              Colors.white.withValues(alpha: 0.52),
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
          boxShadow: [
            BoxShadow(
              color: const Color(0x12000000),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => launchUrl(Uri.parse(link.url),
                        mode: LaunchMode.externalApplication),
                    child: Text(
                      link.title.isEmpty ? link.url : link.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1D1D1F)),
                    ),
                  ),
                ),
                if (link.videoType.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0x2E5B3FA8),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(link.videoType,
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF5B3FA8))),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${PlatformService.label(link.platform, platforms)} · ${link.category}',
              style: const TextStyle(fontSize: 11.5, color: Color(0x8A1D1D1F)),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.7)),
              ),
              child: Text(
                link.note,
                style: const TextStyle(fontSize: 13, height: 1.5),
              ),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                IconButton(
                  tooltip: '编辑笔记',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.edit_outlined,
                      size: 19, color: Color(0xBF1D1D1F)),
                  onPressed: () => _editNoteDialog(context),
                ),
                IconButton(
                  tooltip: '编辑链接',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.launch_outlined,
                      size: 19, color: Color(0xBF1D1D1F)),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => AddEditPage(
                            state: state, editId: link.id)),
                  ),
                ),
                IconButton(
                  tooltip: '打开链接',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.open_in_new,
                      size: 19, color: Color(0xBF1D1D1F)),
                  onPressed: () => launchUrl(Uri.parse(link.url),
                      mode: LaunchMode.externalApplication),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '清空笔记',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.delete_outline,
                      size: 19, color: Colors.redAccent),
                  onPressed: () => _clearNoteDialog(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editNoteDialog(BuildContext context) async {
    final ctrl = TextEditingController(text: link.note);
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('编辑笔记'),
        content: TextField(
          controller: ctrl,
          maxLines: 8,
          autofocus: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          TextButton(
            onPressed: () {
              link.note = ctrl.text.trim();
              link.updatedAt = DateTime.now().toUtc().toIso8601String();
              state.updateLink(link);
              Navigator.pop(ctx, true);
            },
            child: const Text('保存', style: TextStyle(color: Color(0xFF0071E3))),
          ),
        ],
      ),
    );
  }

  Future<void> _clearNoteDialog(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空这条笔记？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('清空', style: TextStyle(color: Colors.redAccent))),
        ],
      ),
    );
    if (ok == true) {
      link.note = '';
      link.updatedAt = DateTime.now().toUtc().toIso8601String();
      state.updateLink(link);
    }
  }
}
