<p align="center"><img src="docs/icon.png" width="94" alt="拾帧应用图标"></p>

# 拾帧 · Shizhen

[English](README.en.md) · [隐私与安全](SECURITY.md) · [构建与测试](docs/BUILD.md) · [第三方组件](THIRD_PARTY.md)

把 X（Twitter）推文链接粘贴到 Mac 上，按顺序下载视频。每行显示当前进度和速度。临时中断后，拾帧会记住还没完成的任务。

**本地预览版 0.1.1**　Apple Silicon · macOS 15 起构建 · 中文界面。未公开发布，尚未完成 Developer ID 签名与 Apple 公证。

<p align="center">
  <img src="docs/light.png" width="46%" alt="浅色窗口，第三条任务正在下载">
  <img src="docs/dark.png" width="46%" alt="深色窗口，已完成和等待中的任务">
</p>

截图由实际 SwiftUI 界面配合演示数据生成，速度仅作示例。

## 第一次使用

1. 将镜像里的 **拾帧**（`拾帧.app`）拖到“应用程序”或其他可写目录。安装包内置下载组件，无需另装 Python、Homebrew 或 FFmpeg。
2. 打开应用，按 **⌘V** 粘贴一个或多个链接。空格和换行均可，重复的推文及视频序号会合并。核对列表后点 **开始下载**。
3. 点击底部保存路径即可在访达中查看成品。默认位置为 `~/Downloads/Shizhen Preview`，可用右下角的 **更改保存位置…** 更改。

## 下载过程中

- 每次处理一个视频。支持分段的来源最多使用四路连接。暂停会保留进度，删除任务或清空列表会清理相应的分段文件。
- 退出时正在下载的访客任务会在重开后继续。手动暂停的任务保持暂停。服务器不支持断点或更换了文件时，可能需要从头下载。
- 整批完成后保留已完成条目，右键任一行可 **重命名…**（下载前/下载中预设名称且不中断下载，完成后直接重命名文件）或 **在访达中显示**。
- 自动用推文内容重命名视频默认开启：能取得正文时提取前 30 字或调用系统翻译成中文，取不到时保留原名；可在菜单栏 **隐私与下载** 关闭。
- 默认先由 yt-dlp 和 gallery-dl 解析，并默认开启 **VxTwitter / FxTwitter 备用解析线路**；自动读取剪贴板默认关闭，以上三项均可在菜单栏 **隐私与下载** 自由开关。
- 备用服务限流时，界面会显示自动重试时间。保持应用运行，或稍后重新打开。点 **取消自动重试** 可停止等待。

## 使用边界

部分推文只允许登录用户观看，公开可播放也不保证能下载。登录仅供本次使用，账号可能受到平台限制。请仅保存你有权限下载的内容，遵守[平台规则](https://help.x.com/en/rules-and-policies/x-automation)。

开发者可按[本地构建说明](docs/BUILD.md)生成应用。

## 特别鸣谢

感谢 [yt-dlp 贡献者](https://github.com/yt-dlp/yt-dlp) 和 [gallery-dl 作者 Mike Fährmann](https://github.com/mikf/gallery-dl) 提供下载与解析工具，感谢 [FFmpeg 开发团队](https://ffmpeg.org/) 提供音视频处理工具，以及 [Python 社区](https://www.python.org/) 提供运行环境。也感谢 [VxTwitter](https://github.com/dylanpdx/BetterTwitFix) 与 [FxTwitter](https://github.com/FxEmbed/FxEmbed) 提供可选解析服务。

在应用菜单打开 **关于拾帧**，可离线查看全部署名、许可及第三方源码。

<img src="docs/about.png" width="420" alt="关于拾帧与特别鸣谢窗口">

## 开源许可

© 2026 Shizhen Contributors。拾帧自有代码、图标和文档采用 [MIT 许可](LICENSE)。复制或分发时请保留版权和许可声明。第三方组件适用各自的许可，详见[第三方声明](THIRD_PARTY.md)。
