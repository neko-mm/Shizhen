import SwiftUI
import Translation

@main
struct FrameApp: App {
  @NSApplicationDelegateAdaptor(QuitControl.self) var control
  @StateObject var model = Downloader()
  @StateObject var titles = Titles()
  var body: some Scene {
    Window("拾帧", id: "main") {
      Panel(model: model)
        .frame(width: 520, height: 540)
        .sheet(isPresented: $model.showAbout) { AboutShizhen() }
        .onAppear {
          let downloader = model
          titles.shouldRename = { [weak downloader] link in
            guard let downloader else { return false }
            return downloader.autoRename && (downloader.customNames[link]?.isEmpty ?? true)
          }
          titles.onRenamed = { [weak downloader] link, newURL in
            downloader?.savedFiles[link] = newURL
          }
          downloader.onTitle = { link, file, text in
            titles.add(file, text: text, link: link)
          }
          control.model = downloader
          downloader.restore()
        }
        .translationTask(titles.config) { session in await titles.process(session) }
        .onReceive(Timer.publish(every: 0.35, on: .main, in: .common).autoconnect()) { _ in
          if model.restored && !model.leaving {
            model.checkRetry()
            model.paste(true)
          }
        }
        .onReceive(
          NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
        ) { _ in
          if model.restored && !model.leaving {
            model.checkRetry()
            model.paste(true)
          }
        }
        .onDisappear {
          model.closing()
        }
    }
    .windowResizability(.contentSize)
    .windowStyle(.hiddenTitleBar)
    .commands {
      CommandGroup(replacing: .appInfo) {
        Button("关于拾帧") { model.showAbout = true }.disabled(model.presentLogin)
      }
      CommandMenu("隐私与下载") {
        Toggle("自动读取剪贴板并追加链接", isOn: $model.autoPaste)
        Toggle("启用 VxTwitter / FxTwitter 备用解析线路", isOn: $model.mirrors)
        Toggle("自动用推文内容重命名视频", isOn: $model.autoRename)
      }
    }
  }
}
