import SwiftData
import SwiftUI

@main
struct DangQiApp: App {
    let container: ModelContainer

    init() {
        // 优先用持久化存储；如果存储文件损坏导致创建失败，退回内存存储，
        // 保证 App 能打开、不闪退（数据不持久化，但可正常使用；下次启动会再次尝试持久化）。
        // 只有内存容器也创建失败这种几乎不可能的情况才会触发 fatalError。
        if let persistent = try? ModelContainer(for: Customer.self, ServiceRecord.self, PartItem.self) {
            container = persistent
        } else if let memory = try? ModelContainer(
            for: Customer.self, ServiceRecord.self, PartItem.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        ) {
            container = memory
        } else {
            fatalError("无法创建数据容器")
        }
        let context = ModelContext(container)
        seedIfNeeded(context: context)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
        .modelContainer(container)
    }
}
