import SwiftUI
import Translation

final class Downloader: ObservableObject {
  @Published var links = [String]()
  @Published var draft = "" {
    didSet {
      guard !isInternalDraftUpdate, !busy else { return }
      if draft.count - oldValue.count > 8 {
        let found = Self.links(draft)
        if !found.isEmpty {
          isInternalDraftUpdate = true
          draft = ""
          isInternalDraftUpdate = false
          addLinks(found, emptyFeedback: false)
        }
      }
    }
  }
  @Published var autoPaste = false { didSet { prefs.set(autoPaste, forKey: "autoPaste") } }
  @Published var mirrors = true { didSet { prefs.set(mirrors, forKey: "mirrors") } }
  @Published var autoRename = true { didSet { prefs.set(autoRename, forKey: "autoRename") } }
  @Published var showAbout = false
  @Published var busy = false
  @Published var success = false
  @Published var speed = ""
  @Published var retryDate: Date?
  @Published var paused = false
  @Published var progress: Double?
  @Published var status = "粘贴推文链接即可加入队列"
  @Published var presentLogin = false
  @Published var session = [String: String]()
  @Published var failed = [String]()
  @Published var completed = Set<String>()
  @Published var savedFiles = [String: URL]()
  @Published var customNames = [String: String]()
  @Published private(set) var folder: URL

  var restored = false, leaving = false, quitPending = false, needsLogin = false
  var onTitle: ((String, URL, String) -> Void)?
  var task: Process?, stopped = false, change = -1
  var queue = [String]()
  @Published var index = 0
  private var isInternalDraftUpdate = false
  private var keyMonitor: Any?

  static let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
    .appendingPathComponent("Shizhen Preview")
  let prefs: UserDefaults

  init(prefs: UserDefaults = .standard) {
    self.prefs = prefs
    folder = prefs.url(forKey: "destination") ?? Self.downloads
    autoPaste = prefs.bool(forKey: "autoPaste")
    mirrors = prefs.object(forKey: "mirrors") as? Bool ?? true
    autoRename = prefs.object(forKey: "autoRename") as? Bool ?? true
    keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      guard let self else { return event }
      return self.handleKeyDown(event)
    }
  }

  deinit {
    if let monitor = keyMonitor {
      NSEvent.removeMonitor(monitor)
    }
  }

  private func handleKeyDown(_ event: NSEvent) -> NSEvent? {
    let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
    guard flags == .command,
      event.charactersIgnoringModifiers?.lowercased() == "v",
      !presentLogin,
      NSApp.keyWindow?.attachedSheet == nil,
      !(NSApp.keyWindow is NSPanel)
    else {
      return event
    }
    let boardString = NSPasteboard.general.string(forType: .string) ?? ""
    if !Self.links(boardString).isEmpty {
      paste(false)
      return nil
    }
    if NSApp.keyWindow?.firstResponder is NSTextView {
      return event
    }
    paste(false)
    return nil
  }

  func showFolder() {
    if folder == Self.downloads {
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    if !NSWorkspace.shared.open(folder) { status = "无法打开文件夹，请更改保存位置" }
  }

  func chooseFolder() {
    guard !busy else { return }
    let panel = NSOpenPanel()
    panel.canChooseFiles = false
    panel.canChooseDirectories = true
    panel.canCreateDirectories = true
    panel.allowsMultipleSelection = false
    panel.directoryURL = folder
    panel.prompt = "保存到这里"
    panel.title = "选择视频保存位置"
    if panel.runModal() == .OK, let dir = panel.url { setFolder(dir) }
  }

  func writable(_ dir: URL) -> Bool {
    var directory: ObjCBool = false
    return FileManager.default.fileExists(atPath: dir.path, isDirectory: &directory)
      && directory.boolValue
      && FileManager.default.isWritableFile(atPath: dir.path)
  }

  func setFolder(_ dir: URL) {
    guard !busy else { return }
    guard writable(dir) else {
      status = "无法写入该文件夹，请重新选择"
      return
    }
    folder = dir
    prefs.set(dir, forKey: "destination")
    success = false
    status = "新下载的视频将保存到所选文件夹"
  }

  static let pattern = try! NSRegularExpression(
    pattern:
      #"(?i)https?://(?:(?:www|mobile|m)\.)?(?:twitter|x)\.com/(?:[a-z0-9_]+|i/web)/status(?:es)?/([0-9]+)(/video/[0-9]+)?"#
  )

  static func links(_ s: String) -> [String] {
    var seen = Set<String>()
    return pattern.matches(in: s, range: NSRange(s.startIndex..., in: s)).compactMap { m in
      let id = (s as NSString).substring(
        with: NSRange(
          location: m.range(at: 1).location, length: NSMaxRange(m.range) - m.range(at: 1).location))
      return seen.insert(id).inserted ? (s as NSString).substring(with: m.range) : nil
    }
  }

  func revealFile(for link: String) {
    guard let file = savedFiles[link], FileManager.default.fileExists(atPath: file.path) else {
      showFolder()
      return
    }
    NSWorkspace.shared.activateFileViewerSelecting([file])
  }

  func currentDisplayName(for link: String) -> String {
    if let file = savedFiles[link], FileManager.default.fileExists(atPath: file.path) {
      return file.deletingPathExtension().lastPathComponent
    }
    return customNames[link] ?? ""
  }

  func setCustomName(_ raw: String, for link: String) {
    let cleaned = Titles.sanitizeFilename(raw)
    if let file = savedFiles[link], FileManager.default.fileExists(atPath: file.path) {
      guard !cleaned.isEmpty else {
        status = "文件名不能为空"
        return
      }
      if let dst = Titles.renameCustom(file, cleaned) {
        savedFiles[link] = dst
        customNames[link] = dst.deletingPathExtension().lastPathComponent
        status = "已重命名为「\(dst.lastPathComponent)」"
      } else {
        status = "重命名失败，请检查文件名或权限"
      }
      return
    }
    if cleaned.isEmpty {
      customNames.removeValue(forKey: link)
      status = "已清除预设文件名"
    } else {
      customNames[link] = cleaned
      status = "下载完成后将保存为「\(cleaned)」"
    }
  }

  var count: Int { links.count }

  @discardableResult
  func addLinks(_ items: [String], replace: Bool = false, emptyFeedback: Bool = true) -> Bool {
    defer { if !leaving { checkpoint() } }
    guard !items.isEmpty else {
      if emptyFeedback {
        success = false
        status = "未识别到推文链接"
      }
      return false
    }
    let base = replace ? [] : links
    let merged = Self.links((base + items).joined(separator: "\n"))
    if merged != links {
      let addedCount = max(0, merged.count - base.count)
      links = merged
      if replace {
        let valid = Set(merged)
        completed = completed.intersection(valid)
        savedFiles = savedFiles.filter { valid.contains($0.key) }
        customNames = customNames.filter { valid.contains($0.key) }
      }
      if busy || paused {
        let queued = Set(queue)
        let extra = merged.filter { !queued.contains($0) && !completed.contains($0) }
        if !extra.isEmpty { queue.append(contentsOf: extra) }
        return true
      }
      paused = false
      success = false
      failed.removeAll { !merged.contains($0) }
      queue = []
      index = 0
      status =
        replace
        ? "已识别 \(merged.count) 条链接"
        : (addedCount > 0 ? "已添加 \(addedCount) 条链接，共 \(links.count) 条" : "准备就绪")
    } else {
      status = "链接已在列表中（已自动去重）"
    }
    return true
  }

  func commitDraft(silent: Bool = false) {
    guard !busy else { return }
    let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    let items = Self.links(trimmed)
    guard !items.isEmpty else {
      if !silent {
        success = false
        status = "未识别到有效的推文链接"
      }
      return
    }
    isInternalDraftUpdate = true
    draft = ""
    isInternalDraftUpdate = false
    addLinks(items, emptyFeedback: !silent)
  }

  func removeLink(at idx: Int, trashFile: Bool = false) {
    defer { if !leaving { checkpoint() } }
    guard !busy, links.indices.contains(idx) else { return }
    let removed = links[idx]
    var trashed = false
    var trashFailed = false
    if trashFile, let file = savedFiles[removed], FileManager.default.fileExists(atPath: file.path)
    {
      do {
        try FileManager.default.trashItem(at: file, resultingItemURL: nil)
        trashed = true
      } catch {
        trashFailed = true
      }
    }
    let cleaned = discard(removed)
    links.remove(at: idx)
    completed.remove(removed)
    savedFiles.removeValue(forKey: removed)
    customNames.removeValue(forKey: removed)
    if retryDate != nil && queue.indices.contains(index) && queue[index] != removed {
      if let qIdx = queue.firstIndex(of: removed) {
        queue.remove(at: qIdx)
        if qIdx < index { index -= 1 }
      }
      failed.removeAll { !links.contains($0) }
      return
    }
    retryDate = nil
    if links.isEmpty { needsLogin = false }
    paused = false
    success = false
    queue = []
    index = 0
    failed.removeAll { !links.contains($0) }
    if trashed {
      status = "已移除并将视频移到废纸篓"
    } else if trashFailed {
      status = "已从列表移除，但未能将视频移到废纸篓"
    } else {
      status = links.isEmpty ? "粘贴推文链接即可加入队列" : "准备就绪"
    }
    if !cleaned { status = "链接已删除，部分临时文件未能清理" }
  }

  func clearLinks() {
    defer { if !leaving { checkpoint() } }
    guard !busy else { return }
    needsLogin = false
    retryDate = nil
    let cleaned = links.map { discard($0) }.allSatisfy { $0 }
    links = []
    completed.removeAll()
    savedFiles.removeAll()
    customNames.removeAll()
    isInternalDraftUpdate = true
    draft = ""
    isInternalDraftUpdate = false
    paused = false
    success = false
    failed = []
    queue = []
    index = 0
    status = cleaned ? "已清空链接列表" : "列表已清空，部分临时文件未能清理"
  }

  func paste(_ auto: Bool, board: NSPasteboard = .general) {
    guard !auto || (autoPaste && change != board.changeCount) else { return }
    change = board.changeCount
    guard !presentLogin else { return }
    let items = Self.links(board.string(forType: .string) ?? "")
    if !items.isEmpty {
      addLinks(items, emptyFeedback: false)
    } else if !auto {
      success = false
      status = "剪贴板里没有推文链接"
    }
  }

  func paste() { paste(false) }

  func cancel() {
    defer { if !leaving { checkpoint() } }
    stopped = true
    task?.interrupt()
    status = "正在暂停…"
  }

  func start(commitInput: Bool = true) {
    defer { if !leaving { checkpoint() } }
    retryDate = nil
    if needsLogin && session.isEmpty {
      status = "请先登录 X 后继续，或清空队列"
      return
    }
    needsLogin = false
    if paused && !busy {
      paused = false
      busy = true
      stopped = false
      next()
      return
    }
    guard !busy else { return }
    if commitInput {
      commitDraft(silent: true)
    }
    success = false
    queue = links.filter { !completed.contains($0) }
    guard !queue.isEmpty else {
      if !links.isEmpty {
        success = failed.isEmpty
        status = "当前列表已全部下载完成"
      } else {
        status =
          draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "请粘贴推文链接" : "未识别到有效的推文链接"
      }
      return
    }
    failed.removeAll { queue.contains($0) }
    index = 0
    stopped = false
    busy = true
    next()
  }

  func retry() {
    guard !busy, !failed.isEmpty else { return }
    let toRetry = failed
    failed = []
    queue = toRetry
    index = 0
    paused = false
    success = false
    stopped = false
    busy = true
    next()
  }

  enum Source: String, CaseIterable {
    case primary, gallery, vx, fx
    var name: String {
      switch self {
      case .primary: return "yt-dlp"
      case .gallery: return "gallery-dl"
      case .vx: return "VxTwitter"
      case .fx: return "FxTwitter"
      }
    }
    var following: Source? {
      switch self {
      case .primary: return .gallery
      case .gallery: return .vx
      case .vx: return .fx
      case .fx: return nil
      }
    }
  }
  func deadline(_ source: Source) -> Date {
    Date(timeIntervalSince1970: prefs.double(forKey: source.rawValue + ".until"))
  }
  func advance(_ source: Source) -> Bool {
    if !mirrors && source != .primary { return false }
    if let following = source.following {
      next(source: following)
      return true
    }
    if let date = [deadline(.vx), deadline(.fx)].filter({ $0 > Date() }).min() {
      limited(until: date)
      return true
    }
    return false
  }
  func next(source: Source = .primary) {
    let backup = source != .primary
    defer { if !leaving { checkpoint() } }
    guard index < queue.count && !stopped else {
      let succeeded = index - failed.count
      paused = stopped
      busy = false
      if !stopped { progress = nil }
      speed = ""
      success = !stopped && failed.isEmpty
      status = (stopped ? "已暂停 · " : "完成 · ") + "成功 \(succeeded) 条，失败 \(failed.count) 条"
      if !stopped {
        if failed.isEmpty {
          isInternalDraftUpdate = true
          draft = ""
          isInternalDraftUpdate = false
        }
      }
      return
    }
    if folder == Self.downloads {
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    guard writable(folder) else {
      busy = false
      progress = nil
      status = "保存位置不可用，请重新选择"
      return
    }
    let s = queue[index]
    guard let temp = try? staging(s) else {
      busy = false
      status = "无法创建下载临时目录"
      return
    }
    let prefix = "第 \(index + 1)/\(queue.count) 条 · "
    let p = Process()
    let pipe = Pipe()
    guard let resources = Bundle.main.resourceURL else {
      busy = false
      status = "找不到内置组件"
      return
    }
    let tools = resources.appendingPathComponent("tools/bin")
    p.executableURL = resources.appendingPathComponent("python/bin/python3.13")
    p.environment = [
      "PATH": tools.path + ":/usr/bin:/bin", "HOME": temp.path, "XDG_CACHE_HOME": temp.path,
      "LANG": "en_US.UTF-8",
      "SSL_CERT_FILE": resources.appendingPathComponent(
        "python/lib/python3.13/site-packages/certifi/cacert.pem"
      ).path,
    ]
    p.currentDirectoryURL = temp
    p.arguments = [
      "--ignore-config", "--no-overwrites", "--continue", "--concurrent-fragments", "4",
      "--progress-delta", "0.5", "--newline", "--no-color", "--socket-timeout", "15", "--retries",
      "2", "--progress-template", "download:P%(progress._percent_str)s|%(progress.speed)s",
      "--print", "after_move:TITLE%(description,title)j", "--print", "after_move:FILE%(filepath)s",
      "--no-simulate", "--progress", "-P", folder.path, "-P", "temp:" + temp.path, "-o",
      "X_%(uploader_id)s_%(id)s.%(ext)s", "--", s,
    ]
    let input = Pipe()
    let authenticated = !session.isEmpty && !backup
    if backup {
      if deadline(source) > Date(), advance(source) { return }
      guard let helper = Bundle.main.path(forResource: "guest", ofType: "py") else {
        busy = false
        status = "无法启动备用下载"
        return
      }
      p.arguments = ["-I", "-B", helper, s, folder.path, temp.path, source.rawValue]
    }
    if authenticated {
      guard let script = Bundle.main.path(forResource: "session", ofType: "py") else {
        busy = false
        status = "找不到登录下载组件"
        return
      }
      p.arguments =
        ["-I", "-B", script, "--no-plugin-dirs", "--no-cache-dir"] + (p.arguments ?? [])
      p.standardInput = input
    }
    if !backup && !authenticated {
      p.arguments =
        ["-I", "-B", "-m", "yt_dlp", "--no-plugin-dirs", "--no-cache-dir"] + (p.arguments ?? [])
    }
    p.standardOutput = pipe
    p.standardError = pipe
    let destination = folder.standardizedFileURL
    let existing = Set((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
    do { try p.run() } catch {
      busy = false
      status = "无法启动下载组件"
      return
    }
    if authenticated {
      do {
        try input.fileHandleForWriting.write(
          contentsOf: JSONSerialization.data(withJSONObject: session))
      } catch { p.terminate() }
      try? input.fileHandleForWriting.close()
    }
    speed = ""
    task = p
    busy = true
    stopped = false
    progress = nil
    status = prefix + (backup ? "正在尝试 \(source.name) 免登录下载…" : "正在获取视频…")
    DispatchQueue.global().async {
      var buffer = Data()
      var saved = false
      var err = ""
      var caption = ""
      while true {
        let chunk = pipe.fileHandleForReading.availableData
        if chunk.isEmpty { break }
        buffer.append(chunk)
        while let end = buffer.firstIndex(of: 10) {
          let line = String(decoding: buffer[..<end], as: UTF8.self)
          buffer.removeSubrange(...end)
          if line.hasPrefix("TITLE") {
            caption =
              (try? JSONDecoder().decode(String.self, from: Data(line.dropFirst(5).utf8))) ?? ""
          }
          if line.hasPrefix("FILE") {
            let file = URL(fileURLWithPath: String(line.dropFirst(4))).standardizedFileURL
            if FileManager.default.fileExists(atPath: file.path) {
              saved = true
              let isNewFile =
                !existing.contains(file.lastPathComponent)
                && file.deletingLastPathComponent().path == destination.path
              let text = caption
              DispatchQueue.main.async {
                self.savedFiles[s] = file
                if let custom = self.customNames[s], !custom.isEmpty {
                  if let dst = Titles.renameCustom(file, custom) {
                    self.savedFiles[s] = dst
                  }
                } else if self.autoRename && isNewFile
                  && file.lastPathComponent.hasPrefix("X_") && !text.isEmpty
                {
                  self.onTitle?(s, file, text)
                }
              }
            }
            caption = ""
          }
          if line.contains("ERROR:") { err = line }
          if line.first == "P" {
            let parts = line.dropFirst().components(separatedBy: "|")
            let percent = Double(
              parts[0].trimmingCharacters(in: CharacterSet(charactersIn: " %\r")))
            let rate = parts.count > 1 ? Double(parts[1]) : nil
            DispatchQueue.main.async {
              guard !self.stopped else { return }
              self.progress = percent.map { $0 / 100 }
              if let r = rate, r.isFinite {
                self.speed =
                  r >= 1_048_576
                  ? String(format: "%.2f MB/s", r / 1_048_576)
                  : String(format: "%.1f KB/s", r / 1024)
              }
              self.status =
                "第 \(self.index+1)/\(self.queue.count) 条 · "
                + ((percent ?? 0) >= 100 ? "正在保存…" : "正在下载")
            }
          }
        }
      }
      p.waitUntilExit()
      let ok = saved && p.terminationStatus == 0
      let failure: String
      let e = err.lowercased()
      if backup && e.contains("guest unavailable") {
        failure = "已启用的线路均未成功，请检查原帖或稍后重试"
      } else if e.contains("guest notfound") {
        failure = "备用服务没有找到该帖的视频"
      } else if e.contains("guest http") {
        failure = "视频源请求失败 · HTTP " + String(e.suffix(3))
      } else if e.contains("permission") || e.contains("not permitted") {
        failure = "请允许访问所选文件夹或更改保存位置"
      } else if e.contains("login") || e.contains("nsfw") {
        failure = "X 要求登录后才能查看这条视频"
      } else if e.contains("no video could") || e.contains("unavailable")
        || e.contains("no video formats")
      {
        failure = authenticated ? "登录后仍无法获取视频，请确认账号可访问原帖" : "访客无法获取视频，可尝试登录 X"
      } else if e.contains("timed out") || e.contains("connection") {
        failure = "连接 X 失败，请检查网络后重试"
      } else if e.contains("http error") {
        failure = "视频请求被拒绝或服务暂时不可用"
      } else {
        failure = "下载失败，请稍后重试"
      }
      DispatchQueue.main.async {
        self.task = nil
        if self.leaving || self.quitPending {
          if ok {
            self.discard(s)
            self.index += 1
            self.progress = nil
          }
          self.checkpoint()
          self.prefs.synchronize()
          if self.quitPending { NSApp.reply(toApplicationShouldTerminate: true) }
          return
        }
        if backup && !self.stopped && e.hasPrefix("error: sourcelimit "),
          let seconds = Double(e.split(separator: " ").last ?? "")
        {
          let date = Date().addingTimeInterval(max(5, seconds))
          self.prefs.set(date.timeIntervalSince1970, forKey: source.rawValue + ".until")
        }
        if ok {
          self.discard(s)
          self.completed.insert(s)
          self.failed.removeAll { $0 == s }
        }
        if !authenticated && !ok && !saved && !self.stopped
          && !["permission", "not permitted", "no space left", "read-only file system"].contains(
            where: e.contains)
        {
          if self.advance(source) { return }
        }
        if !self.stopped {
          if !ok { self.failed.append(s) }
          self.index += 1
        }
        if authenticated && !ok
          && (e.contains("429") || e.contains("rate limit") || e.contains("401")
            || e.contains("403"))
        {
          self.links = self.failed + Array(self.queue.dropFirst(self.index))
          self.busy = false
          self.progress = nil
          self.checkpoint()
          self.status = "访问受限，已停止队列，请稍后再试"
          return
        }
        self.next()
        if !ok && !self.stopped && self.queue.count == 1 {
          self.status = saved ? "部分视频已保存" : failure
        }
      }
    }
  }
}
