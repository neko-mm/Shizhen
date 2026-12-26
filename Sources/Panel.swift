import SwiftUI

final class PanelUIState: ObservableObject {
  @Published var hoveredLink: String?
  @Published var hoveredFolder = false
  @Published var hoveredPaste = false
  @Published var retainedProgress: [String: Double] = [:]
  @Published var renamingLink: String?
  @Published var renameDraft = ""
}

private enum RowState: Equatable {
  case waiting
  case downloading(progress: Double?)
  case paused(progress: Double)
  case completed
  case failed
}

struct Panel: View {
  @ObservedObject var model: Downloader
  @StateObject private var ui = PanelUIState()
  @FocusState private var isInputFocused: Bool

  private var hasInputContent: Bool {
    !model.links.isEmpty || !model.draft.allSatisfy(\.isWhitespace)
  }

  private var hasPendingInput: Bool {
    model.links.contains { !model.completed.contains($0) }
      || !model.draft.allSatisfy(\.isWhitespace)
  }

  private var activeQueueLink: String? {
    model.queue.indices.contains(model.index) ? model.queue[model.index] : nil
  }

  private var hasDraftText: Bool {
    !model.draft.allSatisfy(\.isWhitespace)
  }

  private var clampedProgress: Double? {
    guard let value = model.progress else { return nil }
    return min(max(value, 0), 1)
  }

  private var statusText: String {
    if model.status.allSatisfy(\.isWhitespace) {
      return "粘贴推文链接即可加入队列"
    }
    return model.status
  }

  var body: some View {
    VStack(spacing: 12) {
      headerView
      inputBarView
      linkListContainer
      actionBarView
      statusBarView
      Divider()
      footerView
    }
    .padding(.horizontal, 20)
    .padding(.top, 6)
    .padding(.bottom, 16)
    .frame(width: 520, height: 540)
    .background(Color(nsColor: .windowBackgroundColor).ignoresSafeArea())
    .animation(.easeInOut(duration: 0.18), value: model.busy)
    .animation(.easeInOut(duration: 0.18), value: model.success)
    .animation(.easeInOut(duration: 0.15), value: model.links.count)
    .onChange(of: model.progress) { _, newValue in
      guard let newValue, let active = activeQueueLink else { return }
      let clamped = min(max(newValue, 0), 1)
      ui.retainedProgress[active] = clamped
    }
    .sheet(
      isPresented: Binding(
        get: { ui.renamingLink != nil },
        set: { if !$0 { ui.renamingLink = nil } }
      )
    ) {
      if let targetLink = ui.renamingLink {
        renameSheet(for: targetLink)
      }
    }
    .onChange(of: model.failed) { _, newFailed in
      for link in newFailed {
        ui.retainedProgress.removeValue(forKey: link)
      }
    }
    .onChange(of: model.links) { _, newLinks in
      let valid = Set(newLinks)
      ui.retainedProgress = ui.retainedProgress.filter { valid.contains($0.key) }
      if !model.busy && !model.paused && model.failed.isEmpty {
        ui.retainedProgress.removeAll()
      }
    }
  }

  private var appIconImage: NSImage {
    Bundle.main.image(forResource: "Frame")
      ?? NSImage(contentsOfFile: "Resources/Frame.icns")
      ?? NSApp.applicationIconImage
  }

  private var headerView: some View {
    HStack(spacing: 10) {
      Image(nsImage: appIconImage)
        .resizable()
        .interpolation(.high)
        .frame(width: 42, height: 42)

      VStack(alignment: .leading, spacing: 2) {
        Text("拾帧")
          .font(.system(size: 16, weight: .semibold))

        Text("Twitter / X 视频下载 · 支持断点续传")
          .font(.system(size: 11.5))
          .foregroundStyle(.secondary)
      }

      Spacer()

      Button {
        if model.session.isEmpty {
          model.presentLogin = true
        } else {
          model.session.removeAll()
          model.status = "已切回访客模式"
        }
      } label: {
        Label(
          model.session.isEmpty ? "登录 X" : "清除登录",
          systemImage: model.session.isEmpty
            ? "person.crop.circle" : "person.crop.circle.badge.checkmark"
        )
        .foregroundStyle(model.session.isEmpty ? Color.primary : Color.accentColor)
      }
      .buttonStyle(.bordered)
      .controlSize(.small)
      .disabled(model.busy || model.retryDate != nil)
      .sheet(isPresented: $model.presentLogin) { LoginSheet(model: model) }
    }
  }

  private var inputBarView: some View {
    HStack(spacing: 8) {
      Image(systemName: "link")
        .font(.system(size: 12.5, weight: .medium))
        .foregroundStyle(.secondary)
        .frame(width: 16)

      TextField("输入或粘贴推文链接（回车添加，支持 ⌘V 批量）", text: $model.draft)
        .textFieldStyle(.plain)
        .font(.system(size: 12.5))
        .focused($isInputFocused)
        .disabled(model.busy)
        .onSubmit {
          model.commitDraft()
        }

      if hasDraftText && !model.busy {
        Button {
          model.draft = ""
        } label: {
          Image(systemName: "xmark.circle.fill")
            .font(.system(size: 12.5))
            .foregroundStyle(.tertiary)
        }
        .buttonStyle(.plain)
        .help("清空输入框")
      }

      Divider()
        .frame(height: 14)

      Button {
        model.paste()
      } label: {
        Label("粘贴", systemImage: "doc.on.clipboard")
          .font(.system(size: 11.5, weight: .medium))
          .foregroundStyle(ui.hoveredPaste ? .primary : .secondary)
          .padding(.horizontal, 6)
          .padding(.vertical, 3)
          .background(
            ui.hoveredPaste ? Color.primary.opacity(0.07) : Color.clear,
            in: RoundedRectangle(cornerRadius: 5, style: .continuous)
          )
      }
      .buttonStyle(.plain)
      .onHover { ui.hoveredPaste = $0 }
      .help("从剪贴板追加粘贴链接 (⌘V)")
    }
    .padding(.horizontal, 10)
    .padding(.vertical, 7)
    .background(
      Color(nsColor: .controlBackgroundColor),
      in: RoundedRectangle(cornerRadius: 8, style: .continuous)
    )
    .overlay(
      RoundedRectangle(cornerRadius: 8, style: .continuous)
        .strokeBorder(
          isInputFocused ? Color.accentColor.opacity(0.65) : Color(nsColor: .separatorColor),
          lineWidth: 1
        )
    )
  }

  private var linkListContainer: some View {
    Group {
      if model.links.isEmpty {
        VStack(spacing: 6) {
          Image(systemName: "tray.and.arrow.down")
            .font(.system(size: 20, weight: .regular))
            .foregroundStyle(.tertiary)
          Text("暂无待下载链接")
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(.secondary)
          Text(model.autoPaste ? "复制推文链接会自动追加，也可以手动粘贴" : "按 ⌘V 粘贴，或在「隐私与下载」中启用自动追加")
            .font(.system(size: 11))
            .foregroundStyle(.tertiary)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 16)
      } else {
        ScrollViewReader { proxy in
          ScrollView {
            LazyVStack(spacing: 0) {
              ForEach(Array(model.links.enumerated()), id: \.element) { idx, link in
                linkRow(index: idx, link: link).id(link)
                if idx < model.links.count - 1 {
                  Divider()
                    .padding(.leading, 34)
                    .opacity(0.6)
                }
              }
            }
          }
          .onChange(of: model.links, initial: true) { old, new in
            guard old.isEmpty || new.count >= old.count, let last = new.last else { return }
            DispatchQueue.main.async { proxy.scrollTo(last, anchor: .bottom) }
          }
          .onChange(of: model.busy ? model.index : -1) { _, _ in
            guard model.busy, let activeLink = activeQueueLink else { return }
            DispatchQueue.main.async {
              withAnimation(.easeInOut(duration: 0.2)) {
                proxy.scrollTo(activeLink, anchor: .center)
              }
            }
          }
        }
      }
    }
    .frame(minHeight: 220, maxHeight: .infinity)
    .background(
      Color(nsColor: .controlBackgroundColor),
      in: RoundedRectangle(cornerRadius: 8, style: .continuous)
    )
    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 8, style: .continuous)
        .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
    )
  }

  private var actionBarView: some View {
    HStack(spacing: 10) {
      if hasInputContent && !model.busy {
        Button {
          model.clearLinks()
        } label: {
          Label("清空", systemImage: "trash")
        }
        .buttonStyle(.bordered)
        .controlSize(.regular)
        .help("清空所有链接并清理对应的未完成文件")
      }

      Spacer()

      if model.busy || model.retryDate != nil {
        Button {
          if model.retryDate != nil { model.cancelRetry() } else { model.cancel() }
        } label: {
          Label(
            model.retryDate == nil ? "暂停下载" : "取消自动重试",
            systemImage: "pause.fill"
          )
        }
        .buttonStyle(.bordered)
        .tint(.red)
        .controlSize(.regular)
      } else {
        Button {
          model.start()
        } label: {
          Label(
            model.paused ? "继续下载" : "开始下载",
            systemImage: model.paused ? "play.fill" : "arrow.down.circle.fill"
          )
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.regular)
        .disabled(!hasPendingInput)
      }
    }
  }

  private func rowState(index idx: Int, link: String) -> RowState {
    if model.failed.contains(link) {
      return .failed
    }
    if model.completed.contains(link) {
      return .completed
    }
    if model.busy && activeQueueLink == link {
      return .downloading(progress: clampedProgress ?? ui.retainedProgress[link])
    }
    if model.paused && activeQueueLink == link {
      return .paused(progress: clampedProgress ?? ui.retainedProgress[link] ?? 0)
    }
    return .waiting
  }

  private func rowProgressRatio(state: RowState) -> Double? {
    switch state {
    case .downloading(let progress):
      return progress.map { min(max($0, 0), 1) }
    case .paused(let progress):
      return min(max(progress, 0), 1)
    case .completed, .waiting, .failed:
      return nil
    }
  }

  private func linkRow(index idx: Int, link: String) -> some View {
    let isHovered = ui.hoveredLink == link
    let state = rowState(index: idx, link: link)
    let progressRatio = rowProgressRatio(state: state)
    let savedFile = model.savedFiles[link]
    let subtitleName: String? = {
      if let file = savedFile {
        return file.lastPathComponent
      }
      if let custom = model.customNames[link], !custom.isEmpty {
        return "将命名为：\(custom)"
      }
      return nil
    }()

    return HStack(spacing: 8) {
      Text("\(idx + 1)")
        .font(.system(size: 11, weight: .medium, design: .monospaced))
        .foregroundStyle(indexColor(state: state))
        .frame(width: 20, alignment: .trailing)

      VStack(alignment: .leading, spacing: 2) {
        Text(link)
          .font(.system(size: 12))
          .foregroundStyle(state == .completed ? .secondary : .primary)
          .lineLimit(1)
          .truncationMode(.middle)

        if let subtitleName {
          Text(subtitleName)
            .font(.system(size: 10.5))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .truncationMode(.middle)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      rowTrailingStatus(state: state)

      if !model.busy {
        Button {
          if ui.hoveredLink == link { ui.hoveredLink = nil }
          ui.retainedProgress.removeValue(forKey: link)
          model.removeLink(at: idx)
        } label: {
          Image(systemName: "xmark.circle.fill")
            .font(.system(size: 12.5))
            .foregroundStyle(isHovered ? Color.secondary : Color.secondary.opacity(0.35))
        }
        .buttonStyle(.plain)
        .help("删除此链接并清理对应的未完成文件")
      }
    }
    .padding(.horizontal, 10)
    .padding(.vertical, 8)
    .background(rowBackground(state: state, isHovered: isHovered))
    .overlay(alignment: .bottomLeading) {
      if let ratio = progressRatio, ratio > 0 {
        GeometryReader { geo in
          Rectangle()
            .fill(state == .paused(progress: ratio) ? Color.orange : Color.accentColor)
            .frame(width: ratio * geo.size.width, height: 2)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .animation(.linear(duration: 0.16), value: ratio)
        }
      }
    }
    .contentShape(Rectangle())
    .help(link)
    .onHover { hovering in
      if hovering {
        ui.hoveredLink = link
      } else if ui.hoveredLink == link {
        ui.hoveredLink = nil
      }
    }
    .contextMenu {
      Button("重命名…") {
        ui.renameDraft = model.currentDisplayName(for: link)
        ui.renamingLink = link
      }
      if savedFile != nil {
        Button("在访达中显示") {
          model.revealFile(for: link)
        }
      }
      Button("复制链接") {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(link, forType: .string)
      }
      if !model.busy {
        Divider()
        if savedFile != nil {
          Button("从列表移除") {
            if ui.hoveredLink == link { ui.hoveredLink = nil }
            ui.retainedProgress.removeValue(forKey: link)
            model.removeLink(at: idx)
          }
          Button("移除并移到废纸篓", role: .destructive) {
            if ui.hoveredLink == link { ui.hoveredLink = nil }
            ui.retainedProgress.removeValue(forKey: link)
            model.removeLink(at: idx, trashFile: true)
          }
        } else {
          Button("删除", role: .destructive) {
            if ui.hoveredLink == link { ui.hoveredLink = nil }
            ui.retainedProgress.removeValue(forKey: link)
            model.removeLink(at: idx)
          }
        }
      }
    }
  }

  private func renameSheet(for link: String) -> some View {
    let isSaved = model.savedFiles[link] != nil
    return VStack(alignment: .leading, spacing: 14) {
      Text(isSaved ? "重命名视频" : "预设视频名称")
        .font(.headline)

      Text(isSaved ? "将直接重命名已保存的视频文件（不含扩展名）。" : "不影响当前下载，视频保存完成后会自动使用此名称（留空则恢复默认）。")
        .font(.callout)
        .foregroundStyle(.secondary)

      TextField("输入视频名称", text: $ui.renameDraft)
        .textFieldStyle(.roundedBorder)
        .onSubmit {
          model.setCustomName(ui.renameDraft, for: link)
          ui.renamingLink = nil
        }

      HStack {
        Spacer()
        Button("取消") {
          ui.renamingLink = nil
        }
        .keyboardShortcut(.cancelAction)

        Button("确定") {
          model.setCustomName(ui.renameDraft, for: link)
          ui.renamingLink = nil
        }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.defaultAction)
      }
    }
    .padding(20)
    .frame(width: 360)
  }

  @ViewBuilder
  private func rowTrailingStatus(state: RowState) -> some View {
    switch state {
    case .downloading(let progress):
      HStack(spacing: 6) {
        if !model.speed.isEmpty {
          Text(model.speed)
            .font(.system(size: 11, design: .monospaced))
            .foregroundStyle(.secondary)
            .fixedSize()
        }
        if let progress {
          Text("\(Int((progress * 100).rounded()))%")
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundStyle(Color.accentColor)
            .fixedSize()
        } else {
          ProgressView()
            .controlSize(.mini)
        }
      }
    case .paused(let progress):
      HStack(spacing: 4) {
        Image(systemName: "pause.circle.fill")
          .font(.system(size: 11))
        Text("已暂停 \(Int((progress * 100).rounded()))%")
          .font(.system(size: 11, weight: .medium, design: .monospaced))
      }
      .foregroundStyle(.orange)
      .fixedSize()
    case .completed:
      HStack(spacing: 4) {
        Image(systemName: "checkmark.circle.fill")
          .font(.system(size: 11.5))
        Text("已完成")
          .font(.system(size: 11, weight: .medium))
      }
      .foregroundStyle(.green)
      .fixedSize()
    case .failed:
      HStack(spacing: 4) {
        Image(systemName: "exclamationmark.triangle.fill")
          .font(.system(size: 11))
        Text("失败")
          .font(.system(size: 11, weight: .medium))
      }
      .foregroundStyle(.red)
      .fixedSize()
    case .waiting:
      Text("等待")
        .font(.system(size: 11))
        .foregroundStyle(.tertiary)
        .fixedSize()
    }
  }

  private func indexColor(state: RowState) -> Color {
    switch state {
    case .downloading:
      return Color.accentColor
    case .paused:
      return .orange
    case .failed:
      return .red
    case .completed, .waiting:
      return .secondary
    }
  }

  private func rowBackground(state: RowState, isHovered: Bool) -> Color {
    switch state {
    case .downloading:
      return Color.accentColor.opacity(0.06)
    case .failed:
      return Color.red.opacity(isHovered ? 0.09 : 0.05)
    case .paused:
      return Color.orange.opacity(0.05)
    case .completed, .waiting:
      return isHovered ? Color.primary.opacity(0.04) : Color.clear
    }
  }

  private var statusBarView: some View {
    HStack(spacing: 8) {
      statusIcon
        .frame(width: 15, height: 15)

      Text(statusText)
        .font(.system(size: 12))
        .foregroundStyle(
          (model.success || !model.failed.isEmpty) && !model.busy ? .primary : .secondary
        )
        .lineLimit(1)
        .truncationMode(.tail)
        .help(statusText)

      Spacer(minLength: 8)

      if !model.busy && !model.paused && !model.failed.isEmpty {
        Button {
          model.retry()
        } label: {
          Label("重试失败项", systemImage: "arrow.clockwise")
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
      } else if model.success && !model.busy {
        Button {
          model.showFolder()
        } label: {
          Label("在访达中查看", systemImage: "folder")
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
      }
    }
    .padding(.horizontal, 12)
    .frame(minHeight: 38)
    .background(
      Color(nsColor: .controlBackgroundColor).opacity(0.7),
      in: RoundedRectangle(cornerRadius: 8, style: .continuous)
    )
    .overlay(
      RoundedRectangle(cornerRadius: 8, style: .continuous)
        .strokeBorder(Color(nsColor: .separatorColor).opacity(0.8), lineWidth: 1)
    )
  }

  @ViewBuilder
  private var statusIcon: some View {
    if model.busy {
      ProgressView()
        .controlSize(.small)
    } else if model.success {
      Image(systemName: "checkmark.circle.fill")
        .font(.system(size: 13.5))
        .foregroundStyle(.green)
    } else if !model.failed.isEmpty {
      Image(systemName: "exclamationmark.triangle.fill")
        .font(.system(size: 13.5))
        .foregroundStyle(.orange)
    } else if model.paused {
      Image(systemName: "pause.circle.fill")
        .font(.system(size: 13.5))
        .foregroundStyle(.orange)
    } else {
      Image(systemName: "info.circle")
        .font(.system(size: 13.5))
        .foregroundStyle(.secondary)
    }
  }

  private var footerView: some View {
    HStack(spacing: 8) {
      Button {
        model.showFolder()
      } label: {
        HStack(spacing: 5) {
          Image(systemName: "folder")
          Text((model.folder.path as NSString).abbreviatingWithTildeInPath)
            .lineLimit(1)
            .truncationMode(.middle)
            .underline(ui.hoveredFolder)
        }
        .foregroundStyle(ui.hoveredFolder ? .primary : .secondary)
      }
      .buttonStyle(.plain)
      .onHover { ui.hoveredFolder = $0 }
      .help("点击在访达中打开：\(model.folder.path)")

      Spacer()

      Button("更改保存位置…") { model.chooseFolder() }
        .controlSize(.small)
        .disabled(model.busy)
        .fixedSize()
    }
    .font(.system(size: 11.5))
  }
}
