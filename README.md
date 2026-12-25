# 视频播放器（macOS / Windows / Android）

基于 Flutter + media_kit 的跨平台本地视频播放器，一套代码由 GitHub Actions 自动构建三端安装包。

## 功能

- 点击「打开视频」选择文件，桌面端支持把视频直接拖进窗口
- 播放 / 暂停、进度拖动、音量调节、全屏
- 自动记住最近打开的 5 个视频
- 支持 MP4 / MOV / MKV / AVI 等常见本地格式（取决于系统解码器）

## 三端自动打包

| 平台 | 云端系统 | 产物 | 安装方式 |
| --- | --- | --- | --- |
| macOS | `macos-latest` | `MyMacApp.dmg` | 双击打开，拖进「应用程序」 |
| Windows | `windows-latest` | `MyMacApp-Setup.exe` | 双击安装 |
| Android | `ubuntu-latest` | `app-release.apk` | 传到手机后点击安装（需允许安装未知来源应用） |

- 推送到 `main`、提交 PR 或手动触发 Actions → 三个平台并行构建，产物在 Actions 运行页底部 **Artifacts** 分别下载。
- 推送 `v*` 标签（如 `v1.0.0`）→ 三端产物自动汇总发布到 GitHub Release。
- 仓库为 Public，GitHub Actions 免费额度不限。

## 本地开发

需要安装 Flutter SDK（3.29+）以及对应平台的构建工具（Xcode / Visual Studio / Android Studio）：

```bash
flutter pub get
flutter run
```

## 关于签名

三端均未做正式商店签名：
- macOS 未签名：首次打开若提示「无法验证开发者」，按住 Control 点击 App →「打开」。
- Windows 未签名：SmartScreen 可能提示「未知发布者」，点「更多信息」→「仍要运行」。
- Android 使用调试密钥签名：安装时允许「未知来源」即可，不适合上架 Google Play。
