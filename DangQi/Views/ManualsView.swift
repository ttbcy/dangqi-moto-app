import PDFKit
import SwiftUI

/// 维修手册精准搜索：按品牌/车型搜，搜到一款车后列出它的手册。
/// 可下载的点开后在线下载官方 PDF（缓存到本地再打开）；官方入口用 Safari 打开；
/// 没有公开免费手册的如实说明，不编造。PDF 不打进包（69MB 超 50MB 上限），只打包索引。
struct ManualsView: View {
    @State private var searchText = ""
    @State private var selectedBrand: String? = nil

    private var brands: [String] { BikeDatabase.brands }

    private var filtered: [BikeModel] {
        BikeDatabase.search(query: searchText, brand: selectedBrand)
    }

    var body: some View {
        List {
            Section {
                Text("按品牌/车型精准搜索，搜到一款车后列出它的手册：可下载的点开在线下载后打开；官方入口用 Safari 打开；没有公开免费手册的如实说明，不编造。官方维修手册基本不提供免费下载。")
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
            }
            .listRowBackground(Color.clear)

            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ManualBrandChip(title: "全部品牌", selected: selectedBrand == nil) {
                            selectedBrand = nil
                        }
                        ForEach(brands, id: \.self) { brand in
                            ManualBrandChip(title: brand, selected: selectedBrand == brand) {
                                selectedBrand = (selectedBrand == brand) ? nil : brand
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
            }

            Section(header: Text("共 \(filtered.count) 款车型")) {
                ForEach(filtered) { bike in
                    NavigationLink(destination: ManualListView(bike: bike)) {
                        ManualModelRow(bike: bike)
                    }
                    .listRowBackground(Color.cardBackground)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.garageBackground)
        .navigationTitle("维修手册")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "搜品牌 / 车型，如 Bonneville T120")
        .hideKeyboardOnTap()
        .scrollDismissesKeyboard(.interactively)
    }
}

private struct ManualBrandChip: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(selected ? .white : Color.mutedText)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(selected ? Color.racingOrange : Color.white.opacity(0.1))
                .cornerRadius(16)
        }
        .buttonStyle(.plain)
    }
}

/// 手册搜索里的一款车型：显示可下载手册数 / 官方入口 / 暂无
private struct ManualModelRow: View {
    let bike: BikeModel

    private var manuals: [ManualEntry] {
        ManualStore.manuals(for: bike)
    }

    private var portals: [ManualEntry] {
        ManualStore.portals(for: bike)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(bike.displayName)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Text("\(bike.displacementCc)cc")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Color.racingOrange)
            }
            if manuals.isEmpty && portals.isEmpty {
                Text("暂无公开免费手册")
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
            } else if manuals.isEmpty {
                Text("官方入口 \(portals.count) 条")
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
            } else {
                Text("可下载 \(manuals.count) 本手册")
                    .font(.system(size: 13))
                    .foregroundColor(Color.racingOrange)
            }
        }
        .padding(.vertical, 2)
    }
}

/// 一款车的手册列表：可下载的 + 品牌官方入口 + 暂无说明
struct ManualListView: View {
    let bike: BikeModel

    private var manuals: [ManualEntry] {
        ManualStore.manuals(for: bike)
    }

    private var portals: [ManualEntry] {
        ManualStore.portals(for: bike)
    }

    var body: some View {
        List {
            Section {
                BikeRow(bike: bike)
                    .listRowBackground(Color.cardBackground)
            }

            if !manuals.isEmpty {
                Section("可下载的手册") {
                    ForEach(manuals) { manual in
                        NavigationLink(destination: ManualDownloadView(manual: manual, portalURL: portalURL(for: manual))) {
                            ManualRow(manual: manual)
                        }
                        .listRowBackground(Color.cardBackground)
                    }
                }
            }

            if !portals.isEmpty {
                Section("官方入口") {
                    ForEach(portals) { portal in
                        Button {
                            if let url = portal.officialURL {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            ManualRow(manual: portal)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.cardBackground)
                    }
                }
            }

            if manuals.isEmpty && portals.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("暂无公开免费手册，请向经销商索取")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                        Text(ManualStore.notFoundNote(for: bike) ?? "该车型的官方手册未提供免费公开下载，说明书以随车纸质版和经销商为准。")
                            .font(.system(size: 13))
                            .foregroundColor(Color.mutedText)
                    }
                    .listRowBackground(Color.cardBackground)
                }
            }

            Section {
                Text("手册语言以索引标注为准；英文手册可在阅读器里用系统翻译翻成中文（不做整本机翻）。")
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
            }
            .listRowBackground(Color.clear)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.garageBackground)
        .navigationTitle(bike.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// 该手册所在品牌的用户手册官方入口（供阅读器里的“翻译中文”用 Safari 打开在线版）
    private func portalURL(for manual: ManualEntry) -> URL? {
        ManualStore.portals(forBrand: manual.brand)
            .first { $0.kind == .user }?.officialURL
            ?? ManualStore.portals(forBrand: manual.brand).first?.officialURL
    }
}

/// 一本手册的行：标题、种类、年份、语言、状态
private struct ManualRow: View {
    let manual: ManualEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(manual.title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                statusBadge
            }
            HStack(spacing: 8) {
                Text(manual.kind.title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.15))
                    .cornerRadius(8)
                if let year = manual.modelYear {
                    Text("\(year) 款")
                        .font(.system(size: 13))
                        .foregroundColor(Color.mutedText)
                }
                Text(manual.language.label)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(manual.language == .zh ? .white : Color.racingOrange)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(manual.language == .zh ? Color.white.opacity(0.15) : Color.racingOrange.opacity(0.2))
                    .cornerRadius(8)
                if let size = manual.fileSizeBytes, size > 0 {
                    Text(String(format: "%.1f MB", Double(size) / 1024 / 1024))
                        .font(.system(size: 13))
                        .foregroundColor(Color.mutedText)
                }
            }
            if let notes = manual.notes, !notes.isEmpty {
                Text(notes)
                    .font(.system(size: 12))
                    .foregroundColor(Color.mutedText)
            }
            if manual.status == .officialLink {
                Text("官方入口 · Safari 打开（收费/需登录的手册以官方页面为准）")
                    .font(.system(size: 12))
                    .foregroundColor(Color.mutedText)
            }
        }
        .padding(.vertical, 2)
    }

    private var statusBadge: some View {
        Text(manual.status.label)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(manual.status == .downloadable ? Color.racingOrange : Color.white.opacity(0.15))
            .cornerRadius(10)
    }
}

// MARK: - 下载并打开手册

/// 可下载手册的下载页：在线下载官方 PDF，缓存到本地再打开；下载失败提示并给官方链接。
struct ManualDownloadView: View {
    let manual: ManualEntry
    var portalURL: URL? = nil
    @StateObject private var downloader = ManualDownloader()
    @State private var localURL: URL?

    var body: some View {
        Group {
            if let url = localURL ?? downloader.downloadedURL {
                ManualReaderView(fileURL: url, manual: manual, portalURL: portalURL)
            } else {
                downloadContent
            }
        }
        .navigationTitle(manual.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if let cached = downloader.cachedURL(for: manual) {
                localURL = cached
            }
        }
    }

    private var downloadContent: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(manual.title)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                    HStack(spacing: 8) {
                        Text(manual.kind.title)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.15))
                            .cornerRadius(8)
                        Text(manual.language.label)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Color.racingOrange)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.racingOrange.opacity(0.2))
                            .cornerRadius(8)
                        if let size = manual.fileSizeBytes, size > 0 {
                            Text(String(format: "约 %.1f MB", Double(size) / 1024 / 1024))
                                .font(.system(size: 13))
                                .foregroundColor(Color.mutedText)
                        }
                    }
                    if let notes = manual.notes, !notes.isEmpty {
                        Text(notes)
                            .font(.system(size: 13))
                            .foregroundColor(Color.mutedText)
                    }
                    Text("手册来自厂家官方下载链接，下载后缓存在本机，下次直接打开，不占安装包体积。")
                        .font(.system(size: 13))
                        .foregroundColor(Color.mutedText)
                }
                .listRowBackground(Color.cardBackground)
            }

            Section {
                if downloader.isDownloading {
                    VStack(alignment: .leading, spacing: 8) {
                        ProgressView(value: downloader.progress)
                            .tint(Color.racingOrange)
                        Text("正在下载… \(Int(downloader.progress * 100))%")
                            .font(.system(size: 14))
                            .foregroundColor(Color.mutedText)
                    }
                } else {
                    Button {
                        downloader.download(manual)
                    } label: {
                        Label("下载并打开", systemImage: "arrow.down.doc.fill")
                            .font(.system(size: 17, weight: .bold))
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .buttonStyle(OrangeButtonStyle())
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                if let error = downloader.errorMessage {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(error)
                            .font(.system(size: 14))
                            .foregroundColor(.red)
                        if let url = manual.downloadURL {
                            Button("在 Safari 中打开官方链接") {
                                UIApplication.shared.open(url)
                            }
                            .foregroundColor(Color.racingOrange)
                        }
                        Button("重试") {
                            downloader.download(manual)
                        }
                        .foregroundColor(Color.racingOrange)
                    }
                }
            }
            .listRowBackground(Color.cardBackground)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.garageBackground)
    }
}

// MARK: - 手册阅读器（PDFKit，文字可选）

/// PDF 阅读器控制器：供“复制本页文字”取当前页文本、标记文件损坏
final class ManualPDFController: ObservableObject {
    weak var pdfView: PDFView?
    @Published var documentFailed = false

    func currentPageText() -> String? {
        pdfView?.currentPage?.string
    }
}

/// 内置/已下载手册阅读器：PDFKit，文字保持可选（长按选中英文段落，用系统菜单里的“翻译”翻成中文）。
/// “翻译中文”按钮不做整本机翻：有在线官方版时去 Safari 用自带整页翻译；只有本地文件时提示选词翻译并可复制本页文字。
struct ManualReaderView: View {
    let fileURL: URL
    let manual: ManualEntry
    var portalURL: URL? = nil
    @StateObject private var controller = ManualPDFController()
    @State private var showTranslateSheet = false
    @State private var showCopiedAlert = false

    var body: some View {
        Group {
            if controller.documentFailed {
                ContentUnavailableView(
                    "手册文件损坏",
                    systemImage: "doc",
                    description: Text("下载的文件无法打开，请删除后重新下载，或在 Safari 中打开官方链接。")
                )
            } else {
                ManualPDFKitView(url: fileURL, controller: controller)
            }
        }
        .navigationTitle(manual.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if manual.language == .en {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("翻译中文") {
                        showTranslateSheet = true
                    }
                }
            }
        }
        .sheet(isPresented: $showTranslateSheet) {
            TranslateSheet(manual: manual, portalURL: portalURL, controller: controller, onCopied: {
                showCopiedAlert = true
            })
        }
        .alert("已复制本页文字", isPresented: $showCopiedAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text("已复制到剪贴板，可以粘贴到翻译 App 里翻。")
        }
    }
}

/// “翻译中文”说明页：不接付费翻译 API、不做整本机翻，只给系统自带的办法
private struct TranslateSheet: View {
    let manual: ManualEntry
    var portalURL: URL? = nil
    let controller: ManualPDFController
    var onCopied: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("这本手册是英文的。App 不做整本机翻，也不用付费翻译，下面是 iOS 自带的两个办法：")
                        .font(.system(size: 14))
                        .foregroundColor(Color.mutedText)
                }
                .listRowBackground(Color.clear)

                if let url = portalURL {
                    Section("办法一：在 Safari 里整页翻译") {
                        Button {
                            if UIApplication.shared.canOpenURL(url) {
                                UIApplication.shared.open(url)
                            }
                            dismiss()
                        } label: {
                            Label("在 Safari 中打开并用自带翻译翻成中文", systemImage: "safari.fill")
                                .foregroundColor(Color.racingOrange)
                        }
                        Text("Safari 打开官方在线版后，点地址栏的翻译按钮，整页翻成中文。")
                            .font(.system(size: 13))
                            .foregroundColor(Color.mutedText)
                    }
                    .listRowBackground(Color.cardBackground)
                }

                Section("办法二：在 PDF 里选词翻译") {
                    Text("在手册页面上长按选中一段英文，点系统菜单里的“翻译”，就能翻成中文。")
                        .font(.system(size: 14))
                    Button {
                        if let text = controller.currentPageText(), !text.isEmpty {
                            UIPasteboard.general.string = text
                            dismiss()
                            onCopied()
                        }
                    } label: {
                        Label("复制本页文字", systemImage: "doc.on.doc")
                            .foregroundColor(Color.racingOrange)
                    }
                    Text("复制本页文字后，可以粘贴到翻译 App 里翻。")
                        .font(.system(size: 13))
                        .foregroundColor(Color.mutedText)
                }
                .listRowBackground(Color.cardBackground)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.garageBackground)
            .navigationTitle("翻译中文")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

/// PDFKit 画布封装：文字保持可选，不做任何限制；文件损坏时标记失败
private struct ManualPDFKitView: UIViewRepresentable {
    let url: URL
    let controller: ManualPDFController

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        if let document = PDFDocument(url: url) {
            view.document = document
        } else {
            DispatchQueue.main.async {
                controller.documentFailed = true
            }
        }
        controller.pdfView = view
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {}
}
