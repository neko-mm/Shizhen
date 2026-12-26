import SwiftUI

struct AboutShizhen: View {
  @Environment(\.dismiss) private var dismiss
  private let version =
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.1"
  private let credits = [
    ("yt-dlp", "yt-dlp 贡献者", "Unlicense", "https://github.com/yt-dlp/yt-dlp"),
    ("gallery-dl", "Mike Fährmann", "GPL-2.0-only", "https://github.com/mikf/gallery-dl"),
    ("FFmpeg", "FFmpeg 开发团队", "LGPL-2.1+", "https://ffmpeg.org/"),
    ("Python", "Python Software Foundation", "PSF", "https://www.python.org/"),
  ]
  private func open(_ name: String) {
    guard let base = Bundle.main.resourceURL else { return }
    NSWorkspace.shared.open(base.appendingPathComponent("Notices").appendingPathComponent(name))
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(spacing: 12) {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 68, height: 68)
        VStack(alignment: .leading, spacing: 5) {
          Text("拾帧").font(.title.bold())
          Text("版本 \(version)  ·  macOS 视频下载工具").foregroundStyle(.secondary)
        }
        Spacer()
        Button("完成") { dismiss() }.keyboardShortcut(.defaultAction)
      }
      Divider()
      Text("特别鸣谢").font(.headline)
      Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 10) {
        ForEach(credits, id: \.0) { item in
          GridRow {
            Link(item.0, destination: URL(string: item.3)!)
            Text(item.1)
            Text(item.2).foregroundStyle(.secondary)
          }
        }
      }
      HStack(spacing: 8) {
        Text("可选解析服务").foregroundStyle(.secondary)
        Link("VxTwitter", destination: URL(string: "https://github.com/dylanpdx/BetterTwitFix")!)
        Link("FxTwitter", destination: URL(string: "https://github.com/FxEmbed/FxEmbed")!)
      }
      Divider()
      Text("© 2026 Shizhen Contributors").font(.subheadline.weight(.medium))
      Text("拾帧自有代码采用 MIT 许可。第三方组件保留各自的版权与许可。").font(.callout).foregroundStyle(.secondary).fixedSize(
        horizontal: false, vertical: true)
      HStack {
        Button("MIT 许可") { open("LICENSE.txt") }
        Button("全部署名与许可") { open("") }
        Button("第三方源码") { open("Sources") }
      }
    }.padding(22).frame(width: 470)
  }
}
