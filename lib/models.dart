import 'dart:convert';

/// 内容类型选项（'' 表示未选择）：收藏内容的类型标签。
const List<String> kVideoTypes = [
  '',
  '音乐',
  '电影',
  '电视剧',
  '纪录片',
  '游戏',
  '科技',
  '教育',
  '直播',
  '其他',
];

/// 平台定义：内置平台 + 用户自定义平台（可增改）。
class PlatformDef {
  final String key; // 平台标识（内置: youtube/bilibili/...；自定义: custom-xxx）
  final String name; // 显示名（如 Bilibili、我的视频站）
  final String pattern; // URL 识别正则（域名片段）
  final String iconUrl; // 图标 URL（空则用内置 assets/icons/{key}.svg）
  final bool builtin; // 是否内置平台（内置不可删除）

  const PlatformDef({
    required this.key,
    required this.name,
    required this.pattern,
    this.iconUrl = '',
    this.builtin = false,
  });

  factory PlatformDef.fromJson(Map<String, dynamic> j) => PlatformDef(
        key: (j['key'] as String?) ?? '',
        name: (j['name'] as String?) ?? '',
        pattern: (j['pattern'] as String?) ?? '',
        iconUrl: (j['iconUrl'] as String?) ?? '',
        builtin: (j['builtin'] as bool?) ?? false,
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'name': name,
        'pattern': pattern,
        'iconUrl': iconUrl,
        'builtin': builtin,
      };
}

/// 内置默认平台（与 Web 版一致，用户可在设置中增改）。
const List<PlatformDef> kDefaultPlatforms = [
  PlatformDef(
      key: 'youtube',
      name: 'YouTube',
      pattern: r'youtube\.com|youtu\.be',
      builtin: true),
  PlatformDef(
      key: 'bilibili',
      name: 'Bilibili',
      pattern: r'bilibili\.com|b23\.tv',
      builtin: true),
  PlatformDef(
      key: 'tiktok',
      name: 'TikTok',
      pattern: r'tiktok\.com',
      builtin: true),
  PlatformDef(
      key: 'instagram',
      name: 'Instagram',
      pattern: r'instagram\.com',
      builtin: true),
  PlatformDef(
      key: 'douyin',
      name: '抖音',
      pattern: r'douyin\.com',
      builtin: true),
  PlatformDef(
      key: 'kuaishou',
      name: '快手',
      pattern: r'kuaishou\.com',
      builtin: true),
  PlatformDef(
      key: 'x',
      name: 'X',
      pattern: r'x\.com|twitter\.com',
      builtin: true),
];

/// 单条链接记录。字段与 Web 版 / GitHub links.json 完全一致。
class LinkItem {
  String id;
  String url;
  String platform; // youtube/bilibili/tiktok/instagram/douyin/kuaishou/x/other
  String title;
  String category;
  List<String> tags;
  String note;
  String thumbUrl;
  bool favorite;
  String status; // active | archived
  String videoType; // 视频类型：音乐/游戏/影视/科技/教育/直播/其他；'' 为未选择
  String createdAt;
  String updatedAt;

  LinkItem({
    required this.id,
    required this.url,
    required this.platform,
    required this.title,
    required this.category,
    required this.tags,
    required this.note,
    required this.thumbUrl,
    required this.favorite,
    required this.status,
    this.videoType = '',
    required this.createdAt,
    required this.updatedAt,
  });

  factory LinkItem.fromJson(Map<String, dynamic> j) {
    return LinkItem(
      id: (j['id'] as String?) ?? '',
      url: (j['url'] as String?) ?? '',
      platform: (j['platform'] as String?) ?? 'other',
      title: (j['title'] as String?) ?? '',
      category: (j['category'] as String?) ?? '默认',
      tags: (j['tags'] as List?)?.map((e) => e.toString()).toList() ?? [],
      note: (j['note'] as String?) ?? '',
      thumbUrl: (j['thumbUrl'] as String?) ?? '',
      favorite: (j['favorite'] as bool?) ?? false,
      status: (j['status'] as String?) ?? 'active',
      videoType: (j['videoType'] as String?) ?? '',
      createdAt: (j['createdAt'] as String?) ?? '',
      updatedAt: (j['updatedAt'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'url': url,
        'platform': platform,
        'title': title,
        'category': category,
        'tags': tags,
        'note': note,
        'thumbUrl': thumbUrl,
        'favorite': favorite,
        'status': status,
        'videoType': videoType,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  bool get archived => status == 'archived';
}

/// 整个数据集，与 Web 版 / GitHub links.json 完全一致。
class AppData {
  int version;
  List<String> categories;
  List<LinkItem> links;
  List<String> deletedIds;
  List<PlatformDef> platforms;

  AppData({
    this.version = 1,
    List<String>? categories,
    List<LinkItem>? links,
    List<String>? deletedIds,
    List<PlatformDef>? platforms,
  })  : categories = categories ?? ['默认'],
        links = links ?? [],
        deletedIds = deletedIds ?? [],
        platforms = platforms ?? List.of(kDefaultPlatforms);

  factory AppData.fromJson(Map<String, dynamic> j) {
    final parsedPlatforms = (j['platforms'] as List?)
            ?.map((e) => PlatformDef.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    return AppData(
      version: (j['version'] as num?)?.toInt() ?? 1,
      categories: (j['categories'] as List?)?.map((e) => e.toString()).toList() ??
          ['默认'],
      links: (j['links'] as List?)
              ?.map((e) => LinkItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      deletedIds:
          (j['deletedIds'] as List?)?.map((e) => e.toString()).toList() ?? [],
      platforms:
          parsedPlatforms.isEmpty ? List.of(kDefaultPlatforms) : parsedPlatforms,
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'categories': categories,
        'links': links.map((l) => l.toJson()).toList(),
        'deletedIds': deletedIds,
        'platforms': platforms.map((p) => p.toJson()).toList(),
      };

  String encode() => jsonEncode(toJson());
}

/// GitHub 同步设置 + 局域网同步设置（同一网络设备直连）。
class GithubSettings {
  String owner;
  String repo;
  String branch;
  String pat;
  String filePath;

  // 局域网同步：本机作为主机（服务端）
  bool lanServerEnabled;
  int lanPort;
  String lanToken;
  String lanBindAddress; // 局域网服务绑定地址：0.0.0.0 所有网卡 / 127.0.0.1 仅本机
  // 局域网同步：连接对端主机（客户端）
  bool lanPeerEnabled;
  String lanPeerUrl;
  String lanPeerToken;

  // 版本自动更新：启动时检查 GitHub Releases 是否有新版本
  bool updateCheckEnabled;

  GithubSettings({
    this.owner = '',
    this.repo = '',
    this.branch = 'main',
    this.pat = '',
    this.filePath = 'links.json',
    this.lanServerEnabled = false,
    this.lanPort = 8731,
    this.lanToken = '',
    this.lanBindAddress = '0.0.0.0',
    this.lanPeerEnabled = false,
    this.lanPeerUrl = '',
    this.lanPeerToken = '',
    this.updateCheckEnabled = true,
  });

  factory GithubSettings.fromJson(Map<String, dynamic> j) => GithubSettings(
        owner: (j['owner'] as String?) ?? '',
        repo: (j['repo'] as String?) ?? '',
        branch: (j['branch'] as String?) ?? 'main',
        pat: (j['pat'] as String?) ?? '',
        filePath: (j['filePath'] as String?) ?? 'links.json',
        lanServerEnabled: (j['lanServerEnabled'] as bool?) ?? false,
        lanPort: (j['lanPort'] as num?)?.toInt() ?? 8731,
        lanToken: (j['lanToken'] as String?) ?? '',
        lanBindAddress: (j['lanBindAddress'] as String?) ?? '0.0.0.0',
        lanPeerEnabled: (j['lanPeerEnabled'] as bool?) ?? false,
        lanPeerUrl: (j['lanPeerUrl'] as String?) ?? '',
        lanPeerToken: (j['lanPeerToken'] as String?) ?? '',
        updateCheckEnabled: (j['updateCheckEnabled'] as bool?) ?? true,
      );

  Map<String, dynamic> toJson() => {
        'owner': owner,
        'repo': repo,
        'branch': branch,
        'pat': pat,
        'filePath': filePath,
        'lanServerEnabled': lanServerEnabled,
        'lanPort': lanPort,
        'lanToken': lanToken,
        'lanBindAddress': lanBindAddress,
        'lanPeerEnabled': lanPeerEnabled,
        'lanPeerUrl': lanPeerUrl,
        'lanPeerToken': lanPeerToken,
        'updateCheckEnabled': updateCheckEnabled,
      };

  bool get configured => owner.isNotEmpty && repo.isNotEmpty && pat.isNotEmpty;

  /// 是否配置了局域网对端（客户端模式）。
  bool get lanPeerConfigured => lanPeerEnabled && lanPeerUrl.isNotEmpty;
}
