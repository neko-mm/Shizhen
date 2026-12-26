import SwiftUI
import WebKit

final class LoginSite: NSObject, WKNavigationDelegate {
  let view: WKWebView
  override init() {
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .nonPersistent()
    view = WKWebView(frame: .zero, configuration: config)
    super.init()
    view.navigationDelegate = self
    view.load(URLRequest(url: URL(string: "https://x.com/i/flow/login")!))
  }
  func webView(
    _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    let u = action.request.url
    let allowed =
      u?.scheme == "https" && ["x.com", "www.x.com", "twitter.com"].contains(u?.host ?? "")
    decisionHandler(allowed || action.targetFrame?.isMainFrame == false ? .allow : .cancel)
  }
}
struct XPage: NSViewRepresentable {
  let site: LoginSite
  func makeNSView(context: Context) -> WKWebView { site.view }
  func updateNSView(_ view: WKWebView, context: Context) {}
}
final class LoginState: ObservableObject {
  @Published var site: LoginSite?
  @Published var note = "请用 X 用户名登录，完成验证后点「启用下载」。"
}
struct LoginSheet: View {
  @ObservedObject var model: Downloader
  @StateObject var state = LoginState()
  var body: some View {
    VStack(spacing: 12) {
      HStack {
        Label("X 登录 · 仅本次使用", systemImage: "lock.shield")
        Spacer()
        Button("取消") { model.presentLogin = false }
      }
      if let site = state.site {
        XPage(site: site)
        Text(state.note).font(.callout)
        Button("启用下载") {
          site.view.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
            guard model.presentLogin else { return }
            var values = [String: String]()
            for c in cookies
            where [".x.com", "x.com"].contains(c.domain) && ["auth_token", "ct0"].contains(c.name)
              && !c.value.isEmpty
            { values[c.name] = c.value }
            guard values.count == 2 else {
              state.note = "未检测到完整登录状态，请在 X 网页完成登录后重试。"
              return
            }
            model.session = values
            model.presentLogin = false
            model.status = "已启用登录下载，关闭窗口后清除本机登录状态"
          }
        }.buttonStyle(.borderedProminent)
      } else {
        Spacer()
        VStack(spacing: 12) {
          Image(systemName: "exclamationmark.shield.fill")
            .font(.system(size: 32))
            .foregroundStyle(.orange)
          Text("登录下载有账号风险")
            .font(.title3.bold())
          Text("X 可能限制或永久停用使用非官方自动化工具的账号。建议优先使用访客下载，避免用重要账号批量下载。")
            .multilineTextAlignment(.center)
          Text("继续后将打开独立的 X 登录页。拾帧会将登录凭据交给本机下载组件，仅在内存中使用。清除本机状态不会撤销 X 服务器上的会话。")
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
          Link(
            "查看 X 自动化规则",
            destination: URL(string: "https://help.x.com/en/rules-and-policies/x-automation")!
          )
          .font(.callout)
          Button("继续前往 x.com") { state.site = LoginSite() }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.top, 4)
        }
        .frame(maxWidth: 380)
        Spacer()
      }
    }.padding(18).frame(width: 500, height: 550)
  }
}
