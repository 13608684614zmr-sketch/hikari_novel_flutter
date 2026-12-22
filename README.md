<div align="center">

  <img src="./assets/images/logo_transparent.png" alt="Hikari Novel Logo" height="220">

# Hikari Novel

  <p>基于 Flutter 构建的第三方轻小说文库（Wenku8）跨平台客户端</p>
  <p>Fork 自 <a href="https://github.com/15dd/hikari_novel_flutter">15dd/hikari_novel_flutter</a>，持续维护并针对多端阅读体验、Windows 桌面端与站点兼容性进行了深度重构与修复。</p>

  <p>
    <a href="https://github.com/13608684614zmr-sketch/hikari_novel_flutter/releases">
      <img alt="GitHub Release" src="https://img.shields.io/github/v/release/13608684614zmr-sketch/hikari_novel_flutter?include_prereleases&style=for-the-badge&color=%23408A23">
    </a>
    <a href="./LICENSE">
      <img alt="License" src="https://img.shields.io/badge/License-MIT-blue?style=for-the-badge">
    </a>
    <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.50.3-02569B?style=for-the-badge&logo=flutter&logoColor=white">
    <img alt="Platforms" src="https://img.shields.io/badge/Platforms-Android%20%7C%20iOS%20%7C%20Windows-555555?style=for-the-badge">
  </p>

</div>

---

## ✨ 主要特性与本分支改进

### 🌐 站点兼容与稳定性修复
- **全平台搜索修复（Android / iOS / Windows）**：针对 `www.wenku8.cc` 搜索在独立 HTTP 客户端下返回 `Welcome` 的问题，统一复用原生无头 WebView（Windows WebView2 / Android WebView / iOS WKWebView）加载搜索页，自动补种登录态 Cookie、忽略 iOS 单结果 302 跳转取消报错并等待 Cloudflare 过渡质询页，支持结果解析与异常一键重试。
- **全平台章节插图修复**：支持插图链接规范化、`pic.777743.xyz` → `pic.wenku8.com` 镜像自动回退、本地缓存与失败点击重试；Windows 端自动读取系统 HTTPS 代理设置。
- **登录与编码加固**：保留完整域下会话 Cookie，适配 `www.wenku8.cc` 原生 GBK 编码，修复重定向拼接与空值异常；启动时自动读取真实设备默认 WebView UA。
- **分类与排行增强**：分类页新增「全部」主题，无需先选分类即可直接按更新 / 热门 / 完结 / 动画化浏览；排行榜默认自动加载；列表支持鼠标滚轮无限自动翻页。

### 📖 阅读体验与设置系统
- **竖向滚动与横向翻页**：优化 Android 竖向阅读滑动流畅度（原生滚动物理 + 高刷适配 + 轻量边缘拉动切章）；支持单页 / 双页与仿真翻页动画。
- **桌面端极简阅读器**：去除冗杂上下顶底栏，仅保留右上角全屏按钮与底部悬浮进度条，目录、设置、快捷键、切章与听书等收纳至右键菜单。
- **可自定义快捷键**：桌面阅读器支持在弹窗内直接按键录制修改所有快捷键，冲突自动互换并持久化保存。
- **表层与阅读内双入口同步设置**：表层「设置」窗口直接内置完整阅读设置分页（常规 / 阅读与快捷键 / 阅读主题 / 听书 / 边距），采用原地内联展开式布局，合并「字体与文字颜色」「背景颜色与背景图片」，内置快捷色板与调色盘；Windows 支持通过 DirectWrite 枚举全部已安装系统字体并搜索预览，同时保留 TTF/OTF 导入。
- **离线缓存与听书**：支持批量章节离线缓存、阅读进度自动记录、评论/回复浏览以及 TTS 听书。

### 🖥️ 桌面端分栏与交互设计
- **Material Design 3**：支持明暗模式切换、自定义主题色与 Android 动态取色。
- **平滑双栏布局**：支持桌面端双栏开合过渡动画与拖拽分隔线调整比例；左侧切换任意页面自动重置右侧根路由，点击左上角返回箭头直接从双栏回到单栏；小说详情页返回箭头叠加于模糊封面左上角，下滑后书名居中显示。

---

## 📱 支持平台

| 平台 | 最低版本 | 预构建包 | 说明 |
| --- | --- | --- | --- |
| **Android** | Android 6.0+ | `*-Android-universal.apk` | 完整适配，支持高刷滚动优化、动态取色与全平台搜索/插图修复 |
| **Windows** | Windows 10 / 11 (x64) | `*-Windows-x64.zip` | 完整桌面双栏、键鼠/自定义快捷键、DirectWrite 系统字体枚举；需 Edge WebView2 运行时（Win11 默认自带） |
| **iOS / iPadOS** | iOS / iPadOS 15.0+ | `*-iOS-*.ipa` | 适配 iPhone 与 iPad 双栏，提供未签名 IPA，可侧载安装 |
| **macOS** | — | 暂未提供 | 可参考下方说明自行编译 |
| **Linux / Web** | 不支持 | — | 暂未适配 |

---

## 📦 下载与安装

前往本仓库的 [**Releases 页面**](https://github.com/13608684614zmr-sketch/hikari_novel_flutter/releases) 下载对应平台的最新安装包：

- **Android**：下载 `Hikari-Novel-*-Android-universal.apk` 直接安装即可。
- **Windows**：下载 `Hikari-Novel-*-Windows-x64.zip`，解压至任意目录后双击 `hikari_novel_flutter.exe` 运行（同一时间仅支持运行单个实例，更新覆盖前请先关闭旧窗口）。
- **iOS / iPadOS**：下载 `Hikari-Novel-*-iOS-*.ipa`，使用 **TrollStore**（iOS / iPadOS 15 推荐）或 **Sideloadly / AltStore / SideStore** 侧载安装。

---

## ⌨️ 桌面端默认快捷键

主界面与阅读器均支持键鼠快捷操作，阅读器内所有快捷键均可在「设置 → 阅读 → 快捷键设置」或阅读界面右键菜单中自定义：

| 场景 | 默认按键 | 功能 |
| --- | --- | --- |
| 主界面 | `Ctrl + K` | 打开搜索 |
| 主界面 | `Esc` | 返回上一级 / 收起右侧分栏 |
| 阅读器 | `右键菜单` | 打开目录、阅读设置、快捷键设置、切章、全屏、听书等 |
| 阅读器 | `↑` / `↓` / `Space` / `PageDown` / `PageUp` | 滚动阅读或翻页 |
| 阅读器 | `←` / `→` | 上一章 / 下一章（横向模式为翻页） |
| 阅读器 | `C` / `S` / `M` | 开关目录侧栏 / 设置侧栏 / 底部进度条 |
| 阅读器 | `Ctrl +` / `Ctrl -` | 放大 / 缩小字号 |
| 阅读器 | `F11` / `Esc` | 切换全屏 / 关闭侧栏、退出全屏或返回 |

---

## 🖼️ 界面预览

- **Windows 桌面端**
<div align="center">
  <img src="./readme/1_windows.png" width="48%" alt="Windows 首页单栏">
  <img src="./readme/2_windows.png" width="48%" alt="Windows 双栏小说详情">
  <br>
  <img src="./readme/3_windows.png" width="48%" alt="Windows 表层阅读设置">
  <img src="./readme/4_windows.png" width="48%" alt="Windows 系统字体与主题调色板">
</div>

- **手机端**
<div align="center">
  <img src="./readme/1.jpg" width="30%" alt="Mobile Screenshot 1">
  <img src="./readme/2.jpg" width="30%" alt="Mobile Screenshot 2">
  <img src="./readme/3.jpg" width="30%" alt="Mobile Screenshot 3">
</div>

- **平板 / 宽屏端**
<div align="center">
  <img src="./readme/1_tablet.png" width="80%" alt="Tablet Screenshot 1">
  <img src="./readme/2_tablet.png" width="80%" alt="Tablet Screenshot 2">
</div>

---

## 💻 本地编译与自动化发布

### 环境要求
- Flutter `3.50.3`（Dart SDK `^3.12.2`）
- **Android**：JDK 21 + Android SDK
- **Windows**：Visual Studio Build Tools（含「使用 C++ 的桌面开发」与 Windows 11 SDK）+ NuGet
- **iOS**：macOS + Xcode + CocoaPods

### 常用命令
```bash
# 1. 拉取依赖
flutter pub get

# 2. 运行全部单元与组件测试
flutter test

# 3. 编译各平台 Release 包
flutter build apk --release                 # Android 通用 APK
flutter build windows --release             # Windows x64 Release
flutter build ios --release --no-codesign   # iOS / iPadOS 未签名包
```

### GitHub Actions 自动构建
仓库已配置 [`.github/workflows/build.yml`](./.github/workflows/build.yml)：
- 推送 `v*` 标签（例如 `v0.5.0-beta.2-build17`）会自动并行构建 **Android APK**、**iOS 未签名 IPA** 与 **Windows x64 ZIP** 并发布至 GitHub Release；
- 也支持在 Actions 页面通过 `workflow_dispatch` 按需选择单个或多个平台单独构建。

---

## 📣 声明与致谢

- 本项目基于 [15dd/hikari_novel_flutter](https://github.com/15dd/hikari_novel_flutter) 以 [MIT License](./LICENSE) 开源协议进行二次开发与维护，版权归原作者及各贡献者所有。
- 本项目仅用于个人学习、技术研究与自用测试，所用接口均来源于轻小说文库公开网页，不提供任何破解或付费绕过功能，与轻小说文库官方无任何关联。
- 请低调自用，勿在公共社区大范围传播分发安装包。

### 上游参考项目
- [15dd/hikari_novel_flutter](https://github.com/15dd/hikari_novel_flutter)（上游原项目）
- [flutter_dmzj](https://github.com/xiaoyaocz/flutter_dmzj) · [venera](https://github.com/venera-app/venera) · [mihon](https://github.com/mihonapp/mihon) · [mikan_flutter](https://github.com/iota9star/mikan_flutter) · [pilipala](https://github.com/guozhigq/pilipala) · [PiliPalaX](https://github.com/orz12/PiliPalaX) · [PiliPlus](https://github.com/bggRGjQaUbCoE/PiliPlus)
