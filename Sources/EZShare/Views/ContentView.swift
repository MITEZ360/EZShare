import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    private let refreshTimer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()
    @State private var toastText: String?
    @State private var toastHideTask: DispatchWorkItem?
    @State private var draftText = ""
    @State private var isDropTarget = false
    @State private var pendingFiles: [ShareEntry] = []
    @State private var pendingTexts: [TextSnippet] = []
    @State private var fileQuery = ""
    @State private var sortKey: FileSortKey = .date
    @State private var sortAscending = false
    @State private var showComposer = false
    @State private var previewSnippet: TextSnippet?
    @State private var selection = Set<String>()
    @State private var selectionAnchor: String?
    /// 左列首卡实测高度，用于让右列首卡等高，避免两栏分割线错开
    @State private var leftTopHeight: CGFloat = 0

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 14) {
                header
                if model.localNetworkStatus == .denied {
                    permissionBanner
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 14) {
                        folderCard
                        contentCard
                    }
                    .frame(maxHeight: .infinity, alignment: .top)
                    .onPreferenceChange(CardHeightKey.self) { value in
                        // 布局区间内同步改 @State 会被丢弃，丢到下一轮 runloop 才生效
                        DispatchQueue.main.async {
                            if abs(leftTopHeight - value) > 0.5 { leftTopHeight = value }
                        }
                    }
                    VStack(spacing: 14) {
                        peersCard
                        settingsCard
                        Spacer(minLength: 14)
                        addressCard
                    }
                    .frame(width: 356)
                    .frame(maxHeight: .infinity, alignment: .top)
                }
                .frame(maxHeight: .infinity)
            }
            .padding(.horizontal, 20)
            .padding(.top, 26)
            .padding(.bottom, 18)
            .animation(.easeOut(duration: 0.25), value: model.localNetworkStatus)
        }
        .frame(minWidth: 940, minHeight: 700)
        .overlay(alignment: .bottom) { toastOverlay }
        .alert(deleteAlertTitle, isPresented: Binding(
            get: { !pendingFiles.isEmpty || !pendingTexts.isEmpty },
            set: { if !$0 { pendingFiles = []; pendingTexts = [] } }
        )) {
            Button("取消", role: .cancel) { pendingFiles = []; pendingTexts = [] }
            Button("删除", role: .destructive) { confirmDelete() }
        } message: {
            Text(deleteAlertMessage)
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: toastText)
        .onAppear {
            model.refreshAddresses()
            model.refreshContent()

        }
        .onReceive(refreshTimer) { _ in
            if model.isRunning {
                model.refreshAddresses()
            }
            model.refreshContent()
        }
    }

    // MARK: - Toast / 复制

    private var toastOverlay: some View {
        Group {
            if let toastText {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Palette.running)
                    Text(toastText)
                        .font(.system(size: 12, weight: .medium))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(
                    Capsule()
                        .fill(Color(nsColor: .controlBackgroundColor).opacity(0.96))
                        .shadow(color: .black.opacity(0.16), radius: 12, x: 0, y: 5)
                        .shadow(color: .black.opacity(0.06), radius: 3, x: 0, y: 1)
                )
                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.07), lineWidth: 1))
                .padding(.bottom, 22)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .allowsHitTesting(false)
    }

    private func showToast(_ text: String) {
        toastText = text
        toastHideTask?.cancel()
        let task = DispatchWorkItem {
            withAnimation(.easeOut(duration: 0.25)) { toastText = nil }
        }
        toastHideTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: task)
    }

    private func copyToClipboard(_ text: String, feedback: String) {
        model.copy(text)
        showToast(feedback)
    }

    // MARK: - 顶部

    private var header: some View {
        HStack(spacing: 11) {
            BrandMark(size: 34)

            VStack(alignment: .leading, spacing: 1) {
                Text("EZShare")
                    .font(.system(size: 17, weight: .semibold))
                Text(model.shareName == "EZShare" ? "局域网文件共享" : "局域网文件共享 · \(model.shareName)")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 12)

            StatusPill(text: model.statusText, color: statusColor)

            PrimaryActionButton(isRunning: model.isRunning, isBusy: model.isStarting) {
                model.toggle()
            }
        }
    }

    private var statusColor: Color {
        if model.isStarting { return Palette.warning }
        guard model.isRunning else { return Palette.idle }
        if model.statusText.hasPrefix("端口") { return Palette.warning }
        return Palette.running
    }

    // MARK: - 本地网络权限

    private var permissionBanner: some View {
        HStack(spacing: 9) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.danger)

            VStack(alignment: .leading, spacing: 1) {
                Text("本地网络权限被拒绝")
                    .font(.system(size: 12, weight: .semibold))
                Text("其他设备可能无法访问共享服务。请到 系统设置 → 隐私与安全性 → 本地网络 中开启 EZShare，然后重新检测。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 10)

            SoftButton(title: "重新检测", symbol: "arrow.clockwise", spinsOnTap: true) { model.probeLocalNetwork() }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Palette.danger.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Palette.danger.opacity(0.25), lineWidth: 1)
                )
        )
    }

    // MARK: - 共享目录

    private var folderCard: some View {
        Card(
            "共享目录",
            systemImage: "folder",
            trailing: AnyView(
                MiniButton(symbol: "arrow.clockwise", help: "重新统计", spinsOnTap: true) {
                    model.refreshFolderInfo()
                }
            )
        ) {
            HStack(spacing: 12) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: model.shareDirectory.path))
                    .resizable()
                    .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(model.shareName)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                    Text(model.shareDirectory.path)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer(minLength: 8)

                HStack(spacing: 6) {
                    SoftButton(title: "在访达中显示", symbol: "folder") { model.revealInFinder() }
                    SoftButton(title: "更改…") { model.chooseDirectory() }
                }
            }

            HStack(spacing: 7) {
                ValueChip(text: "\(model.folderItemCount) 个项目")
                ValueChip(text: "文本 \(model.textCount) 条")
                ValueChip(text: model.allowUpload ? "可上传" : "只读")
                ValueChip(text: model.requireCode ? "需访问码" : "开放访问")
                Spacer(minLength: 0)
            }
        }
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: CardHeightKey.self, value: proxy.size.height)
            }
        )
    }

    // MARK: - 访问地址

    private var addressCard: some View {
        Card(
            "访问地址",
            systemImage: "network",
            trailing: AnyView(
                Group {
                    if let primary = model.primaryURL, model.isRunning {
                        MiniButton(symbol: "safari", help: "在浏览器中打开") { model.openInBrowser(primary) }
                    }
                }
            )
        ) {
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 6) {
                    if model.urls.isEmpty {
                        missingAddressView
                    } else {
                        ForEach(model.urls, id: \.self) { url in
                            compactAddressRow(url)
                        }
                    }
                    if !model.isRunning {
                        Text("启动共享后即可访问")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 2)
                    }
                }
                .opacity(model.urls.isEmpty ? 1 : (model.isRunning ? 1 : 0.5))

                if let primary = model.primaryURL {
                    VStack(spacing: 4) {
                        QRCodeView(text: primary)
                            .frame(width: 74, height: 74)
                            .opacity(model.isRunning ? 1 : 0.4)
                        Text("扫码打开")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: 74)
                }
            }
        }
    }

    private var missingAddressView: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.warning)
                Text("未检测到局域网地址")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            SoftButton(title: "重新检测", symbol: "arrow.clockwise") { model.refreshAddresses() }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.primary.opacity(0.045))
        )
    }

    /// 右下角窄栏里的地址行：只留复制，双击整行用浏览器打开
    private func compactAddressRow(_ url: String) -> some View {
        HoverSurface(corner: 9, base: 0.045, hover: 0.09, pointer: false) { _ in
            HStack(spacing: 4) {
                Text(url)
                    .font(.system(size: 11.5, design: .monospaced))
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 2)
                MiniButton(symbol: "doc.on.doc", help: "复制地址") {
                    copyToClipboard(url, feedback: "地址已复制")
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 32)
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { model.openInBrowser(url) }
        .help("双击在浏览器中打开")
    }

    // MARK: - 共享内容（文件与文本同一列表）

    private var contentCard: some View {
        Card("共享内容", systemImage: "square.grid.2x2", fillHeight: true) {
            contentBrowser
                .frame(maxHeight: .infinity, alignment: .top)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var contentBrowser: some View {
        VStack(spacing: 0) {
            contentToolbar

            if model.fileEntries.count + model.snippets.count > 6 {
                fileSearchField
                    .padding(.bottom, 8)
            }

            contentList

            if !selectedItems.isEmpty {
                selectionBar
                    .padding(.top, 8)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(.easeOut(duration: 0.18), value: selectedItems.count)
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Palette.accent, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                .opacity(isDropTarget ? 1 : 0)
        )
        .onChange(of: model.browsePath) { _ in clearSelection() }
        .onDrop(of: [.fileURL], isTargeted: $isDropTarget) { handleDrop($0) }
        .frame(maxHeight: .infinity, alignment: .top)
        .popover(isPresented: $showComposer, arrowEdge: .bottom) { composerPopover }
        .sheet(isPresented: Binding(
            get: { previewSnippet != nil },
            set: { if !$0 { previewSnippet = nil } }
        )) {
            if let snippet = previewSnippet { textPreviewSheet(snippet) }
        }
    }

    private var contentToolbar: some View {
        HStack(spacing: 6) {
            if !model.browsePath.isEmpty {
                MiniButton(symbol: "chevron.left", help: "上一级") { model.goUp() }
            }
            Text(model.browseDisplayName)
                .font(.system(size: 11.5, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.head)
            Spacer(minLength: 6)
            ValueChip(text: contentCountText)
            sortMenu
            OutlineButton(title: "发文本", symbol: "text.bubble") { showComposer = true }
            SolidButton(title: "添加文件", symbol: "plus") { addFilesViaPanel() }
        }
        .padding(.bottom, 8)
    }

    private var contentCountText: String {
        if model.browsePath.isEmpty, !model.snippets.isEmpty {
            return "\(model.fileEntries.count) 项 · \(model.snippets.count) 条文本"
        }
        return "\(model.fileEntries.count) 项"
    }

    @ViewBuilder
    private var contentList: some View {
        if visibleItems.isEmpty {
            if !trimmedQuery.isEmpty {
                placeholderRow(icon: "magnifyingglass", title: "没有匹配「\(trimmedQuery)」的内容")
            } else if model.browsePath.isEmpty {
                dropZone
            } else {
                placeholderRow(icon: "tray", title: "这个目录是空的")
            }
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(visibleItems) { item in
                        contentRow(item)
                        Divider().opacity(0.35)
                    }
                }
                .animation(.easeOut(duration: 0.22), value: visibleItems.map(\.id))
            }
        }
    }

    private func placeholderRow(icon: String, title: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .light))
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
    }

    private var dropZone: some View {
        VStack(spacing: 9) {
            Image(systemName: "tray.and.arrow.down")
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(Palette.accent.opacity(0.8))

            VStack(spacing: 2) {
                Text("把文件拖到这里，或发一段文本")
                    .font(.system(size: 12, weight: .medium))
                Text("拖进来的文件会复制到共享目录，局域网设备随即可见")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                SolidButton(title: "添加文件", symbol: "plus") { addFilesViaPanel() }
                OutlineButton(title: "发文本", symbol: "text.bubble") { showComposer = true }
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.10), style: StrokeStyle(lineWidth: 1.5, dash: [7, 5]))
        )
    }

    private var fileSearchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.tertiary)
            TextField("搜索文件名或文本内容", text: $fileQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 11.5))
            if !fileQuery.isEmpty {
                Button {
                    fileQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help("清除搜索")
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 28)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.045))
        )
    }

    // MARK: - 混合列表排序

    private var trimmedQuery: String {
        fileQuery.trimmingCharacters(in: .whitespaces)
    }

    private var matchedFiles: [ShareEntry] {
        let query = trimmedQuery
        guard !query.isEmpty else { return model.fileEntries }
        return model.fileEntries.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    /// 文本没有目录层级，只在共享根目录参与列表
    private var matchedTexts: [TextSnippet] {
        guard model.browsePath.isEmpty else { return [] }
        let query = trimmedQuery
        guard !query.isEmpty else { return model.snippets }
        return model.snippets.filter { $0.content.localizedCaseInsensitiveContains(query) }
    }

    private var visibleItems: [ContentItem] {
        let files = matchedFiles
        let dirs = files.filter(\.isDirectory)
        let plain = files.filter { !$0.isDirectory }
        let texts = matchedTexts.sorted { $0.createdAt > $1.createdAt }

        func ordered(_ list: [ShareEntry]) -> [ShareEntry] {
            let sorted: [ShareEntry]
            switch sortKey {
            case .name:
                sorted = list.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            case .size:
                sorted = list.sorted { $0.size < $1.size }
            case .date:
                sorted = list.sorted { $0.modified < $1.modified }
            }
            return sortAscending ? sorted : Array(sorted.reversed())
        }

        // 目录恒排在最前
        let dirItems = ordered(dirs).map(ContentItem.file)

        switch sortKey {
        case .date:
            // 时间排序：文本与文件按时间一起排，谁新谁在上
            let mixed: [ContentItem] = ordered(plain).map(ContentItem.file) + texts.map(ContentItem.text)
            return dirItems + mixed.sorted { sortAscending ? $0.date < $1.date : $0.date > $1.date }
        case .name, .size:
            // 文本没有名称和大小，固定落在文件之后，内部按时间倒序
            return dirItems + ordered(plain).map(ContentItem.file) + texts.map(ContentItem.text)
        }
    }

    private var selectedItems: [ContentItem] {
        visibleItems.filter { selection.contains($0.id) }
    }

    private var selectedFiles: [ShareEntry] {
        selectedItems.compactMap(\.file)
    }

    private var selectedTexts: [TextSnippet] {
        selectedItems.compactMap(\.text)
    }

    private var sortMenu: some View {
        Menu {
            ForEach(FileSortKey.allCases) { key in
                Button {
                    if sortKey == key {
                        sortAscending.toggle()
                    } else {
                        sortKey = key
                        sortAscending = (key != .date)
                    }
                } label: {
                    let mark = sortKey == key ? (sortAscending ? " ↑" : " ↓") : ""
                    Label("\(key.title)\(mark)", systemImage: sortKey == key ? "checkmark" : key.symbol)
                }
            }
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("排序：\(sortKey.title)\(sortAscending ? "升序" : "降序")")
    }

    // MARK: - 行

    private func contentRow(_ item: ContentItem) -> some View {
        let picked = selection.contains(item.id)
        return HoverSurface(corner: 8, hover: 0.06) { _ in
            HStack(spacing: 9) {
                rowIcon(item, picked: picked)

                VStack(alignment: .leading, spacing: 1) {
                    Text(rowTitle(item))
                        .font(.system(size: 12.5, weight: item.file?.isDirectory == true ? .semibold : .regular))
                        .lineLimit(1)
                    Text(rowSubtitle(item))
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)
                rowActions(item)
            }
            .padding(.vertical, 5)
        }
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(picked ? Palette.accent.opacity(0.14) : Color.clear)
        )
        .contentShape(Rectangle())
        // 双击打开；单击选中（⌘ 切换、⇧ 连选），与访达一致
        .highPriorityGesture(TapGesture(count: 2).onEnded { openItem(item) })
        .onTapGesture { tapItem(item) }
        .contextMenu { rowMenu(item) }
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    @ViewBuilder
    private func rowIcon(_ item: ContentItem, picked: Bool) -> some View {
        Group {
            switch item {
            case .file(let entry):
                Image(nsImage: NSWorkspace.shared.icon(forFile: model.url(for: entry).path))
                    .resizable()
            case .text:
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Palette.accent.opacity(0.14))
                    .overlay(
                        Image(systemName: "text.alignleft")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Palette.accent)
                    )
            }
        }
        .frame(width: 26, height: 26)
        .overlay(alignment: .bottomTrailing) {
            if picked {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Palette.accent, Color(nsColor: .windowBackgroundColor))
                    .offset(x: 2, y: 2)
            }
        }
    }

    private func rowTitle(_ item: ContentItem) -> String {
        switch item {
        case .file(let entry):
            return entry.name
        case .text(let snippet):
            let line = snippet.content.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? "（空白文本）" : trimmed
        }
    }

    private func rowSubtitle(_ item: ContentItem) -> String {
        switch item {
        case .file(let entry):
            return "\(entry.isDirectory ? "文件夹" : bytesText(entry.size)) · \(dateText(entry.modified))"
        case .text(let snippet):
            return "文本 · \(snippet.content.count) 字符 · \(dateText(snippet.createdAt))"
        }
    }

    @ViewBuilder
    private func rowActions(_ item: ContentItem) -> some View {
        switch item {
        case .file(let entry):
            MiniButton(symbol: "arrow.up.forward.app", help: "在访达中显示") { model.revealEntry(entry) }
            MiniButton(symbol: "trash", help: "移到废纸篓") { requestDelete([.file(entry)]) }
        case .text(let snippet):
            MiniButton(symbol: "doc.on.doc", help: "复制全文") {
                copyToClipboard(snippet.content, feedback: "文本已复制")
            }
            MiniButton(symbol: "trash", help: "删除文本") { requestDelete([.text(snippet)]) }
        }
    }

    @ViewBuilder
    private func rowMenu(_ item: ContentItem) -> some View {
        switch item {
        case .file(let entry):
            Button("打开") { openItem(item) }
            Button("在访达中显示") { model.revealEntry(entry) }
            Divider()
            Button("复制链接") { copyLink(entry) }
            Divider()
            Button("移到废纸篓", role: .destructive) { requestDelete([.file(entry)]) }
        case .text(let snippet):
            Button("查看全文") { previewSnippet = snippet }
            Button("复制内容") { copyToClipboard(snippet.content, feedback: "文本已复制") }
            Divider()
            Button("删除", role: .destructive) { requestDelete([.text(snippet)]) }
        }
    }

    // MARK: - 选择

    private var selectionBar: some View {
        let picked = selectedItems
        let totalBytes = selectedFiles.reduce(Int64(0)) { $0 + $1.size }
        return HStack(spacing: 8) {
            Text("已选 \(picked.count) 项")
                .font(.system(size: 11, weight: .semibold))
            if totalBytes > 0 {
                Text(bytesText(totalBytes))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 6)
            SoftButton(title: "全选", symbol: "checkmark.circle") {
                selection = Set(visibleItems.map(\.id))
                selectionAnchor = visibleItems.first?.id
            }
            if picked.count == 1, let only = picked.first {
                if let file = only.file {
                    SoftButton(title: "复制链接", symbol: "link") { copyLink(file) }
                } else if let snippet = only.text {
                    SoftButton(title: "复制内容", symbol: "doc.on.doc") {
                        copyToClipboard(snippet.content, feedback: "文本已复制")
                    }
                }
            }
            SoftButton(title: "删除", symbol: "trash") { requestDelete(picked) }
            MiniButton(symbol: "xmark", help: "取消选择") {
                withAnimation(.easeOut(duration: 0.15)) { clearSelection() }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Palette.accent.opacity(0.12))
        )
    }

    private func tapItem(_ item: ContentItem) {
        let flags = NSEvent.modifierFlags
        if flags.contains(.shift), let anchor = selectionAnchor,
           let from = visibleItems.firstIndex(where: { $0.id == anchor }),
           let to = visibleItems.firstIndex(where: { $0.id == item.id }) {
            let bounds = from <= to ? from...to : to...from
            selection.formUnion(visibleItems[bounds].map(\.id))
            return
        }
        if flags.contains(.command) {
            if selection.contains(item.id) {
                selection.remove(item.id)
            } else {
                selection.insert(item.id)
            }
        } else {
            selection = [item.id]
        }
        selectionAnchor = item.id
    }

    private func openItem(_ item: ContentItem) {
        switch item {
        case .file(let entry):
            clearSelection()
            model.openEntry(entry)
        case .text(let snippet):
            previewSnippet = snippet
        }
    }

    private func clearSelection() {
        selection.removeAll()
        selectionAnchor = nil
    }

    private func copyLink(_ entry: ShareEntry) {
        guard let link = model.linkText(for: entry) else {
            showToast("共享未启动，暂无可用链接")
            return
        }
        copyToClipboard(link, feedback: "链接已复制")
    }

    // MARK: - 删除

    private func requestDelete(_ items: [ContentItem]) {
        pendingFiles = items.compactMap(\.file)
        pendingTexts = items.compactMap(\.text)
    }

    private var deleteItemCount: Int {
        pendingFiles.count + pendingTexts.count
    }

    private var deleteAlertTitle: String {
        deleteItemCount > 1 ? "删除 \(deleteItemCount) 项" : "删除项目"
    }

    private var deleteAlertMessage: String {
        if pendingFiles.isEmpty {
            return pendingTexts.count > 1
                ? "确定要删除这 \(pendingTexts.count) 条文本吗？删除后无法恢复。"
                : "确定要删除这条文本吗？删除后无法恢复。"
        }
        if pendingTexts.isEmpty {
            if pendingFiles.count == 1 {
                return "确定要把“\(pendingFiles[0].name)”移到废纸篓吗？"
            }
            return "确定要把这 \(pendingFiles.count) 项移到废纸篓吗？"
        }
        return "\(pendingFiles.count) 个文件将移到废纸篓（可恢复），\(pendingTexts.count) 条文本将被永久删除。"
    }

    private func confirmDelete() {
        let files = pendingFiles
        let texts = pendingTexts
        pendingFiles = []
        pendingTexts = []
        clearSelection()
        guard !files.isEmpty || !texts.isEmpty else { return }

        for snippet in texts { model.deleteSnippet(snippet) }

        if files.isEmpty {
            showToast(texts.count > 1 ? "已删除 \(texts.count) 条文本" : "已删除文本")
            return
        }

        let done = model.trashEntries(files)
        if texts.isEmpty {
            if files.count == 1 {
                showToast(done == 1 ? "已移到废纸篓" : "删除失败")
            } else {
                showToast(done == files.count ? "已删除 \(done) 项" : "已删除 \(done) / \(files.count) 项")
            }
        } else {
            showToast("已删除 \(done + texts.count) 项")
        }
    }

    // MARK: - 添加与拖放

    private func addFilesViaPanel() {
        let count = model.chooseFilesToShare()
        if count > 0 {
            showToast(count == 1 ? "已添加 1 个文件" : "已添加 \(count) 个文件")
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        var collected: [URL] = []
        let group = DispatchGroup()
        for provider in providers {
            group.enter()
            _ = provider.loadObject(ofClass: NSURL.self) { object, _ in
                DispatchQueue.main.async {
                    if let url = object as? URL { collected.append(url) }
                    group.leave()
                }
            }
        }
        group.notify(queue: .main) {
            let count = model.addFiles(collected)
            if count > 0 {
                showToast(count == 1 ? "已添加 1 个文件" : "已添加 \(count) 个文件")
            }
        }
        return true
    }

    // MARK: - 发送文本

    private var composerPopover: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("发送文本")
                .font(.system(size: 12, weight: .semibold))
            Text("发送后出现在共享列表里，局域网设备可直接复制。")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            TextEditor(text: $draftText)
                .font(.system(size: 12))
                .frame(width: 316, height: 104)
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.primary.opacity(0.045))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
                        )
                )
                .overlay(alignment: .topLeading) {
                    if draftText.isEmpty {
                        Text("输入要分享的文本…")
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 14)
                            .allowsHitTesting(false)
                    }
                }

            HStack(spacing: 8) {
                Text("\(draftText.count) 字符")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 6)
                SoftButton(title: "取消") { showComposer = false }
                SolidButton(title: "发送", symbol: "paperplane") { sendDraft() }
                    .keyboardShortcut(.return, modifiers: .command)
            }
        }
        .padding(14)
        .frame(width: 344)
    }

    private func sendDraft() {
        let text = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if model.sendText(text) {
            draftText = ""
            showComposer = false
            showToast(model.browsePath.isEmpty ? "文本已发送" : "文本已发送，回到根目录可查看")
        } else {
            showToast("发送失败：内容为空或超过 1MB")
        }
    }

    private func textPreviewSheet(_ snippet: TextSnippet) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "text.alignleft")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                Text("文本 · \(dateText(snippet.createdAt))")
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer(minLength: 8)
                Text("\(snippet.content.count) 字符")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }

            ScrollView {
                Text(snippet.content)
                    .font(.system(size: 12.5))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 220)

            HStack(spacing: 8) {
                Spacer(minLength: 0)
                SoftButton(title: "关闭") { previewSnippet = nil }
                SolidButton(title: "复制全文", symbol: "doc.on.doc") {
                    copyToClipboard(snippet.content, feedback: "文本已复制")
                }
            }
        }
        .padding(18)
        .frame(width: 520)
    }

    private func dateText(_ date: Date) -> String {
        Self.dateFormatter.string(from: date)
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "MM-dd HH:mm"
        return formatter
    }()

    // MARK: - 局域网发现

    private var peersCard: some View {
        Card(
            "局域网设备",
            systemImage: "network",
            trailing: AnyView(
                MiniButton(symbol: "arrow.clockwise", help: "重新发现", spinsOnTap: true) { model.refreshPeers() }
            ),
            minHeight: leftTopHeight
        ) {
            if model.peers.isEmpty {
                VStack(spacing: 4) {
                    Text("未发现其他设备")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("同一网络中的设备启动共享后，点右上角刷新")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else {
                ForEach(model.peers) { peer in
                    HStack(spacing: 8) {
                        Image(systemName: "laptopcomputer.and.iphone")
                            .font(.system(size: 14))
                            .foregroundStyle(Palette.accent)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(peer.name)
                                .font(.system(size: 11.5, weight: .medium))
                                .lineLimit(1)
                            Text("\(peer.host):\(peer.port)")
                                .font(.system(size: 9.5, design: .monospaced))
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        MiniButton(symbol: "safari", help: "在浏览器中打开") {
                            model.openInBrowser(peer.url)
                        }
                    }
                    .padding(.vertical, 5)
                    .contentShape(Rectangle())
                    .onTapGesture { model.openInBrowser(peer.url) }
                }
            }
        }
    }

    // MARK: - 设置

    private var settingsCard: some View {
        Card("设置", systemImage: "slider.horizontal.3") {
            VStack(spacing: 11) {
                SettingRow(
                    title: "端口",
                    subtitle: model.isRunning ? "停止共享后可修改" : "被占用时自动顺延"
                ) {
                    TextField("", value: $model.port, format: .number.grouping(.never))
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.center)
                        .frame(width: 66)
                        .disabled(model.isRunning)
                }

                Divider().opacity(0.45)

                SettingRow(title: "允许上传", subtitle: "局域网设备可写入文件") {
                    Toggle("", isOn: $model.allowUpload)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }

                SettingRow(title: "允许删除", subtitle: "删除的项目进入废纸篓") {
                    Toggle("", isOn: $model.allowDelete)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }

                SettingRow(title: "访问码", subtitle: "进入前需输入 6 位字母数字") {
                    Toggle("", isOn: $model.requireCode)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }

                if model.requireCode {
                    HStack(spacing: 8) {
                        TextField("访问码", text: $model.accessCode)
                            .textFieldStyle(.roundedBorder)
                            .multilineTextAlignment(.center)
                            .frame(width: 96)
                        SoftButton(title: "随机生成", symbol: "dice") { model.randomizeCode() }
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }

    private func bytesText(_ bytes: Int64) -> String {
        if bytes <= 0 { return "0 B" }
        return Self.byteFormatter.string(fromByteCount: bytes)
    }

    private static let byteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter
    }()
}

/// 共享列表里的一行：文件或文本。两者在界面上是同一类内容，只是来源不同。
enum ContentItem: Identifiable {
    case file(ShareEntry)
    case text(TextSnippet)

    var id: String {
        switch self {
        case .file(let entry): return "f:" + entry.id
        case .text(let snippet): return "t:" + snippet.id
        }
    }

    var file: ShareEntry? {
        if case .file(let entry) = self { return entry }
        return nil
    }

    var text: TextSnippet? {
        if case .text(let snippet) = self { return snippet }
        return nil
    }

    /// 排序用的时间：文件取修改时间，文本取发送时间
    var date: Date {
        file?.modified ?? text?.createdAt ?? .distantPast
    }
}

/// 传递卡片实测高度，用于两列首卡等高对齐
private enum FileSortKey: String, CaseIterable, Identifiable {
    case name, size, date

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: return "名称"
        case .size: return "大小"
        case .date: return "时间"
        }
    }

    var symbol: String {
        switch self {
        case .name: return "textformat.abc"
        case .size: return "arrow.up.arrow.down"
        case .date: return "clock"
        }
    }
}

private struct CardHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}
