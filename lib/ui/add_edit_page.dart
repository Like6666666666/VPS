import 'package:flutter/material.dart';

import '../models.dart';
import '../services/platform_service.dart';
import '../state/app_state.dart';

/// 添加 / 编辑链接页。
class AddEditPage extends StatefulWidget {
  final AppState state;
  final String? editId;
  const AddEditPage({super.key, required this.state, this.editId});

  @override
  State<AddEditPage> createState() => _AddEditPageState();
}

class _AddEditPageState extends State<AddEditPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _url;
  late final TextEditingController _title;
  late final TextEditingController _tags;
  late final TextEditingController _note;
  late final TextEditingController _newCat;

  LinkItem? _editing;
  String _platform = 'other';
  String _category = '默认';
  String _videoType = '';
  String? _thumb;
  bool _fetching = false;

  bool get _isEdit => _editing != null;

  @override
  void initState() {
    super.initState();
    _url = TextEditingController();
    _title = TextEditingController();
    _tags = TextEditingController();
    _note = TextEditingController();
    _newCat = TextEditingController();
    if (widget.editId != null) {
      for (final l in widget.state.data.links) {
        if (l.id == widget.editId) _editing = l;
      }
      if (_editing != null) {
        _url.text = _editing!.url;
        _title.text = _editing!.title;
        _tags.text = _editing!.tags.join(', ');
        _note.text = _editing!.note;
        _platform = _editing!.platform;
        _category = _editing!.category;
        _videoType = _editing!.videoType;
        _thumb = _editing!.thumbUrl;
      }
    }
  }

  @override
  void dispose() {
    _url.dispose();
    _title.dispose();
    _tags.dispose();
    _note.dispose();
    _newCat.dispose();
    super.dispose();
  }

  void _onUrlChanged(String v) {
    final k = PlatformService.detect(v, widget.state.data.platforms);
    setState(() => _platform = k);
  }

  Future<void> _fetch() async {
    final url = _url.text.trim();
    if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(url)) {
      _snack('请先输入有效的链接地址');
      return;
    }
    setState(() => _fetching = true);
    final meta = await PlatformService.fetchMeta(url, _platform);
    if (!mounted) return;
    setState(() => _fetching = false);
    if (meta == null) {
      _snack('该平台暂不支持自动获取，请手动填写标题');
      return;
    }
    if (_title.text.trim().isEmpty) _title.text = meta.title;
    if (meta.thumb.isNotEmpty) _thumb = meta.thumb;
    _snack(meta.author.isNotEmpty
        ? '已获取：「${meta.title}」· ${meta.author}'
        : '已获取标题');
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final url = _url.text.trim();
    var category = _category;
    if (category == '__new__') {
      category = _newCat.text.trim();
      if (category.isEmpty) {
        _snack('请输入新分类名称');
        return;
      }
      widget.state.ensureCategory(category);
    }
    final tags = _tags.text
        .split(RegExp(r'[,，]'))
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    final title = _title.text.trim();
    final note = _note.text.trim();
    final videoType = _videoType;
    final now = DateTime.now().toUtc().toIso8601String();
    if (_isEdit) {
      final l = _editing!;
      l.url = url;
      l.platform = _platform;
      l.title = title;
      l.category = category;
      l.tags = tags;
      l.note = note;
      l.videoType = videoType;
      l.updatedAt = now;
      if (_thumb != null && _thumb!.isNotEmpty) l.thumbUrl = _thumb!;
      widget.state.updateLink(l);
    } else {
      widget.state.addLink(LinkItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        url: url,
        platform: _platform,
        title: title.isEmpty ? url : title,
        category: category,
        tags: tags,
        note: note,
        thumbUrl: _thumb ?? '',
        favorite: false,
        status: 'active',
        videoType: videoType,
        createdAt: now,
        updatedAt: now,
      ));
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cats = widget.state.data.categories;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? '编辑链接' : '添加链接'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('保存',
                style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _url,
              onChanged: _onUrlChanged,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: '链接地址',
                hintText: 'https://…',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || !RegExp(r'^https?://', caseSensitive: false)
                      .hasMatch(v.trim()))
                      ? '链接地址需以 http(s):// 开头'
                      : null,
            ),
            const SizedBox(height: 8),
            if (_platform != 'other')
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                    '识别为 ${PlatformService.label(_platform, widget.state.data.platforms)}',
                    style:
                        TextStyle(fontSize: 13, color: Colors.grey.shade600)),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _title,
                    decoration: const InputDecoration(
                      labelText: '标题',
                      hintText: '可留空后点「获取标题」',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    onPressed: _fetching ? null : _fetch,
                    child: _fetching
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('获取标题'),
                  ),
                ),
              ],
            ),
            if (_thumb != null && _thumb!.isNotEmpty) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(_thumb!,
                    height: 100, width: double.infinity, fit: BoxFit.cover),
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: '分类',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final c in cats)
                  DropdownMenuItem(value: c, child: Text(c)),
                const DropdownMenuItem(
                    value: '__new__', child: Text('＋ 新建分类…')),
              ],
              onChanged: (v) => setState(() => _category = v ?? '默认'),
            ),
            if (_category == '__new__') ...[
              const SizedBox(height: 10),
              TextFormField(
                controller: _newCat,
                decoration: const InputDecoration(
                  labelText: '新分类名称',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _videoType,
              decoration: const InputDecoration(
                labelText: '视频类型（可选）',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final t in kVideoTypes)
                  DropdownMenuItem(
                      value: t, child: Text(t.isEmpty ? '未选择' : t)),
              ],
              onChanged: (v) => setState(() => _videoType = v ?? ''),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _tags,
              decoration: const InputDecoration(
                labelText: '标签（逗号分隔）',
                hintText: '如：教程, 待看',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '备注（可选）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check),
              label: const Text('保存'),
            ),
          ],
          ),
        ),
        ),
      ),
    );
  }
}
