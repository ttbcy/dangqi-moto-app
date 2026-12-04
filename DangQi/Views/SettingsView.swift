import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// 我的：关于、导入导出与数据管理
struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Customer.createdAt) private var customers: [Customer]

    @State private var showClearConfirm = false
    @State private var showClearedAlert = false
    @State private var showReseedAlert = false
    @State private var showImportPicker = false
    @State private var shareURL: URL?
    @State private var showExportError = false
    @State private var exportErrorMessage = ""
    @State private var showImportResult = false
    @State private var importMessage = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: "wrench.and.screwdriver.fill")
                            .font(.system(size: 28))
                            .foregroundColor(Color.racingOrange)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("荡骑机车工作室")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)
                            Text("版本 1.1 · 客户建档工具")
                                .font(.system(size: 13))
                                .foregroundColor(Color.mutedText)
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("导入导出") {
                    Button {
                        exportPDF()
                    } label: {
                        Label("导出客户资料 PDF", systemImage: "doc.richtext")
                    }
                    Button {
                        exportBackup()
                    } label: {
                        Label("导出备份文件", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        showImportPicker = true
                    } label: {
                        Label("导入备份文件", systemImage: "square.and.arrow.down")
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("PDF 只能用来查看和打印，不能导入。")
                        Text("要在不同手机和 iPad 之间同步客户资料：先在这台设备上点“导出备份文件”，把备份文件发到另一台设备，再在另一台设备上点“导入备份文件”选择该文件即可。")
                    }
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
                }

                Section("数据管理") {
                    Button(role: .destructive) {
                        showClearConfirm = true
                    } label: {
                        Label("清空示例数据", systemImage: "trash")
                    }
                    Button {
                        seedSampleData(context: modelContext)
                        showReseedAlert = true
                    } label: {
                        Label("恢复示例数据", systemImage: "arrow.counterclockwise")
                    }
                }

                Section("说明") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("全部客户资料只保存在本机，不上传任何服务器。")
                        Text("保养提醒短信会打开系统短信 App，内容已预填，由你在短信 App 内点一下发送。")
                        Text("改装清单可在改装记录里查看，也可导出分享给客户。")
                        Text("摩托车数据库提供车型与保养机油量参考，机油量以车辆说明书为准。")
                    }
                    .font(.system(size: 14))
                    .foregroundColor(Color.mutedText)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.garageBackground)
            .navigationTitle("我的")
            .sheet(item: $shareURL) { url in
                ActivityView(activityItems: [url])
            }
            .fileImporter(
                isPresented: $showImportPicker,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                importBackup(result: result)
            }
            .alert("清空全部数据？", isPresented: $showClearConfirm) {
                Button("清空", role: .destructive) {
                    deleteAllData(context: modelContext)
                    showClearedAlert = true
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("将删除全部客户档案、服务记录与改装清单，无法恢复。")
            }
            .alert("已清空", isPresented: $showClearedAlert) {
                Button("好", role: .cancel) {}
            }
            .alert("示例数据已恢复", isPresented: $showReseedAlert) {
                Button("好", role: .cancel) {}
            }
            .alert("导出失败", isPresented: $showExportError) {
                Button("好", role: .cancel) {}
            } message: {
                Text(exportErrorMessage)
            }
            .alert("导入备份", isPresented: $showImportResult) {
                Button("好", role: .cancel) {}
            } message: {
                Text(importMessage)
            }
        }
    }

    private func exportPDF() {
        do {
            let url = try BackupService.exportPDF(customers: customers)
            shareURL = url
        } catch {
            exportErrorMessage = "生成 PDF 失败：\(error.localizedDescription)"
            showExportError = true
        }
    }

    private func exportBackup() {
        do {
            let url = try BackupService.exportJSON(customers: customers)
            shareURL = url
        } catch {
            exportErrorMessage = "生成备份文件失败：\(error.localizedDescription)"
            showExportError = true
        }
    }

    private func importBackup(result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            do {
                let summary = try BackupService.importBackup(from: url, context: modelContext)
                importMessage = summary.message
            } catch {
                importMessage = error.localizedDescription
            }
            showImportResult = true
        case .failure:
            importMessage = "未能读取所选文件，请重试。"
            showImportResult = true
        }
    }
}

/// 系统分享面板（UIActivityViewController）
struct ActivityView: UIViewControllerRepresentable {
    var activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

extension URL: Identifiable {
    public var id: String { absoluteString }
}
