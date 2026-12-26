# 拾帧 0.1.1 预览版 · 发布检查

当前为本地候选版本。无远程仓库，未公开发布。

## 已检查

- 0.1.1 增加「关于拾帧」和中英文特别鸣谢。gallery-dl 改为独立命令行调用，挂载镜像后实测公开视频解析成功。许可和源码校验通过。以下下载实测来自 0.1.0 基线。

- 独立标识 org.shizhen.preview、偏好设置和默认下载目录。未导入个人版的队列或会话。
- 组件已随包提供。内置 yt-dlp 与 gallery-dl 在隔离的工具路径下分别下载同一条公开视频。主线路结果为 1920 × 1080，含 H.264 视频和 AAC 音轨。
- 离线测试覆盖剪贴板默认关闭、链接去重、临时目录清理、命名、恢复队列、登录凭据不写入队列、取消自动重试、媒体地址校验、编号匹配、分段续传与合并。
- 浅色与深色示例使用实际窗口视图和测试数据。未使用个人下载截图。
- 已用本机验证临时签名、镜像校验、挂载复制、移动后启动退出、内置 Python 与 ffprobe。没有在第二台 Mac 上实测。

## 正式发布前

1. 核对正式项目地址。自有代码已采用 MIT，署名 Shizhen Contributors。预览包内附原始许可、Requests NOTICE、七个 Python 包及 FFmpeg 对应版本源码和构建脚本。发布前如升级依赖，重新核验并审查最终分发组合。
2. 确认正式应用标识和签名身份。对内置程序、动态库与外层应用分别签名，完成 Apple 公证、装订与 Gatekeeper 检查。预览版未提交 Apple。
3. 用干净的 Mac 测试首次启动、系统翻译语言包、真实登录、两个可选第三方源、代理网络和系统休眠后重试。建立私密问题反馈渠道，复核平台条款和隐私告知。没有验证 Intel 兼容性。

参考 [Apple 公证说明](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)、[FFmpeg 许可说明](https://ffmpeg.org/legal.html) 和 [gallery-dl 上游](https://github.com/mikf/gallery-dl)。
