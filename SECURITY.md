# 隐私与安全 · Privacy

| 功能 | 数据流向与保留方式 |
|---|---|
| 粘贴链接 | 默认手动触发。自动读取需在菜单中开启。启用后应用运行期间会检测剪贴板变化，识别到的链接会加入队列。 |
| 队列恢复 | 待完成的推文链接、失败项、暂停状态、保存目录和重试时间存放在本机偏好设置中。不是加密保管库。清空列表会删除队列和关联分段，保留成品。 |
| 常规下载 | 本机子进程使用 yt-dlp、gallery-dl 请求平台与媒体服务器。访问方能看到网络地址与请求内容。任务目录可能含临时缓存。 |
| 备用解析 | 默认关闭。启用后解析失败的推文编号会依次交给 api.vxtwitter.com 与 api.fxtwitter.com，服务商可看到请求来源。备用直链限制为 video.twimg.com 上的 HTTPS MP4。 |
| 登录 | 只有主动点击后才加载 X 登录窗口。使用非持久化 WebKit 会话，将必要的两个 X 会话字段通过进程管道传给本机 yt-dlp。应用不将这些字段写进队列或命令行。登录模式不会调用两个第三方解析服务。退出或清除本机状态不会撤销服务器会话。 |
| 翻译 | 正文交给 macOS Translation。用户可以拒绝下载语言包。生成的文件名可能暴露推文内容，注意共享目录与云同步。 |

应用不含自建账号服务、分析 SDK 或自动更新器。未启用 App Sandbox。预览包尚未完成独立安全审计。不要向他人提供登录凭据、浏览器数据、偏好设置或临时下载目录。

## Reporting

Do not include private post URLs, cookies, credentials, absolute local paths or queue files in reports. Use synthetic examples. Before publishing, the maintainer must establish a private reporting channel. This preview has no public issue tracker.

Clipboard monitoring and third-party resolvers are off by default. Jobs and paths are stored in local preferences. Temporary login data travels by pipe to a local process. Clearing the local session does not revoke it at X. This build has no app sandbox, analytics service or automatic updater. Treat output filenames and partial files as potentially sensitive.
