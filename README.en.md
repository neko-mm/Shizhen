<p align="center"><img src="docs/icon.png" width="94" alt="Shizhen application icon"></p>

# Shizhen · 拾帧

[中文](README.md) · [Privacy](SECURITY.md) · [Build](docs/BUILD.md) · [Dependencies](THIRD_PARTY.md)

A native macOS queue for downloading videos from X (Twitter) posts. Paste several links, see progress and speed on each row, and resume interrupted transfers when the server supports it.

**Local preview 0.1.1** · Apple Silicon · macOS 15 deployment target · Chinese interface. Ad-hoc signed for testing. No public release or Apple notarization yet.

<p align="center"><img src="docs/light.png" width="46%" alt="Light appearance"><img src="docs/dark.png" width="46%" alt="Dark appearance"></p>

Screenshots show the SwiftUI view with sample data. Speeds are illustrative.

## Quick start

1. Copy **拾帧** (`拾帧.app`) from the disk image to Applications or another writable folder. The download tools are bundled.
2. Press **Command-V** to paste links separated by spaces or newlines. Check the deduplicated list, then click **开始下载** (Start).
3. Click the destination path at the bottom to open it in Finder (initially `~/Downloads/Shizhen Preview`), or use **更改保存位置…** to switch folders.

## Behavior

One video runs at a time with up to four fragments. Paused jobs keep local parts. Removing a job clears its own temporary files. Active guest downloads resume after relaunch, while manually paused jobs stay paused. A changed source or unavailable byte ranges can require a restart. Completed rows stay in the list so you can right-click to rename (even while downloading, without interrupting) or reveal files in Finder.

Shizhen automatically names new files from post text using macOS Translation for Chinese titles (on by default, toggleable under **隐私与下载**). A language download may be required. The original filename remains if naming fails.

The **隐私与下载** menu controls clipboard monitoring (off by default), VxTwitter/FxTwitter fallback resolvers (on by default), and automatic title renaming (on by default). If monitoring is on, copied links may join an active queue. Rate-limited jobs can wait and retry. **取消自动重试** cancels the timer.

Only download content you have permission to save. Login is optional and temporary. Automation may result in account restrictions under [X's rules](https://help.x.com/en/rules-and-policies/x-automation). See [privacy notes](SECURITY.md) before signing in.

## Special thanks

Thanks to the [yt-dlp contributors](https://github.com/yt-dlp/yt-dlp), [Mike Fährmann](https://github.com/mikf/gallery-dl) for gallery-dl, the [FFmpeg developers](https://ffmpeg.org/) and the [Python community](https://www.python.org/). We also thank [VxTwitter](https://github.com/dylanpdx/BetterTwitFix) and [FxTwitter](https://github.com/FxEmbed/FxEmbed) for optional resolver services. Open **关于拾帧** in the application menu for local notices and third-party sources.

## License

Copyright © 2026 Shizhen Contributors. Original code, artwork and documentation are licensed under the [MIT License](LICENSE). Keep the copyright and permission notices with copies. [Third-party terms](THIRD_PARTY.md) apply separately.
