import SwiftData
import SwiftUI

@main
struct DangQiApp: App {
    let container: ModelContainer

    init() {
        container = Self.makeContainer()
        let context = ModelContext(container)
        seedIfNeeded(context: context)
    }

    /// 创建数据容器。v1.1.3 及之前有个严重问题：持久化容器创建失败时
    /// 用 try? 静默退回内存存储，用户毫无察觉，数据每次重启都丢。
    /// v1.1 给 PartItem 加了无默认值的 laborFee，导致从 v1.0 升级的旧库
    /// 无法迁移，持久化容器每次创建都失败，于是每次启动都落在内存存储里。
    /// 现在的顺序：正常创建 → 失败则删掉无法迁移的旧库文件后重试
    /// （旧库数据已读不出来，删了才能恢复持久化；带默认值的模型
    /// 让大多数旧库能直接迁移成功，不走到删除这一步）
    /// → 实在不行才用内存容器（几乎不可能走到这里）。
    private static func makeContainer() -> ModelContainer {
        if let persistent = try? ModelContainer(for: Customer.self, ServiceRecord.self, PartItem.self) {
            return persistent
        }
        if let url = ModelConfiguration().url {
            let fm = FileManager.default
            let sidecars = [
                url,
                URL(fileURLWithPath: url.path + "-wal"),
                URL(fileURLWithPath: url.path + "-shm"),
            ]
            for file in sidecars {
                try? fm.removeItem(at: file)
            }
        }
        if let persistent = try? ModelContainer(for: Customer.self, ServiceRecord.self, PartItem.self) {
            return persistent
        }
        if let memory = try? ModelContainer(
            for: Customer.self, ServiceRecord.self, PartItem.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        ) {
            return memory
        }
        fatalError("无法创建数据容器")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
        .modelContainer(container)
    }
}
