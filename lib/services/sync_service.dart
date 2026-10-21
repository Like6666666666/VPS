import '../models.dart';

/// 合并结果。
class MergeResult {
  final AppData state;
  final String? sha;
  final int added;
  final int updated;
  final int conflicts;
  final int removed;

  MergeResult({
    required this.state,
    required this.sha,
    required this.added,
    required this.updated,
    required this.conflicts,
    required this.removed,
  });
}

/// 拉取→合并逻辑（与 Web 版完全一致）：
/// - 远端没有文件：直接使用本地；
/// - 逐条按 id 合并，updatedAt 新者胜，相等时远端胜（计为冲突）；
/// - 本地已删除的 id（deletedIds）在合并时从远端剔除；
/// - 分类取并集。
class SyncService {
  static MergeResult merge(AppData local, AppData? remote,
      {String? remoteSha}) {
    if (remote == null) {
      return MergeResult(
        state: local,
        sha: null,
        added: 0,
        updated: 0,
        conflicts: 0,
        removed: 0,
      );
    }
    if (remote.links.isEmpty && remote.categories.isEmpty) {
      // 远端文件存在但为空：保留其 sha 以便下次更新。
      return MergeResult(
        state: local,
        sha: remoteSha,
        added: 0,
        updated: 0,
        conflicts: 0,
        removed: 0,
      );
    }
    final byId = <String, LinkItem>{};
    for (final l in local.links) {
      byId[l.id] = l;
    }
    var added = 0, updated = 0, conflicts = 0, removed = 0;
    for (final r in remote.links) {
      if (local.deletedIds.contains(r.id)) {
        removed++;
        continue;
      }
      final l = byId[r.id];
      if (l == null) {
        byId[r.id] = r;
        added++;
      } else {
        final lt = DateTime.tryParse(l.updatedAt)?.millisecondsSinceEpoch ?? 0;
        final rt = DateTime.tryParse(r.updatedAt)?.millisecondsSinceEpoch ?? 0;
        if (rt > lt) {
          byId[r.id] = r;
          updated++;
        } else if (rt == lt) {
          byId[r.id] = r;
          conflicts++;
        }
      }
    }
    final cats = <String>{
      ...local.categories,
      ...remote.categories,
    }.toList();
    return MergeResult(
      state: AppData(
        version: 1,
        categories: cats,
        links: byId.values.toList(),
        deletedIds: local.deletedIds,
      ),
      sha: remoteSha,
      added: added,
      updated: updated,
      conflicts: conflicts,
      removed: removed,
    );
  }
}
