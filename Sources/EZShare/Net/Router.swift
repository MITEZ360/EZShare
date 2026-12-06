import Foundation

struct AccessLog {
    let time: Date
    let peer: String
    let method: String
    let path: String
    let status: Int
    let bytes: Int64
}

enum UploadPlan {
    case reject(HTTPResponse)
    case stream(fileURL: URL, displayName: String)
}

final class Router {
    private let config: ConfigStore
    private var sessions = Set<String>()
    private let lock = NSLock()

    init(config: ConfigStore) {
        self.config = config
    }

    /// 供服务发布层读取当前共享配置（Bonjour TXT 需要知道是否启用访问码）。
    var snapshot: ShareSettings { config.snapshot() }

    // MARK: - 入口

    func handle(_ request: HTTPRequest) -> HTTPResponse {
        let settings = config.snapshot()

        switch request.path {
        case "/brand.png", "/favicon.ico":
            return WebAssets.brandPNG()
        case "/health":
            return .text("ok")
        case "/login":
            if request.method == "POST" { return handleLogin(request, settings: settings) }
            return .html(WebUI.login(error: nil, shareName: settings.shareName))
        case "/logout":
            lock.lock()
            if let token = request.cookie("ezshare_token") { sessions.remove(token) }
            lock.unlock()
            return HTTPResponse(
                status: 302,
                headers: [
                    "Location": "/login",
                    "Set-Cookie": "ezshare_token=; Path=/; Max-Age=0; HttpOnly; SameSite=Lax"
                ],
                body: .data(Data())
            )
        default:
            break
        }

        guard authorized(request) else {
            if prefersHTML(request) { return .redirect("/login") }
            return .json(["ok": false, "error": "需要访问码"], status: 401)
        }

        switch request.path {
        case "/":
            return handleListing(request, settings: settings)
        case "/text":
            return handleTextPage(request, settings: settings)
        case "/download":
            return handleDownload(request, settings: settings)
        case "/api/zip":
            return handleZip(request, settings: settings)
        case "/api/info":
            return .json([
                "ok": true,
                "name": settings.shareName,
                "allowUpload": settings.allowUpload,
                "allowDelete": settings.allowDelete,
                "requireCode": settings.requireCode,
                "version": 1
            ])
        case "/api/files":
            return handleFiles(request, settings: settings)
        case "/api/mkdir":
            return handleMkdir(request, settings: settings)
        case "/api/delete":
            return handleDelete(request, settings: settings)
        case "/api/texts":
            if request.method == "GET" { return handleTextsList() }
            return handleTextCreate(request, settings: settings)
        case "/api/text":
            return handleTextGet(request)
        case "/api/text/delete":
            return handleTextDelete(request, settings: settings)
        case "/api/text/download":
            return handleTextDownload(request)
        case "/api/upload":
            return .json(["ok": false, "error": "上传需使用流式请求"], status: 400)
        default:
            return .html(WebUI.errorPage(status: 404, message: "找不到这个地址"), status: 404)
        }
    }

    /// 上传请求需要在连接层流式写入磁盘，这里先做鉴权与目标解析。
    func uploadPlan(for request: HTTPRequest) -> UploadPlan {
        let settings = config.snapshot()
        guard authorized(request) else {
            return .reject(.json(["ok": false, "error": "需要访问码"], status: 401))
        }
        guard settings.allowUpload else {
            return .reject(.json(["ok": false, "error": "共享端已关闭上传"], status: 403))
        }
        guard let rawName = request.query["name"], let name = PathResolver.sanitizeName(rawName) else {
            return .reject(.json(["ok": false, "error": "文件名无效"], status: 400))
        }
        let directoryRelative = request.query["dir"] ?? ""
        guard let directory = PathResolver.resolve(directoryRelative, in: settings.rootURL) else {
            return .reject(.json(["ok": false, "error": "目录越界"], status: 403))
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            return .reject(.json(["ok": false, "error": "目标目录不存在"], status: 404))
        }
        let fileURL = PathResolver.uniqueURL(for: name, in: directory)
        return .stream(fileURL: fileURL, displayName: fileURL.lastPathComponent)
    }

    // MARK: - 鉴权

    private func authorized(_ request: HTTPRequest) -> Bool {
        let settings = config.snapshot()
        guard settings.requireCode, !settings.accessCode.isEmpty else { return true }
        guard let token = request.cookie("ezshare_token"), !token.isEmpty else { return false }
        lock.lock()
        defer { lock.unlock() }
        return sessions.contains(token)
    }

    private func prefersHTML(_ request: HTTPRequest) -> Bool {
        (request.header("accept") ?? "").contains("text/html")
    }

    private func handleLogin(_ request: HTTPRequest, settings: ShareSettings) -> HTTPResponse {
        let form = HTTPParser.formBody(request.bodyString)
        let code = (form["code"] ?? "").trimmingCharacters(in: .whitespaces)
        guard !settings.accessCode.isEmpty, code == settings.accessCode else {
            return .html(WebUI.login(error: "访问码不正确", shareName: settings.shareName), status: 401)
        }
        let token = UUID().uuidString
        lock.lock()
        sessions.insert(token)
        lock.unlock()
        return HTTPResponse(
            status: 302,
            headers: [
                "Location": "/",
                "Set-Cookie": "ezshare_token=\(token); Path=/; HttpOnly; SameSite=Lax"
            ],
            body: .data(Data())
        )
    }

    // MARK: - 目录

    private func handleListing(_ request: HTTPRequest, settings: ShareSettings) -> HTTPResponse {
        let relative = (request.query["path"] ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let target = PathResolver.resolve(relative, in: settings.rootURL) else {
            return .html(WebUI.errorPage(status: 403, message: "路径超出共享目录"), status: 403)
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: target.path, isDirectory: &isDirectory) else {
            return .html(WebUI.errorPage(status: 404, message: "目录不存在"), status: 404)
        }
        if !isDirectory.boolValue {
            return fileResponse(target, request: request)
        }
        let entries = FileLister.entries(in: target)
        let normalized = PathResolver.relativePath(of: target, in: settings.rootURL)
        let html = WebUI.listing(relativePath: normalized, entries: entries, settings: settings)
        return .html(html)
    }

    /// 供其他端“加入共享”后读取目录内容；与网页列表同源，但返回 JSON。
    private func handleFiles(_ request: HTTPRequest, settings: ShareSettings) -> HTTPResponse {
        guard request.method == "GET" else {
            return .json(["ok": false, "error": "方法不允许"], status: 405)
        }
        let relative = (request.query["path"] ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let target = PathResolver.resolve(relative, in: settings.rootURL) else {
            return .json(["ok": false, "error": "路径越界"], status: 403)
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: target.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            return .json(["ok": false, "error": "目录不存在"], status: 404)
        }
        let normalized = PathResolver.relativePath(of: target, in: settings.rootURL)
        let entries: [[String: Any]] = FileLister.entries(in: target).map { entry in
            let path = normalized.isEmpty ? entry.name : "\(normalized)/\(entry.name)"
            return [
                "name": entry.name,
                "path": path,
                "isDirectory": entry.isDirectory,
                "size": entry.size,
                "modified": Self.iso8601.string(from: entry.modified)
            ] as [String: Any]
        }
        return .json([
            "ok": true,
            "path": normalized,
            "entries": entries,
            "allowUpload": settings.allowUpload,
            "allowDelete": settings.allowDelete
        ])
    }

    private func handleDownload(_ request: HTTPRequest, settings: ShareSettings) -> HTTPResponse {
        guard let relative = request.query["path"], !relative.isEmpty else {
            return .html(WebUI.errorPage(status: 400, message: "缺少 path 参数"), status: 400)
        }
        guard let target = PathResolver.resolve(relative, in: settings.rootURL) else {
            return .html(WebUI.errorPage(status: 403, message: "路径超出共享目录"), status: 403)
        }
        return fileResponse(target, request: request)
    }

    private func fileResponse(_ url: URL, request: HTTPRequest) -> HTTPResponse {
        let manager = FileManager.default
        var isDirectory: ObjCBool = false
        guard manager.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
            return .html(WebUI.errorPage(status: 404, message: "文件不存在"), status: 404)
        }
        let size = Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)

        var headers: [String: String] = [
            "Content-Type": MimeType.of(url),
            "Accept-Ranges": "bytes",
            "Content-Disposition": disposition(for: url)
        ]

        var start: Int64 = 0
        var end: Int64 = size > 0 ? size - 1 : 0
        var status = 200

        if let rawRange = request.header("range"),
           let parsed = parseRange(rawRange, size: size) {
            start = parsed.0
            end = parsed.1
            status = 206
            headers["Content-Range"] = "bytes \(start)-\(end)/\(size)"
        } else if request.header("range") != nil && size > 0 {
            return HTTPResponse(
                status: 416,
                headers: ["Content-Range": "bytes */\(size)"],
                body: .data(Data())
            )
        }

        let length = size == 0 ? 0 : end - start + 1
        headers["Content-Length"] = "\(length)"
        return HTTPResponse(
            status: status,
            headers: headers,
            body: .file(url: url, offset: start, length: length)
        )
    }

    // MARK: - 打包下载

    /// `GET /api/zip?dir=<目录>&names=<JSON 数组>`：把当前目录或选中的项目打成一个 zip。
    /// 名字来自网页里勾选的行；不传 names 表示整个目录。
    private func handleZip(_ request: HTTPRequest, settings: ShareSettings) -> HTTPResponse {
        guard request.method == "GET" else {
            return .json(["ok": false, "error": "方法不允许"], status: 405)
        }
        let relative = (request.query["dir"] ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let directory = PathResolver.resolve(relative, in: settings.rootURL) else {
            return .json(["ok": false, "error": "路径越界"], status: 403)
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            return .json(["ok": false, "error": "目录不存在"], status: 404)
        }

        var requested: [String] = []
        if let raw = request.query["names"], !raw.isEmpty,
           let data = raw.data(using: .utf8),
           let list = try? JSONSerialization.jsonObject(with: data) as? [String] {
            requested = list
        }

        // 只接受当前目录下的直接子项，避免目录穿越。
        var targets: [String] = []
        for name in requested {
            guard !name.isEmpty, name != ".", name != "..",
                  !name.contains("/"), !name.contains("\\") else { continue }
            let candidate = directory.appendingPathComponent(name)
            guard FileManager.default.fileExists(atPath: candidate.path) else { continue }
            targets.append(name)
        }
        if !requested.isEmpty && targets.isEmpty {
            return .json(["ok": false, "error": "选中的项目都不存在"], status: 404)
        }

        let manager = FileManager.default
        let workDirectory = manager.temporaryDirectory.appendingPathComponent("EZShareZip", isDirectory: true)
        try? manager.createDirectory(at: workDirectory, withIntermediateDirectories: true)

        // 顺手清掉一小时前留下的临时包
        if let old = try? manager.contentsOfDirectory(
            at: workDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) {
            for url in old {
                let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
                if Date().timeIntervalSince(date) > 3600 { try? manager.removeItem(at: url) }
            }
        }

        let zipURL = workDirectory.appendingPathComponent("\(UUID().uuidString).zip")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        process.currentDirectoryURL = directory
        var arguments = ["-r", "-X", "-q", zipURL.path, "--"]
        if targets.isEmpty {
            arguments.append("./")
        } else {
            arguments.append(contentsOf: targets.map { "./" + $0 })
        }
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return .json(["ok": false, "error": "打包失败：\(error.localizedDescription)"], status: 500)
        }
        guard process.terminationStatus == 0,
              let attributes = try? manager.attributesOfItem(atPath: zipURL.path),
              let size = attributes[.size] as? Int64, size > 0 else {
            try? manager.removeItem(at: zipURL)
            return .json(["ok": false, "error": "打包失败"], status: 500)
        }

        let base = (targets.count == 1 ? targets[0] : settings.shareName)
        let stamp = Self.zipStamp.string(from: Date())
        let name = "\(base)-\(stamp).zip"
        return HTTPResponse(
            status: 200,
            headers: [
                "Content-Type": "application/zip",
                "Content-Length": "\(size)",
                "Content-Disposition": "attachment; filename=\"ezshare-\(stamp).zip\"; filename*=UTF-8''\(name.urlEncoded)"
            ],
            body: .file(url: zipURL, offset: 0, length: size)
        )
    }

    private static let zipStamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmm"
        return formatter
    }()

    private func disposition(for url: URL) -> String {
        let name = url.lastPathComponent
        let inlineTypes: Set<String> = ["image", "video", "audio"]
        let type = MimeType.of(url)
        let inline = inlineTypes.contains(where: { type.hasPrefix($0) }) || type.hasPrefix("text/plain") || type.hasPrefix("application/pdf")
        let mode = inline ? "inline" : "attachment"

        let ascii = name.unicodeScalars.map { scalar -> Character in
            scalar.isASCII && scalar.value >= 32 && scalar.value < 127 && scalar != "\"" ? Character(scalar) : "_"
        }
        let fallback = String(ascii)
        return "\(mode); filename=\"\(fallback)\"; filename*=UTF-8''\(name.urlEncoded)"
    }

    private func parseRange(_ header: String, size: Int64) -> (Int64, Int64)? {
        guard size > 0, header.lowercased().hasPrefix("bytes=") else { return nil }
        let spec = header.dropFirst(6).split(separator: ",").first.map(String.init) ?? ""
        let parts = spec.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }

        let startText = String(parts[0]).trimmingCharacters(in: .whitespaces)
        let endText = String(parts[1]).trimmingCharacters(in: .whitespaces)

        if startText.isEmpty {
            guard let suffix = Int64(endText), suffix > 0 else { return nil }
            let start = max(0, size - suffix)
            return (start, size - 1)
        }
        guard let start = Int64(startText), start < size else { return nil }
        if endText.isEmpty { return (start, size - 1) }
        guard let end = Int64(endText), end >= start else { return nil }
        return (start, min(end, size - 1))
    }

    // MARK: - 文本共享

    private func handleTextPage(_ request: HTTPRequest, settings: ShareSettings) -> HTTPResponse {
        guard request.method == "GET" else {
            return .json(["ok": false, "error": "方法不允许"], status: 405)
        }
        let html = WebUI.textPage(snippets: TextStore.shared.list(), settings: settings)
        return .html(html)
    }

    private func handleTextsList() -> HTTPResponse {
        let items: [[String: Any]] = TextStore.shared.list().map { snippet in
            [
                "id": snippet.id,
                "content": snippet.content,
                "createdAt": Self.iso8601.string(from: snippet.createdAt)
            ] as [String: Any]
        }
        return .json(["ok": true, "items": items])
    }

    private func handleTextCreate(_ request: HTTPRequest, settings: ShareSettings) -> HTTPResponse {
        guard request.method == "POST" else {
            return .json(["ok": false, "error": "方法不允许"], status: 405)
        }
        guard settings.allowUpload else {
            return .json(["ok": false, "error": "共享端已关闭写入"], status: 403)
        }
        guard let content = request.jsonBody["content"] as? String else {
            return .json(["ok": false, "error": "内容为空"], status: 400)
        }
        guard let snippet = TextStore.shared.add(content) else {
            return .json(["ok": false, "error": "内容为空或超过 1MB 上限"], status: 400)
        }
        return .json(["ok": true, "id": snippet.id])
    }

    private func handleTextGet(_ request: HTTPRequest) -> HTTPResponse {
        guard let id = request.query["id"], let snippet = TextStore.shared.find(id: id) else {
            return .json(["ok": false, "error": "文本不存在"], status: 404)
        }
        return .json(["ok": true, "content": snippet.content, "createdAt": Self.iso8601.string(from: snippet.createdAt)])
    }

    private func handleTextDelete(_ request: HTTPRequest, settings: ShareSettings) -> HTTPResponse {
        guard request.method == "POST" else {
            return .json(["ok": false, "error": "方法不允许"], status: 405)
        }
        guard settings.allowDelete else {
            return .json(["ok": false, "error": "共享端已关闭删除"], status: 403)
        }
        guard let id = request.jsonBody["id"] as? String, !id.isEmpty else {
            return .json(["ok": false, "error": "缺少 id"], status: 400)
        }
        guard TextStore.shared.remove(id: id) else {
            return .json(["ok": false, "error": "文本不存在"], status: 404)
        }
        return .json(["ok": true])
    }

    private func handleTextDownload(_ request: HTTPRequest) -> HTTPResponse {
        guard let id = request.query["id"], let snippet = TextStore.shared.find(id: id) else {
            return .html(WebUI.errorPage(status: 404, message: "文本不存在"), status: 404)
        }
        let name = "文本-\(Self.fileStamp.string(from: snippet.createdAt)).txt"
        return HTTPResponse(
            status: 200,
            headers: [
                "Content-Type": "text/plain; charset=utf-8",
                "Content-Disposition": "attachment; filename=\"text.txt\"; filename*=UTF-8''\(name.urlEncoded)"
            ],
            body: .data(Data(snippet.content.utf8))
        )
    }

    private static let iso8601: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    private static let fileStamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter
    }()

    // MARK: - 写操作

    private func handleMkdir(_ request: HTTPRequest, settings: ShareSettings) -> HTTPResponse {
        guard settings.allowUpload else {
            return .json(["ok": false, "error": "共享端已关闭写入"], status: 403)
        }
        let body = request.jsonBody
        guard let name = PathResolver.sanitizeName(body["name"] as? String ?? "") else {
            return .json(["ok": false, "error": "文件夹名称无效"], status: 400)
        }
        let relative = body["dir"] as? String ?? ""
        guard let parent = PathResolver.resolve(relative, in: settings.rootURL) else {
            return .json(["ok": false, "error": "目录越界"], status: 403)
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: parent.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            return .json(["ok": false, "error": "上级目录不存在"], status: 404)
        }
        let target = parent.appendingPathComponent(name)
        guard !FileManager.default.fileExists(atPath: target.path) else {
            return .json(["ok": false, "error": "同名项目已存在"], status: 409)
        }
        do {
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
            return .json(["ok": true])
        } catch {
            return .json(["ok": false, "error": error.localizedDescription], status: 500)
        }
    }

    private func handleDelete(_ request: HTTPRequest, settings: ShareSettings) -> HTTPResponse {
        guard settings.allowDelete else {
            return .json(["ok": false, "error": "共享端已关闭删除"], status: 403)
        }
        let relative = (request.jsonBody["path"] as? String ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !relative.isEmpty else {
            return .json(["ok": false, "error": "不能删除共享根目录"], status: 400)
        }
        guard let target = PathResolver.resolve(relative, in: settings.rootURL) else {
            return .json(["ok": false, "error": "路径越界"], status: 403)
        }
        guard FileManager.default.fileExists(atPath: target.path) else {
            return .json(["ok": false, "error": "项目不存在"], status: 404)
        }
        do {
            try FileManager.default.trashItem(at: target, resultingItemURL: nil)
            return .json(["ok": true])
        } catch {
            return .json(["ok": false, "error": error.localizedDescription], status: 500)
        }
    }
}
