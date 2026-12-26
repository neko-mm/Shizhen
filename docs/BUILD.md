# Local build · 本地构建

Build on Apple Silicon macOS with recent Xcode Command Line Tools (Swift 6 and macOS 15+ SDK), Python 3.10+, curl, tar with zstd support, make, codesign and hdiutil. The tested host ran macOS 27.2.1. The deployment target alone does not prove compatibility on earlier releases.

在项目根目录执行以下命令。首次构建会下载依赖，需要网络和编译工具。普通用户使用打包好的应用时无需执行。

~~~sh
bash scripts/test.sh
python3 scripts/build.py
bash scripts/package.sh
~~~

- The application is built in **work/Shizhen Preview.app**. The disk image is written to **dist/**. These folders are ignored by Git. Nothing installs into Applications or contacts a Git remote.
- The build downloads only pinned archives and wheels from dependencies.json, verifies their SHA-256 values, extracts the standalone Python distribution, compiles FFmpeg from source and signs locally. To reproduce from scratch use a fresh copy of the source tree. The media build reuses existing binaries in work/ffmpeg-9.1. Use a fresh build after changing the configuration.
- Run **bash scripts/test.sh --screenshots** to regenerate the light and dark views with synthetic data. Tests require a macOS GUI session and do not require an X account.
- To rebuild the icon, create work/Frame.iconset, change directory to work, run **swift ../scripts/icon.swift** and then **iconutil -c icns Frame.iconset -o ../Resources/Frame.icns**.
- A local ad-hoc signature is used. This process does not sign with a developer identity, upload for notarization, or install a release.

## Code map

| Location | Responsibility |
|---|---|
| Sources/FrameApp.swift, Panel.swift | Window lifecycle, opt-in preferences, queue rows |
| Sources/App.swift | Link parsing, sequential queue, child processes, fallback policy |
| Sources/Parts.swift, Queue.swift | Task-owned files, pause, persistence and retry |
| Sources/Login.swift, Titles.swift | Ephemeral web session, local naming and translation |
| Resources/guest.py, session.py | Guest resolvers, ranged transfer, authenticated yt-dlp adapter |
| tests/ | Isolated queue tests, transfer fixtures and screenshot rendering |

## Before a public build

Use a clean build tree. Confirm dependency licenses, source availability and attribution. Verify the signed application from the final disk image, including nested executable signatures. Do not include developer keys, queue data, sample downloads or login credentials in the project.

## License checks and source archive

Run **python3 tests/notices.py "work/Shizhen Preview.app"** to check the MIT text, license directories, original Requests NOTICE and all eight source archive hashes. Run **python3 scripts/source.py** after packaging to generate the first-party source ZIP and print SHA-256 digests. Versioned third-party source archives are in the application under Contents/Resources/Notices/Sources. The source ZIP includes the pinned URLs and checksums. Keep this set synchronized when updating dependencies.
