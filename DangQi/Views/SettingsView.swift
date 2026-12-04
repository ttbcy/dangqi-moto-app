import SwiftUI

/// 我的：关于与数据管理
struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var showClearConfirm = false
    @State private var showClearedAlert = false
    @State private var showReseedAlert = false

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
                            Text("版本 1.0 · 客户建档工具")
                                .font(.system(size: 13))
                                .foregroundColor(Color.mutedText)
                        }
                    }
                    .padding(.vertical, 6)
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
                    }
                    .font(.system(size: 14))
                    .foregroundColor(Color.mutedText)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.garageBackground)
            .navigationTitle("我的")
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
        }
    }
}
