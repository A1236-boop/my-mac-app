# MyMacApp（视频播放器）

原生 SwiftUI + AVKit 的 macOS 本地视频播放器，配套 GitHub Actions 云端自动打包。

## 功能

- 点击「打开视频」或直接把视频文件拖进窗口播放
- 支持播放 / 暂停、进度拖动、音量调节、全屏（AVKit 原生控制条）
- 自动记住最近打开的 5 个视频，一键续看
- 支持 MP4 / MOV / M4V 等 macOS 原生可播放格式

## 工作方式

- 推送到 `main` 分支、提交 PR 或手动触发 Actions → 云端执行 `xcodebuild` 构建并生成 `MyMacApp.dmg`，在 Actions 页面 **Artifacts** 中下载。
- 推送 `v*` 标签（如 `v1.0.0`）→ 除 Artifact 外还会自动创建 GitHub Release 并附带 DMG。

## 本地开发

本机需要安装完整 Xcode（当前电脑仅安装了 Command Line Tools，云端构建不受影响）：

```bash
open MyMacApp.xcodeproj
```

## 关于签名

云端默认使用 `CODE_SIGNING_ALLOWED=NO` 构建未签名包，无需付费 Apple Developer 账号，开箱即用。首次打开时 macOS 可能提示「无法验证开发者」，执行以下命令或使用右键「打开」即可：

```bash
xattr -cr /Applications/MyMacApp.app
```

如需正式分发（签名 + 公证），在 GitHub 仓库 Settings → Secrets and variables → Actions 配置 `MACOS_CERTIFICATE`、`MACOS_CERTIFICATE_PWD`、`MACOS_KEYCHAIN_PWD` 等凭据后，可在 workflow 中扩展签名与 `xcrun notarytool` 步骤。
