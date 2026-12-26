# 拾帧 · 特别鸣谢 / Third-party notices

© 2026 Shizhen Contributors. 拾帧自有代码、图标与文档采用 MIT 许可。
MIT covers original Shizhen code, artwork and documentation. Third-party
materials retain their own notices and terms. This includes the upstream
archives bundled with the preview. No endorsement is implied.

## 下载与媒体工具 / Download and media tools

- yt-dlp 2026.12.12 · yt-dlp contributors · Unlicense for the main project
  https://github.com/yt-dlp/yt-dlp
  See yt_dlp-2026.12.12.dist-info/licenses and the upstream source for exceptions.
- gallery-dl 1.32.23 · Copyright 2014–2026 Mike Fährmann · GPL-2.0-only
  https://github.com/mikf/gallery-dl
  The unmodified command-line program runs in a separate process. Shizhen
  reads its JSON output. See gallery_dl-1.32.23.dist-info/licenses/LICENSE.
- FFmpeg 9.1 · FFmpeg developers · LGPL-2.1-or-later in this build
  https://ffmpeg.org/releases/ffmpeg-9.1.tar.xz
  This software uses code of FFmpeg licensed under the LGPLv2.1 or later.
  ffmpeg and ffprobe are separate executables using shared libraries.
  No source patches. GPL and nonfree options are disabled. See FFmpeg-LICENSE.md
  and FFmpeg-COPYING.LGPLv2.1. Sources/media.sh records the configure flags.
  To rebuild, extract Sources/ffmpeg-9.1.tar.xz under work/ and run
  bash Sources/media.sh from the parent of work/. The binaries are under
  tools/bin and the replaceable shared libraries are under tools/lib.
  Re-sign your local copy after modifying an application bundle.

## Python 运行环境 / Runtime

- CPython 3.13.18 · Python Software Foundation and contributors · PSF and
  historical licenses. Built by the Astral python-build-standalone project.
  https://github.com/astral-sh/python-build-standalone/releases/tag/20261215
  See python/licenses for original CPython and runtime dependency notices.
  This build selects the interpreter and standard library, excluding pip,
  Tk bindings and build tools. It locally signs the included Mach-O files.

## Python 依赖 / Python packages

The corresponding *.dist-info/licenses directories contain upstream notices.

- Requests 2.34.2 · Kenneth Reitz and contributors · Apache-2.0
  https://github.com/psf/requests · See also the original NOTICE.
- urllib3 2.8.1 · Andrey Petrov and contributors · MIT
  https://github.com/urllib3/urllib3
- charset-normalizer 3.5.3 · Ahmed R. TAHRI and contributors · MIT
  https://github.com/jawah/charset_normalizer
- idna 3.22 · Kim Davies and contributors · BSD-3-Clause
  https://github.com/kjd/idna
- certifi 2026.11.20 · Kenneth Reitz, certifi contributors and the Mozilla
  CA certificate project · MPL-2.0
  https://github.com/certifi/python-certifi

## 源码位置 / Source access

打开“关于拾帧”→“第三方源码”，可离线获取上述七个 Python 包及 FFmpeg 的对应版本源码。
“全部署名与许可”包含原始许可证、Requests NOTICE、构建说明和下载校验值。

In the application, use About → 第三方源码. Contents/Resources/Notices/Sources
contains the original source archives of FFmpeg and all seven Python packages.
The application also ships the Python package code in source form. The
dependencies.json manifest contains the exact download URLs and SHA-256
checksums, including the Python runtime. The standalone Shizhen source ZIP
includes this manifest and build scripts. It does not embed the downloaded archives.

## 外部服务 / Optional external services

Thanks to dylanpdx and BetterTwitFix contributors (VxTwitter) and the FxEmbed
team (FxTwitter). Service access is opt-in. Neither service is bundled.
https://github.com/dylanpdx/BetterTwitFix
https://github.com/FxEmbed/FxEmbed

拾帧是独立项目，与 X、Apple 及以上项目无官方隶属关系。
