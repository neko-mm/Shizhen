import SwiftUI

@main struct Smoke {
  @MainActor static func main() throws {
    let app = NSApplication.shared
    let key = "shizhen-tests-" + UUID().uuidString
    let prefs = UserDefaults(suiteName: key)!
    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent(key)
    try fm.createDirectory(at: root, withIntermediateDirectories: false)
    defer {
      prefs.removePersistentDomain(forName: key)
      try? fm.removeItem(at: root)
    }
    let links = ["northwind", "orbit_notes", "rain_studio", "streetfilm", "harbor"].enumerated().map
    { "https://x.com/\($0.element)/status/1000\($0.offset)" }
    let m = Downloader(prefs: prefs)
    assert(m.mirrors && m.autoRename && !m.autoPaste && m.session.isEmpty)
    m.mirrors = false
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    board.setString(links[0], forType: .string)
    m.paste(true, board: board)
    assert(m.links.isEmpty)
    m.paste(false, board: board)
    m.addLinks(links)
    assert(m.links == links)
    assert(Downloader.links("https://example.org/status/1").isEmpty)
    assert(!m.advance(.gallery))
    m.setFolder(root)
    let dir = try m.staging(links[0])
    let file = root.appendingPathComponent("X_sample.mp4")
    try Data([1]).write(to: file)
    m.removeLink(at: 0)
    assert(!fm.fileExists(atPath: dir.path) && fm.fileExists(atPath: file.path))
    Titles.rename(file, "灯塔 🌊 #旅行 https://example.org")
    let renamed = root.appendingPathComponent("灯塔.mp4")
    assert(fm.fileExists(atPath: renamed.path))
    let customRenamed = Titles.renameCustom(renamed, "自定义名称")
    assert(customRenamed?.lastPathComponent == "自定义名称.mp4")
    m.queue = m.links
    m.index = 1
    m.busy = true
    m.progress = 0.45
    m.session = ["test": "not-a-real-session"]
    m.closing()
    let state = prefs.data(forKey: "resume.v1")!
    assert(!String(decoding: state, as: UTF8.self).contains("not-a-real-session"))
    let restored = Downloader(prefs: prefs)
    restored.restore()
    assert(
      restored.paused && restored.needsLogin && !restored.busy
        && restored.links == Array(links.dropFirst(2)))
    restored.clearLinks()
    assert(prefs.data(forKey: "resume.v1") == nil)
    let waiter = Downloader(prefs: prefs)
    waiter.addLinks(links)
    waiter.queue = links
    waiter.limited(until: Date().addingTimeInterval(600))
    let retry = Downloader(prefs: prefs)
    retry.restore()
    assert(retry.retryDate != nil && retry.paused && !retry.busy)
    retry.cancelRetry()
    retry.checkRetry()
    assert(!retry.busy)
    retry.clearLinks()
    print("PASS: privacy, links, cleanup, naming, login isolation, restore, retry")
    guard CommandLine.arguments.contains("--screenshots") else { return }
    for dark in [false, true] {
      prefs.removeObject(forKey: "destination")
      let sample = Downloader(prefs: prefs)
      sample.links = links
      sample.queue = links
      sample.completed = Set(links.prefix(2))
      sample.index = 2
      sample.busy = true
      sample.progress = 0.68
      sample.speed = "6.24 MB/s"
      sample.status = "第 3/5 条 · 正在下载"
      app.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
      let view = NSHostingView(
        rootView: Panel(model: sample).environment(\.colorScheme, dark ? .dark : .light))
      view.frame = NSRect(origin: .zero, size: view.fittingSize)
      let window = NSWindow(
        contentRect: view.frame, styleMask: [.borderless], backing: .buffered, defer: false)
      window.contentView = view
      window.layoutIfNeeded()
      RunLoop.main.run(until: Date().addingTimeInterval(0.4))
      let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: 1040, pixelsHigh: 1080, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
      rep.size = view.bounds.size
      view.cacheDisplay(in: view.bounds, to: rep)
      try rep.representation(using: .png, properties: [:])!.write(
        to: URL(fileURLWithPath: dark ? "docs/dark.png" : "docs/light.png"))
    }
  }
}
