import Foundation

/// 维修手册种类
enum ManualKind {
    case user    // 用户手册（manual_type = owners）
    case repair  // 维修手册（manual_type = service）

    var title: String {
        switch self {
        case .user: return "用户手册"
        case .repair: return "维修手册"
        }
    }
}

/// 手册语言（索引里标注，列表里显示）
enum ManualLanguage {
    case zh
    case en

    var label: String {
        switch self {
        case .zh: return "中文"
        case .en: return "英文"
        }
    }
}

/// 手册状态（按索引 status）
enum ManualStatus {
    case downloadable   // 已收录官方 CDN 直链：App 内下载后缓存打开
    case officialLink   // 官方入口：Safari 打开官方页面（收费/需登录的手册就是这种）
    case notFound       // 暂无公开免费手册

    var label: String {
        switch self {
        case .downloadable: return "可下载"
        case .officialLink: return "官方入口"
        case .notFound: return "暂无公开手册"
        }
    }
}

/// 一本手册（来自 manuals-index.json；PDF 不打进包，在线下载后缓存）
struct ManualEntry: Identifiable, Hashable {
    var id: String { "\(brand)|\(model ?? "")|\(title)|\(modelYear ?? 0)" }
    var brand: String
    /// 车型；品牌级入口（官方链接 / 未找到）时为 nil
    var model: String?
    var modelYear: Int?
    var title: String
    var kind: ManualKind
    var language: ManualLanguage
    /// 可下载手册的官方 CDN 直链（status == downloaded）
    var downloadURL: URL?
    /// 官方入口链接（status == official-link-only）
    var officialURL: URL?
    /// 缓存文件名（local_file 的文件名部分）
    var fileName: String?
    var fileSizeBytes: Int?
    var notes: String?
    var status: ManualStatus

    var urlValue: URL? {
        downloadURL ?? officialURL
    }
}

/// 手册索引（manuals-index.json，顶层为数组，每条字段见 parseEntry）：
/// {"brand": "Honda", "model": "CB500F", "model_year": 2022, "manual_type": "owners",
///  "language": "EN", "source_url": "https://...pdf", "local_file": "honda/xxx.pdf",
///  "status": "downloaded", "file_size_bytes": 4818125, "notes": "133页"}
/// 官方维修手册基本拿不到免费版：维修手册 0 本免费下载，索引里只有官方购买/经销商入口。
enum ManualStore {
    static let all: [ManualEntry] = load()

    /// 可下载的手册数
    static var downloadableCount: Int {
        all.filter { $0.status == .downloadable }.count
    }

    /// 某款车的可下载手册（model 字段可能含 "/" 分隔的多款车型，如 "CB500F / CB500FA"；
    /// 升仕型号在索引里带 ZT 前缀如 "ZT350-R"，数据库里只记 "350R"，比对时去掉开头的 zt）
    static func manuals(for bike: BikeModel) -> [ManualEntry] {
        all.filter { entry in
            guard entry.status == .downloadable, let model = entry.model else { return false }
            let bikeKey = modelKey(bike.model)
            return model.split(separator: "/").contains { part in
                let key = modelKey(String(part))
                return !key.isEmpty && (key == bikeKey || key.contains(bikeKey) || bikeKey.contains(key))
            }
        }
    }

    /// 某品牌的官方入口（用户手册入口 + 维修手册购买/经销商入口）
    /// 注意：索引里的品牌是英文（如 Zontes），数据库里的品牌是中文（如 升仕），
    /// 用 bike.brandEn 对照，不能直接拿中文品牌去比。
    static func portals(for bike: BikeModel) -> [ManualEntry] {
        all.filter { $0.status == .officialLink && brandMatches($0.brand, bike: bike) }
    }

    /// 某品牌官方入口（按索引品牌名直接查，供阅读器里的“翻译中文”找在线版）
    static func portals(forBrand brand: String) -> [ManualEntry] {
        all.filter {
            $0.status == .officialLink
                && $0.brand.localizedCaseInsensitiveCompare(brand) == .orderedSame
        }
    }

    /// 某品牌的“未找到”说明（有则返回 notes）
    static func notFoundNote(for bike: BikeModel) -> String? {
        all.first { $0.status == .notFound && brandMatches($0.brand, bike: bike) }?.notes
    }

    /// 索引品牌（英文）与数据库品牌对照：优先用 brandEn，个别不一致的用别名表补
    private static let brandAliases: [String: [String]] = [
        "Gaojin": ["GK", "高金"],
    ]

    private static func brandMatches(_ indexBrand: String, bike: BikeModel) -> Bool {
        let candidates = [bike.brandEn, bike.brand] + (brandAliases[indexBrand] ?? [])
        return candidates.contains {
            $0.localizedCaseInsensitiveCompare(indexBrand) == .orderedSame
        }
    }

    /// 型号比对键：小写、去空格/·/-，再去掉开头的 zt（如 ZT350-R → 350r）
    private static func modelKey(_ text: String) -> String {
        var key = normalize(text)
        if key.hasPrefix("zt"), key.dropFirst(2).first?.isNumber == true {
            key = String(key.dropFirst(2))
        }
        return key
    }

    // MARK: - 加载

    private static func load() -> [ManualEntry] {
        guard let url = Bundle.main.url(forResource: "manuals-index", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data),
              let list = json as? [[String: Any]]
        else {
            return []
        }
        return list.compactMap { parseEntry($0) }
    }

    private static func parseEntry(_ dict: [String: Any]) -> ManualEntry? {
        func string(_ keys: String...) -> String? {
            for key in keys {
                if let value = dict[key] as? String, !value.isEmpty {
                    return value
                }
            }
            return nil
        }
        func int(_ keys: String...) -> Int? {
            for key in keys {
                if let value = dict[key] as? Int {
                    return value
                }
                if let value = dict[key] as? NSNumber {
                    return value.intValue
                }
            }
            return nil
        }
        guard let brand = string("brand") else { return nil }
        let statusRaw = string("status") ?? ""
        let status: ManualStatus
        switch statusRaw {
        case "downloaded": status = .downloadable
        case "official-link-only": status = .officialLink
        default: status = .notFound
        }
        let kindRaw = (string("manual_type", "kind", "type") ?? "").lowercased()
        let kind: ManualKind = (kindRaw.contains("service") || kindRaw.contains("repair") || kindRaw.contains("维修")) ? .repair : .user
        let languageRaw = (string("language", "lang") ?? "").lowercased()
        let language: ManualLanguage = (languageRaw.contains("zh") || languageRaw.contains("中文") || languageRaw.contains("cn")) ? .zh : .en
        let sourceURL = string("source_url", "url", "link", "official_url").flatMap { URL(string: $0) }
        let model = string("model")
        let modelYear = int("model_year", "year")
        // 标题：有 model 时用“车型 + 手册种类（+ 年份）”；品牌级入口用品牌 + 种类
        let title: String
        if let explicit = string("title", "name") {
            title = explicit
        } else if let model = model {
            var text = "\(model) \(kind.title)"
            if let year = modelYear {
                text += "（\(year) 款）"
            }
            title = text
        } else {
            title = "\(brand)官方\(kind.title)入口"
        }
        let localFile = string("local_file", "file", "path", "filename")
        let fileName = localFile.map { ($0 as NSString).lastPathComponent }
        return ManualEntry(
            brand: brand,
            model: model,
            modelYear: modelYear,
            title: title,
            kind: kind,
            language: language,
            downloadURL: status == .downloadable ? sourceURL : nil,
            officialURL: status == .officialLink ? sourceURL : nil,
            fileName: fileName,
            fileSizeBytes: int("file_size_bytes"),
            notes: string("notes"),
            status: status
        )
    }

    private static func normalize(_ text: String) -> String {
        text.lowercased().replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "·", with: "")
            .replacingOccurrences(of: "-", with: "")
    }
}

// MARK: - 手册下载（在线下载官方 CDN 直链，缓存到本地再打开）

/// 下载器：URLSession 下载任务 + 进度回调。PDF 不打进包（69MB 超过 50MB 上限），
/// 只在用户点开某本手册时才下载，下载完缓存到 Caches/Manuals，下次直接打开。
final class ManualDownloader: NSObject, ObservableObject, URLSessionDownloadDelegate {
    @Published var progress: Double = 0
    @Published var isDownloading = false
    @Published var errorMessage: String?
    @Published var downloadedURL: URL?

    private var currentManual: ManualEntry?
    private lazy var session: URLSession = URLSession(configuration: .default, delegate: self, delegateQueue: nil)

    static func cacheDirectory() -> URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Manuals", isDirectory: true)
    }

    /// 已缓存的文件（有则直接打开，不用重新下载）
    func cachedURL(for manual: ManualEntry) -> URL? {
        guard let fileName = manual.fileName, !fileName.isEmpty else { return nil }
        let url = Self.cacheDirectory().appendingPathComponent(fileName)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func download(_ manual: ManualEntry) {
        guard let url = manual.downloadURL else { return }
        if let cached = cachedURL(for: manual) {
            downloadedURL = cached
            return
        }
        currentManual = manual
        isDownloading = true
        progress = 0
        errorMessage = nil
        downloadedURL = nil
        session.downloadTask(with: url).resume()
    }

    // MARK: URLSessionDownloadDelegate

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let value = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
        DispatchQueue.main.async { [weak self] in
            self?.progress = value
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        guard let manual = currentManual,
              let fileName = manual.fileName
        else {
            DispatchQueue.main.async { [weak self] in
                self?.isDownloading = false
                self?.errorMessage = "下载完成但无法保存，请重试。"
            }
            return
        }
        do {
            let directory = Self.cacheDirectory()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let destination = directory.appendingPathComponent(fileName)
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.moveItem(at: location, to: destination)
            DispatchQueue.main.async { [weak self] in
                self?.isDownloading = false
                self?.progress = 1
                self?.downloadedURL = destination
            }
        } catch {
            DispatchQueue.main.async { [weak self] in
                self?.isDownloading = false
                self?.errorMessage = "保存失败：\(error.localizedDescription)"
            }
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error = error else { return }
        DispatchQueue.main.async { [weak self] in
            self?.isDownloading = false
            self?.errorMessage = "下载失败：\(error.localizedDescription)"
        }
    }
}
