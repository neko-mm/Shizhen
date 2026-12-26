import SwiftUI

struct ResumeState: Codable {
  var items: [String]
  var errors: [String]
  var started: Bool
  var automatic: Bool
  var login: Bool
  var fraction: Double?
  var retryAt: Double?
}
extension Downloader {
  func checkpoint() {
    let active = busy || paused
    let pending = active ? failed + Array(queue.dropFirst(index)) : links.filter { !completed.contains($0) }
    if pending.isEmpty {
      prefs.removeObject(forKey: "resume.v1")
      return
    }
    let state = ResumeState(
      items: pending, errors: failed, started: active,
      automatic: busy && (!stopped || leaving),
      login: needsLogin || (active && !session.isEmpty), fraction: active ? progress : nil,
      retryAt: retryDate?.timeIntervalSince1970)
    if let data = try? JSONEncoder().encode(state) { prefs.set(data, forKey: "resume.v1") }
  }
  func restore() {
    guard !restored else { return }
    restored = true
    guard let data = prefs.data(forKey: "resume.v1"),
      let state = try? JSONDecoder().decode(ResumeState.self, from: data),
      !state.items.isEmpty, Self.links(state.items.joined(separator: "\n")) == state.items
    else {
      guard autoPaste else { return }
      if prefs.integer(forKey: "lastClipboard") != NSPasteboard.general.changeCount {
        paste(true)
        if !links.isEmpty {
          let deadline = Date(timeIntervalSince1970: prefs.double(forKey: "vx.until"))
          if deadline > Date() {
            let f = DateFormatter()
            f.dateFormat = "HH:mm:ss"
            status = "备用服务限流至 " + f.string(from: deadline) + "，常规下载仍可用"
          }
        }
      } else {
        change = NSPasteboard.general.changeCount
      }
      return
    }
    if autoPaste { change = NSPasteboard.general.changeCount }
    links = state.items
    failed = state.errors.filter { links.contains($0) }
    status = failed.isEmpty ? "已恢复待下载列表" : "已保留失败链接，可重试"
    guard state.started, failed.count < links.count else { return }
    queue = links
    index = failed.count
    paused = true
    progress = state.fraction
    needsLogin = state.login
    if needsLogin {
      status = "已恢复队列，请重新登录后继续下载"
      return
    }
    if let until = state.retryAt {
      limited(until: Date(timeIntervalSince1970: until))
      checkRetry()
      return
    }
    if state.automatic { start(commitInput: false) } else { status = "已恢复暂停的队列" }
  }
  func closing() {
    if leaving { return }
    needsLogin = needsLogin || ((busy || paused) && !session.isEmpty)
    leaving = busy && !stopped
    checkpoint()
    prefs.set(change, forKey: "lastClipboard")
    prefs.synchronize()
    if busy {
      stopped = true
      task?.interrupt()
    }
    session.removeAll()
  }
  func checkRetry() {
    guard let date = retryDate, date <= Date(), !leaving, !busy, paused,
      queue.indices.contains(index), !presentLogin, session.isEmpty
    else { return }
    retryDate = nil
    paused = false
    stopped = false
    busy = true
    next(source: .gallery)
  }
  func cancelRetry() {
    retryDate = nil
    status = "已取消自动重试，队列已暂停"
    checkpoint()
  }
  func limited(until date: Date) {
    retryDate = date
    let f = DateFormatter()
    f.dateFormat = "MM月dd日 HH:mm:ss"
    paused = true
    busy = false
    speed = ""
    status = "备用服务限流 · " + f.string(from: date) + " 自动重试"
    checkpoint()
  }
}
final class QuitControl: NSObject, NSApplicationDelegate {
  weak var model: Downloader?
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    guard let m = model else { return .terminateNow }
    m.closing()
    guard m.task != nil else { return .terminateNow }
    m.quitPending = true
    return .terminateLater
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
