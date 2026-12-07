import 'crawl_models.dart';

/// 平台能力台账：哪些直接可抓、哪些需要浏览器 cookies、哪些抓不了。
/// 移植自 StudyVault electron/crawl/platforms.js，UI 与行为共用同一份数据。
class CrawlPlatform {
  final String pattern;
  final String name;
  final String tier; // open | cookies | closed
  final String region; // 国内 | 境外
  final String note;
  final String workaround;

  const CrawlPlatform({
    required this.pattern,
    required this.name,
    required this.tier,
    required this.region,
    this.note = '',
    this.workaround = '',
  });
}

const List<CrawlPlatform> kCrawlOpen = [
  CrawlPlatform(pattern: 'youtube.com', name: 'YouTube', tier: 'open', region: '境外', note: '频道/播放列表/单视频均可'),
  CrawlPlatform(pattern: 'youtu.be', name: 'YouTube', tier: 'open', region: '境外'),
  CrawlPlatform(pattern: 'vimeo.com', name: 'Vimeo', tier: 'open', region: '境外'),
  CrawlPlatform(pattern: 'twitch.tv', name: 'Twitch', tier: 'open', region: '境外', note: '直播与回放'),
  CrawlPlatform(pattern: 'dailymotion.com', name: 'Dailymotion', tier: 'open', region: '境外'),
  CrawlPlatform(pattern: 'niconico.jp', name: 'niconico', tier: 'open', region: '境外'),
  CrawlPlatform(pattern: 'soundcloud.com', name: 'SoundCloud', tier: 'open', region: '境外'),
  CrawlPlatform(pattern: 'bandcamp.com', name: 'Bandcamp', tier: 'open', region: '境外'),
  CrawlPlatform(pattern: 'ted.com', name: 'TED', tier: 'open', region: '境外'),
  CrawlPlatform(pattern: 'bilibili.com', name: '哔哩哔哩', tier: 'open', region: '国内', note: '视频/直播/番剧（部分需大会员）'),
  CrawlPlatform(pattern: 'b23.tv', name: '哔哩哔哩', tier: 'open', region: '国内'),
  CrawlPlatform(pattern: 'acfun.cn', name: 'AcFun', tier: 'open', region: '国内'),
  CrawlPlatform(pattern: 'youku.com', name: '优酷', tier: 'open', region: '国内'),
  CrawlPlatform(pattern: 'iqiyi.com', name: '爱奇艺', tier: 'open', region: '国内'),
  CrawlPlatform(pattern: 'v.qq.com', name: '腾讯视频', tier: 'open', region: '国内', note: '会员片源需 cookies'),
  CrawlPlatform(pattern: 'mgtv.com', name: '芒果TV', tier: 'open', region: '国内'),
  CrawlPlatform(pattern: 'sohu.com', name: '搜狐视频', tier: 'open', region: '国内'),
  CrawlPlatform(pattern: 'douyu.com', name: '斗鱼', tier: 'open', region: '国内', note: '直播'),
  CrawlPlatform(pattern: 'huya.com', name: '虎牙', tier: 'open', region: '国内', note: '直播'),
  CrawlPlatform(pattern: 'zhihu.com', name: '知乎', tier: 'open', region: '国内', note: '仅视频/zvideo 页'),
  CrawlPlatform(pattern: 'weibo.com', name: '微博视频', tier: 'open', region: '国内', note: '部分页面走通用兜底，成功率不稳'),
];

const List<CrawlPlatform> kCrawlCookies = [
  CrawlPlatform(pattern: 'douyin.com', name: '抖音', tier: 'cookies', region: '国内', note: '接口要求新鲜 cookies'),
  CrawlPlatform(pattern: 'iesdouyin.com', name: '抖音', tier: 'cookies', region: '国内'),
  CrawlPlatform(pattern: 'ixigua.com', name: '西瓜视频', tier: 'cookies', region: '国内', note: '接口要求 cookies'),
  CrawlPlatform(pattern: 'xiaohongshu.com', name: '小红书', tier: 'cookies', region: '国内', note: '需登录态，部分笔记无直链视频'),
  CrawlPlatform(pattern: 'xhslink.com', name: '小红书', tier: 'cookies', region: '国内'),
  CrawlPlatform(pattern: 'instagram.com', name: 'Instagram', tier: 'cookies', region: '境外', note: '多数 reels 需登录'),
  CrawlPlatform(pattern: 'tiktok.com', name: 'TikTok', tier: 'cookies', region: '境外', note: '部分地区/账号需登录'),
  CrawlPlatform(pattern: 'x.com', name: 'X (Twitter)', tier: 'cookies', region: '境外', note: '部分内容需登录'),
  CrawlPlatform(pattern: 'twitter.com', name: 'X (Twitter)', tier: 'cookies', region: '境外'),
  CrawlPlatform(pattern: 'facebook.com', name: 'Facebook', tier: 'cookies', region: '境外'),
];

const List<CrawlPlatform> kCrawlClosed = [
  CrawlPlatform(pattern: 'weixin.qq.com', name: '微信视频号', tier: 'closed', region: '国内', note: '客户端渲染 + 临时签名，无公开解析器', workaround: '手机微信「保存视频」→ 传电脑 → 本地文件导入'),
  CrawlPlatform(pattern: 'channels.weixin.qq.com', name: '微信视频号', tier: 'closed', region: '国内', note: '客户端渲染 + 临时签名，无公开解析器', workaround: '手机微信「保存视频」→ 传电脑 → 本地文件导入'),
  CrawlPlatform(pattern: 'kuaishou.com', name: '快手', tier: 'closed', region: '国内', note: '没有可用解析器，只有通用兜底', workaround: '应用内保存后本地导入'),
  CrawlPlatform(pattern: 'weishi.qq.com', name: '微视', tier: 'closed', region: '国内', note: '无解析器', workaround: '保存后本地导入'),
  CrawlPlatform(pattern: 'haokan.baidu.com', name: '好看视频', tier: 'closed', region: '国内', note: '无解析器', workaround: '保存后本地导入'),
  CrawlPlatform(pattern: 'music.163.com', name: '网易云音乐', tier: 'closed', region: '国内', note: '视频页无解析器', workaround: '下载文件后导入'),
  CrawlPlatform(pattern: 'xiaoyuzhoufm.com', name: '小宇宙播客', tier: 'closed', region: '国内', note: '音频页无解析器', workaround: '下载音频后导入'),
  CrawlPlatform(pattern: 'icourse163.org', name: '中国大学MOOC', tier: 'closed', region: '国内', note: '课程视频有防盗链', workaround: '下载后本地导入'),
];

const List<String> kCrawlDomestic = [
  'bilibili.com', 'b23.tv', 'iqiyi.com', 'youku.com', 'v.qq.com', 'qq.com', 'weibo.com',
  'acfun.cn', 'ixigua.com', '163.com', 'sohu.com', 'mgtv.com', 'le.com', 'migu.cn',
  'huya.com', 'douyu.com', 'yy.com', 'kugou.com', 'douyin.com', 'kuaishou.com',
  'xiaohongshu.com', 'zhihu.com', 'weixin.qq.com', 'xhslink.com',
];

const List<String> kCrawlForeign = [
  'youtube.com', 'youtu.be', 'youtube-nocookie.com', 'googlevideo.com', 'vimeo.com',
  'dailymotion.com', 'twitch.tv', 'twitter.com', 'x.com', 'instagram.com',
  'facebook.com', 'fb.watch', 'tiktok.com', 'reddit.com', 'soundcloud.com',
  'bandcamp.com', 'telegram.org', 't.me', 'nicovideo.jp', 'ted.com',
];

const List<String> kCrawlCookieBrowsers = [
  'chrome', 'edge', 'firefox', 'safari', 'brave', 'chromium', 'opera', 'vivaldi',
];

String crawlHostOf(String url) {
  if (!url.startsWith('http://') && !url.startsWith('https://')) return '';
  try {
    return Uri.parse(url).host.toLowerCase();
  } catch (_) {
    return '';
  }
}

bool _hostMatch(String host, String pattern) =>
    host == pattern || host.endsWith('.$pattern');

List<CrawlPlatform> crawlPlatformsFor(String url) {
  final host = crawlHostOf(url);
  if (host.isEmpty) return const [];
  final all = [...kCrawlOpen, ...kCrawlCookies, ...kCrawlClosed];
  return all.where((p) => _hostMatch(host, p.pattern)).toList();
}

/// 当前配置下抓不了时返回拦截信息；null 表示可尝试。
CrawlBlock? crawlBlocked(String url, CrawlSettings? settings) {
  final cookiesOn = settings != null && settings.cookiesBrowser.isNotEmpty;
  for (final p in crawlPlatformsFor(url)) {
    if (p.tier == 'closed') {
      return CrawlBlock(
        name: p.name,
        reason: p.note.isEmpty ? '没有可用解析器' : p.note,
        workaround: p.workaround.isEmpty ? '先保存到本地再导入' : p.workaround,
      );
    }
    if (p.tier == 'cookies' && !cookiesOn) {
      return CrawlBlock(
        name: p.name,
        reason: p.note.isEmpty ? '需要登录态' : p.note,
        workaround: '在「采集 → 设置」里选一个登录过该站的浏览器 cookies，或先把视频存到本地再导入',
      );
    }
  }
  return null;
}

/// true=境外走代理，false=国内直连，null=未知（沿用全局代理设置）。
bool? crawlNeedsProxy(String url) {
  final host = crawlHostOf(url);
  if (host.isEmpty) return null;
  if (kCrawlDomestic.any((d) => _hostMatch(host, d))) return false;
  if (kCrawlForeign.any((f) => _hostMatch(host, f))) return true;
  return null;
}

bool crawlIsPlaylistLike(String url) {
  final u = url.toLowerCase();
  return RegExp(r'/( @|channel/|c/|user/|playlist|list=|collections/|series/|album/)')
          .hasMatch(u) ||
      RegExp(r'[?&]list=').hasMatch(u) ||
      RegExp(r'/videos/?$').hasMatch(u);
}

class CrawlBlock {
  final String name;
  final String reason;
  final String workaround;
  CrawlBlock({required this.name, required this.reason, required this.workaround});
}

class CrawlCapability {
  final bool cookiesEnabled;
  final String cookiesBrowser;
  final int openCount;
  final int cookiesCount;
  final int closedCount;
  final List<CrawlPlatform> open;
  final List<CrawlPlatform> cookies;
  final List<CrawlPlatform> closed;

  CrawlCapability({
    required this.cookiesEnabled,
    required this.cookiesBrowser,
    required this.openCount,
    required this.cookiesCount,
    required this.closedCount,
    required this.open,
    required this.cookies,
    required this.closed,
  });
}

CrawlCapability crawlCapability(CrawlSettings? settings) {
  int uniqNames(List<CrawlPlatform> list) =>
      list.map((p) => p.name).toSet().length;
  return CrawlCapability(
    cookiesEnabled: settings != null && settings.cookiesBrowser.isNotEmpty,
    cookiesBrowser: settings?.cookiesBrowser ?? '',
    openCount: uniqNames(kCrawlOpen),
    cookiesCount: uniqNames(kCrawlCookies),
    closedCount: uniqNames(kCrawlClosed),
    open: kCrawlOpen,
    cookies: kCrawlCookies,
    closed: kCrawlClosed,
  );
}
