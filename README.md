# 链接收集器（Flutter 多端客户端）

多端链接收集器：粘贴/分享链接 → 自动识别平台 → 分类管理 → 一键同步到 GitHub 私有仓库。
与 Web 版共享同一份 `links.json` 数据格式，可互相迁移、多端互通。

## 支持平台

| 平台 | 状态 | 构建环境 |
|---|---|---|
| Android | ✅ 支持 | 任意系统 + Android SDK |
| iOS | ✅ 支持 | 仅 macOS + Xcode |
| Windows | ✅ 支持（CI 自动构建） | Windows + Visual Studio |
| macOS | ✅ 支持（CI 自动构建） | 仅 macOS + Xcode |
| Linux | ✅ 支持 | Linux + 基础依赖 |
| Web | ✅ 支持 | 任意系统（`flutter build web`） |
| HarmonyOS | ⏳ 待评估 | 需第三方适配（后续阶段） |

## 获取 Windows / macOS 桌面安装包

本机（Linux）无法直接产出 Windows/macOS 安装包，已配置 GitHub Actions 自动构建：

1. 把本工程推送到 GitHub 仓库（含 `.github/workflows/build-desktop.yml`）。
2. 打开仓库 → **Actions** → 左侧 **Build Desktop** → **Run workflow**。
3. 跑完后两个 job 各生成一个产物（Artifact）：`link-collector-windows.zip` 与 `link-collector-macos.zip`，下载解压即可运行。
   - Windows：解压后运行 `link_collector.exe`。
   - macOS：解压出 `链接收集器.app`，拖入「应用程序」，右键打开（未签名应用首次需在 系统设置 → 隐私与安全性 中允许打开）。
4. 推送到 main 分支且改动涉及 `app/` 时也会自动触发构建。

> 说明：未签名应用在 Windows SmartScreen / macOS Gatekeeper 首次运行时会有安全提示，属正常现象，选择「仍要运行 / 打开」即可。

## 功能

- 添加链接：自动识别 YouTube / Bilibili / TikTok / Instagram / 抖音 / 快手 / X
- 轻量元数据：YouTube / TikTok 通过官方 oEmbed 自动获取标题与封面（其余平台手动填写）
- 分类 / 标签 / 搜索 / 归档 / 收藏管理
- 本地优先：数据存于应用文档目录 `links.json`，离线可用
- **局域网直连同步**：同一 Wi-Fi/路由器下的设备（桌面端/手机端/网页端）可绕开 GitHub 直接互相同步
- GitHub 同步：拉取 → 合并（时间戳新者胜）→ 推送，冲突自动保留最新版本
- 设置页：GitHub 配置、局域网服务/对端配置、连接测试、备份导出

## 局域网同步（同一网络设备直连）

不依赖 GitHub，两台设备连同一个 Wi-Fi/路由器即可互相同步数据：

1. 在 **设置 → 局域网同步** 中开启「本机局域网服务」（作为主机），记下显示的地址（如 `http://192.168.1.5:8731`）。
2. 另一台设备（桌面/手机/网页版）在设置中填写该地址为「对端地址」，可设置同一访问令牌加强安全。
3. 开启「启用对端同步」后，点首页「同步」按钮即走局域网直连（未配置对端时才走 GitHub）。
4. 合并规则与 GitHub 同步一致：逐条按 `updatedAt` 新者胜，删除通过已删清单传播，分类取并集。

> 提示：手机系统可能在后台杀掉 App，建议由桌面端常驻作为局域网主机；网页版只能作为客户端连接对端，无法作为主机。

## 快速开始

```bash
# 1. 安装 Flutter SDK（https://docs.flutter.dev/get-started/install）
# 2. 进入项目目录
cd app

# 3. 安装依赖
flutter pub get

# 4. 生成缺失的平台目录（若已存在则跳过）
flutter create . --platforms=android,ios,linux,macos,windows,web

# 5. 运行（选择目标平台）
flutter run -d <device-id>        # 或直接 flutter run 选择设备

# 6. 构建安装包
flutter build apk                 # Android
flutter build ios                 # iOS（需 macOS + Xcode，先 flutter build ios --no-codesign）
flutter build windows             # Windows
flutter build macos               # macOS
flutter build linux               # Linux
flutter build web                 # Web
```

## 首次使用

1. 打开应用，点「设置」。
2. 填写 GitHub 仓库所有者、仓库名、分支（默认 main）、数据文件路径（默认 links.json）。
3. 填入 **fine-grained Personal Access Token**（只授权目标仓库、Contents: Read and write）。
4. 点「测试连接」确认通过，保存设置。
5. 回到首页点右上角同步按钮完成首次同步。

> 安全提醒：令牌只保存在本机应用存储中。请勿把令牌提交到任何代码仓库。

## 与 Web 版互通

Web 版与移动/桌面端共用同一数据模型（`links.json`）与合并规则，任意一端改动后同步，
另一端同步即合并，互不覆盖。

## 测试

```bash
flutter test
```

覆盖：平台识别、同步合并规则（新增/冲突/删除/分类并集）、首页渲染冒烟。
