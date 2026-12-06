import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    private let refreshTimer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()
    @State private var contentTab = 0
    @State private var toastText: String?
    @State private var toastHideTask: DispatchWorkItem?
    @State private var draftText = ""
    @State private var isDropTarget = false
    @State private var pendingDelete: [ShareEntry] = []
    @State private var fileQuery = ""
    @State private var sortKey: FileSortKey = .name
    @State private var sortAscending = true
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
                        addressCard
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
                        Spacer(minLength: 0)
                    }
                    .frame(width: 356)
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
        .alert(pendingDelete.count > 1 ? "删除 \(pendingDelete.count) 项" : "删除项目", isPresented: Binding(
            get: { !pendingDelete.isEmpty },
            set: { if !$0 { pendingDelete = [] } }
        )) {
            Button("取消", role: .cancel) { pendingDelete = [] }
            Button("移到废纸篓", role: .destructive) {
                let targets = pendingDelete
                pendingDelete = []
                selection.removeAll()
                selectionAnchor = nil
                guard !targets.isEmpty else { return }
                let done = model.trashEntries(targets)
                if targets.count == 1 {
                    showToast(done == 1 ? "已移到废纸篓" : "删除失败")
                } else {
                    showToast(done == targets.count ? "已删除 \(done) 项" : "已删除 \(done) / \(targets.count) 项")
                }
            }
        } message: {
            Text(pendingDelete.count > 1
                 ? "确定要把这 \(pendingDelete.count) 项移到废纸篓吗？"
                 : "确定要把“\(pendingDelete.first?.name ?? "")”移到废纸篓吗？")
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
        Card("访问地址", systemImage: "network") {
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 6) {
                    if model.urls.isEmpty {
                        missingAddressView
                    } else {
                        ForEach(model.urls, id: \.self) { url in
                            addressRow(url)
                        }
                    }
                    if !model.isRunning {
                        Text("启动共享后，局域网内的设备即可通过以上地址访问")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 2)
                    }
                }
                .opacity(model.urls.isEmpty ? 1 : (model.isRunning ? 1 : 0.5))

                VStack(spacing: 5) {
                    if let primary = model.primaryURL {
                        QRCodeView(text: primary)
                            .frame(width: 88, height: 88)
                            .opacity(model.isRunning ? 1 : 0.4)
                        Text("扫码打开")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var missingAddressView: some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 12))
                .foregroundStyle(Palette.warning)
            Text("未检测到局域网地址")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Spacer(minLength: 6)
            SoftButton(title: "重新检测") { model.refreshAddresses() }
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.primary.opacity(0.045))
        )
    }

    private func addressRow(_ url: String) -> some View {
        HoverSurface(corner: 9, base: 0.045, hover: 0.09, pointer: false) { _ in
            HStack(spacing: 6) {
                Text(url)
                    .font(.system(size: 12.5, design: .monospaced))
                    .textSelection(.enabled)
                    .lineLimit(1)
                Spacer(minLength: 6)
                MiniButton(symbol: "doc.on.doc", help: "复制地址") { copyToClipboard(url, feedback: "地址已复制") }
                MiniButton(symbol: "safari", help: "在浏览器中打开") { model.openInBrowser(url) }
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
        }
    }

    // MARK: - 共享内容

    private var contentCard: some View {
        Card(
            "共享内容",
            systemImage: "square.grid.2x2",
            trailing: AnyView(
                Picker("", selection: $contentTab) {
                    Text("文件").tag(0)
                    Text("文本").tag(1)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 128)
            ),
            fillHeight: true
        ) {
            VStack(spacing: 8) {
                if contentTab == 0 {
                    fileBrowser
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else {
                    snippetList
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .animation(.easeOut(duration: 0.2), value: contentTab)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var fileBrowser: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                if !model.browsePath.isEmpty {
                    MiniButton(symbol: "chevron.left", help: "上一级") { model.goUp() }
                }
                Text(model.browseDisplayName)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.head)
                Spacer(minLength: 6)
                ValueChip(text: "\(model.fileEntries.count) 项")
                sortMenu
                SoftButton(title: "添加文件", symbol: "plus") {
                    let count = model.chooseFilesToShare()
                    if count > 0 {
                        showToast(count == 1 ? "已添加 1 个文件" : "已添加 \(count) 个文件")
                    }
                }
            }
            .padding(.bottom, 8)
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Palette.accent, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .opacity(isDropTarget ? 1 : 0)
            )

            if model.fileEntries.count > 6 {
                fileSearchField
                    .padding(.bottom, 8)
            }

            if model.fileEntries.isEmpty {
                VStack(spacing: 5) {
                    Image(systemName: "tray")
                        .font(.system(size: 18, weight: .light))
                        .foregroundStyle(.tertiary)
                    Text("这个目录是空的")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
            } else if filteredEntries.isEmpty {
                VStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16, weight: .light))
                        .foregroundStyle(.tertiary)
                    Text("没有匹配「\(fileQuery)」的项目")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(visibleEntries) { entry in
                            fileRow(entry)
                            Divider().opacity(0.35)
                        }
                    }
                    .animation(.easeOut(duration: 0.22), value: filteredEntries.map(\.id))
                }
            }
            if !selectedEntries.isEmpty {
                selectionBar
                    .padding(.top, 8)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(.easeOut(duration: 0.18), value: selectedEntries.count)
        .onChange(of: model.browsePath) { _ in
            selection.removeAll()
            selectionAnchor = nil
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTarget) { providers in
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
        // 撑满卡片剩余空间，ScrollView 才有可压缩的高度上限（否则长列表直接顶出窗口）
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var filteredEntries: [ShareEntry] {
        let query = fileQuery.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return model.fileEntries }
        return model.fileEntries.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    private var fileSearchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.tertiary)
            TextField("筛选当前目录的文件", text: $fileQuery)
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
                .help("清除筛选")
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 28)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.045))
        )
    }

    private func fileRow(_ entry: ShareEntry) -> some View {
        let picked = selection.contains(entry.id)
        return HoverSurface(corner: 8, hover: 0.06) { _ in
            HStack(spacing: 9) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: model.url(for: entry).path))
                    .resizable()
                    .frame(width: 26, height: 26)
                    .overlay(alignment: .bottomTrailing) {
                        if picked {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Palette.accent, Color(nsColor: .windowBackgroundColor))
                                .offset(x: 2, y: 2)
                        }
                    }

                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.name)
                        .font(.system(size: 12.5, weight: entry.isDirectory ? .semibold : .regular))
                        .lineLimit(1)
                    Text("\(entry.isDirectory ? "文件夹" : bytesText(entry.size)) · \(dateText(entry.modified))")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 6)

                MiniButton(symbol: "arrow.up.forward.app", help: "在访达中显示") {
                    model.revealEntry(entry)
                }
                MiniButton(symbol: "trash", help: "移到废纸篓") {
                    pendingDelete = [entry]
                }
            }
            .padding(.vertical, 5)
        }
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(picked ? Palette.accent.opacity(0.14) : Color.clear)
        )
        .contentShape(Rectangle())
        // 双击打开；单击选中（⌘ 切换、⇧ 连选），与访达一致
        .highPriorityGesture(TapGesture(count: 2).onEnded { handleOpen(entry) })
        .onTapGesture { handleTap(entry) }
        .contextMenu {
            Button("打开") { handleOpen(entry) }
            Button("在访达中显示") { model.revealEntry(entry) }
            Divider()
            Button("复制链接") { copyLink(entry) }
            Divider()
            Button("移到废纸篓", role: .destructive) { pendingDelete = [entry] }
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    // MARK: - 排序与多选

    private var visibleEntries: [ShareEntry] {
        let base = filteredEntries
        func order(_ list: [ShareEntry]) -> [ShareEntry] {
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
        // 目录恒排在文件前面
        return order(base.filter(\.isDirectory)) + order(base.filter { !$0.isDirectory })
    }

    private var selectedEntries: [ShareEntry] {
        visibleEntries.filter { selection.contains($0.id) }
    }

    private var sortMenu: some View {
        Menu {
            ForEach(FileSortKey.allCases) { key in
                Button {
                    if sortKey == key {
                        sortAscending.toggle()
                    } else {
                        sortKey = key
                        sortAscending = true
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

    private var selectionBar: some View {
        let picked = selectedEntries
        let total = picked.reduce(Int64(0)) { $0 + $1.size }
        return HStack(spacing: 8) {
            Text("已选 \(picked.count) 项")
                .font(.system(size: 11, weight: .semibold))
            if total > 0 {
                Text(bytesText(total))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 6)
            SoftButton(title: "全选", symbol: "checkmark.circle") {
                selection = Set(visibleEntries.map(\.id))
                selectionAnchor = visibleEntries.first?.id
            }
            if picked.count == 1, let only = picked.first {
                SoftButton(title: "复制链接", symbol: "link") { copyLink(only) }
            }
            SoftButton(title: "移到废纸篓", symbol: "trash") { pendingDelete = picked }
            MiniButton(symbol: "xmark", help: "取消选择") {
                withAnimation(.easeOut(duration: 0.15)) {
                    selection.removeAll()
                    selectionAnchor = nil
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Palette.accent.opacity(0.12))
        )
    }

    private func copyLink(_ entry: ShareEntry) {
        guard let link = model.linkText(for: entry) else {
            showToast("共享未启动，暂无可用链接")
            return
        }
        copyToClipboard(link, feedback: "链接已复制")
    }

    private func handleTap(_ entry: ShareEntry) {
        let flags = NSEvent.modifierFlags
        if flags.contains(.shift), let anchor = selectionAnchor,
           let from = visibleEntries.firstIndex(where: { $0.id == anchor }),
           let to = visibleEntries.firstIndex(where: { $0.id == entry.id }) {
            let bounds = from <= to ? from...to : to...from
            selection.formUnion(visibleEntries[bounds].map(\.id))
            return
        }
        if flags.contains(.command) {
            if selection.contains(entry.id) {
                selection.remove(entry.id)
            } else {
                selection.insert(entry.id)
            }
        } else {
            selection = [entry.id]
        }
        selectionAnchor = entry.id
    }

    private func handleOpen(_ entry: ShareEntry) {
        selection.removeAll()
        selectionAnchor = nil
        model.openEntry(entry)
    }

    private var snippetList: some View {
        VStack(spacing: 8) {
            textComposer
            if model.snippets.isEmpty {
                VStack(spacing: 5) {
                    Image(systemName: "text.bubble")
                        .font(.system(size: 18, weight: .light))
                        .foregroundStyle(.tertiary)
                    Text("还没有共享的文本")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(model.snippets, id: \.id) { snippet in
                            snippetRow(snippet)
                            Divider().opacity(0.35)
                        }
                    }
                    .animation(.easeOut(duration: 0.22), value: model.snippets.map(\.id))
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var textComposer: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("发送文本")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.secondary)

            TextEditor(text: $draftText)
                .font(.system(size: 12))
                .frame(height: 62)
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

            HStack(spacing: 6) {
                Text("\(draftText.count) 字符")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 6)
                SoftButton(title: "发送到共享", symbol: "paperplane") { sendDraft() }
            }
        }
    }

    private func sendDraft() {
        let text = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if model.sendText(text) {
            draftText = ""
            showToast("文本已发送")
        } else {
            showToast("发送失败：内容为空或超过 1MB")
        }
    }

    private func snippetRow(_ snippet: TextSnippet) -> some View {
        HoverSurface(corner: 8, hover: 0.06, pointer: false) { _ in
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(snippet.content.replacingOccurrences(of: "\n", with: " "))
                        .font(.system(size: 11.5))
                        .lineLimit(2)
                    Text("\(dateText(snippet.createdAt)) · \(snippet.content.count) 字符")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 6)

                VStack(spacing: 2) {
                    MiniButton(symbol: "doc.on.doc", help: "复制全文") { copyToClipboard(snippet.content, feedback: "文本已复制") }
                    MiniButton(symbol: "trash", help: "删除") { model.deleteSnippet(snippet) }
                }
            }
            .padding(.vertical, 6)
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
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

/// 传递卡片实测高度，用于两列首卡等高对齐
private enum FileSortKey: String, CaseIterable, Identifiable {
    case name, size, date

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: return "名称"
        case .size: return "大小"
        case .date: return "修改时间"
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
