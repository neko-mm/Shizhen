import NaturalLanguage
import SwiftUI
import Translation

struct TitleJob {
  let link: String
  let file: URL
  let text: String
  let language: String
}
@MainActor final class Titles: ObservableObject {
  @Published var config: TranslationSession.Configuration?
  var onRenamed: ((String, URL) -> Void)?
  var shouldRename: ((String) -> Bool)?
  private var pending = [TitleJob]()
  private var declined = Set<String>()
  private let target = Locale.Language(identifier: "zh-Hans")
  nonisolated static func clean(_ input: String) -> String {
    var text = input
    for rule in [
      #"(?i)(?:https?://|www\.)\S+"#, #"[#＃][\p{L}\p{M}\p{N}_]+[#＃]?"#, #"@\w+"#,
      #"[\p{Cf}\p{Cc}\p{So}\uFE0F/\\:*?\"<>|]+"#, #"\s+"#,
    ] {
      text = text.replacingOccurrences(of: rule, with: " ", options: .regularExpression)
    }
    return text.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
  }
  nonisolated static func sanitizeFilename(_ input: String) -> String {
    let cleaned = input.replacingOccurrences(
      of: #"[\p{Cf}\p{Cc}/\\:*?\"<>|]+"#, with: " ", options: .regularExpression
    )
    .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    .trimmingCharacters(in: .whitespacesAndNewlines)
    return String(cleaned.prefix(80)).trimmingCharacters(in: CharacterSet(charactersIn: ". "))
  }
  nonisolated static func han(_ s: String) -> Bool {
    s.range(of: #"\p{Han}"#, options: .regularExpression) != nil
  }
  @discardableResult
  nonisolated static func rename(_ file: URL, _ text: String) -> URL? {
    let name = String(clean(text).prefix(30)).trimmingCharacters(
      in: .whitespacesAndNewlines.union(.punctuationCharacters))
    guard han(name), !file.pathExtension.isEmpty else { return nil }
    return move(file, toBaseName: name)
  }
  @discardableResult
  nonisolated static func renameCustom(_ file: URL, _ rawName: String) -> URL? {
    let name = sanitizeFilename(rawName)
    guard !name.isEmpty, !file.pathExtension.isEmpty else { return nil }
    return move(file, toBaseName: name)
  }
  nonisolated private static func move(_ file: URL, toBaseName name: String) -> URL? {
    let fm = FileManager.default
    guard fm.fileExists(atPath: file.path) else { return nil }
    let currentBase = file.deletingPathExtension().lastPathComponent
    if currentBase == name { return file }
    for n in 1...9999 {
      let suffix = n == 1 ? "" : "（\(n)）"
      let dst = file.deletingLastPathComponent().appendingPathComponent(
        name + suffix + "." + file.pathExtension)
      if fm.fileExists(atPath: dst.path) { continue }
      do {
        try fm.moveItem(at: file, to: dst)
        return dst
      } catch { if !fm.fileExists(atPath: file.path) { return nil } }
    }
    return nil
  }
  func add(_ file: URL, text: String, link: String = "") {
    let s = String(Self.clean(text).prefix(300))
    guard !s.isEmpty, s != "NA" else { return }
    let lang = NLLanguageRecognizer.dominantLanguage(for: s)?.rawValue ?? "en"
    if Self.han(s)
      && (lang.hasPrefix("zh")
        || s.range(of: #"[\p{Hiragana}\p{Katakana}\p{Hangul}]"#, options: .regularExpression) == nil)
    {
      guard link.isEmpty || (shouldRename?(link) ?? true) else { return }
      if let dst = Self.rename(
        file, s.applyingTransform(StringTransform("Traditional-Simplified"), reverse: false) ?? s)
      {
        if !link.isEmpty { onRenamed?(link, dst) }
      }
      return
    }
    guard !declined.contains(lang), s.range(of: #"\p{L}"#, options: .regularExpression) != nil
    else { return }
    pending.append(TitleJob(link: link, file: file, text: s, language: lang))
    if pending.count == 1 { begin() }
  }
  private func begin() {
    guard let job = pending.first else {
      config = nil
      return
    }
    var cfg = TranslationSession.Configuration(
      source: Locale.Language(identifier: job.language), target: target)
    if config?.source == cfg.source {
      cfg = config!
      cfg.invalidate()
    }
    config = cfg
  }
  func process(_ session: TranslationSession) async {
    guard let job = pending.first else { return }
    do {
      let result = try await session.translate(job.text)
      if job.link.isEmpty || (shouldRename?(job.link) ?? true) {
        if let dst = Self.rename(job.file, result.targetText), !job.link.isEmpty {
          onRenamed?(job.link, dst)
        }
      }
    } catch {
      declined.insert(job.language)
      pending.removeAll { $0.language == job.language }
      begin()
      return
    }
    pending.removeFirst()
    begin()
  }
}
