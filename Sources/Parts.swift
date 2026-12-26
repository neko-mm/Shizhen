import Foundation

extension Downloader {
  private func partKey(_ link: String) -> String? {
    guard let m = Self.pattern.firstMatch(in: link, range: NSRange(link.startIndex..., in: link))
    else { return nil }
    let id = (link as NSString).substring(with: m.range(at: 1))
    let video =
      m.range(at: 2).location == NSNotFound
      ? "all"
      : String((link as NSString).substring(with: m.range(at: 2)).split(separator: "/").last!)
    return "parts.\(id).\(video)"
  }
  func staging(_ link: String) throws -> URL {
    guard let key = partKey(link) else { throw CocoaError(.fileWriteInvalidFileName) }
    let fm = FileManager.default
    var paths = prefs.stringArray(forKey: key) ?? []
    for s in paths {
      let dir = URL(fileURLWithPath: s)
      if dir.deletingLastPathComponent().standardizedFileURL.path == folder.standardizedFileURL.path
        && owned(dir, key)
      {
        return dir
      }
    }
    let dir = folder.appendingPathComponent(".frame-job-" + UUID().uuidString)
    try fm.createDirectory(
      at: dir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    try Data(key.utf8).write(to: dir.appendingPathComponent(".owner"), options: .withoutOverwriting)
    paths.append(dir.path)
    prefs.set(paths, forKey: key)
    return dir
  }
  private func owned(_ dir: URL, _ key: String) -> Bool {
    let info = try? dir.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey])
    return dir.lastPathComponent.hasPrefix(".frame-job-")
      && UUID(uuidString: String(dir.lastPathComponent.dropFirst(11))) != nil
      && info?.isSymbolicLink == false && info?.isDirectory == true
      && (try? Data(contentsOf: dir.appendingPathComponent(".owner"))) == Data(key.utf8)
  }
  @discardableResult func discard(_ link: String) -> Bool {
    guard let key = partKey(link) else { return true }
    let fm = FileManager.default
    let remaining = (prefs.stringArray(forKey: key) ?? []).filter { path in
      let dir = URL(fileURLWithPath: path)
      guard owned(dir, key) else { return true }
      let fd = open(path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW)
      guard fd >= 0 else { return true }
      defer { close(fd) }
      guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { return true }
      do {
        try fm.removeItem(at: dir)
        return false
      } catch { return true }
    }
    if remaining.isEmpty {
      prefs.removeObject(forKey: key)
    } else {
      prefs.set(remaining, forKey: key)
    }
    return remaining.isEmpty
  }
}
