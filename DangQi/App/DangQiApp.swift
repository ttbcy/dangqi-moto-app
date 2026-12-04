import SwiftData
import SwiftUI

@main
struct DangQiApp: App {
    let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(for: Customer.self, ServiceRecord.self, PartItem.self)
            let context = ModelContext(container)
            seedIfNeeded(context: context)
        } catch {
            fatalError("无法创建数据容器: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
        .modelContainer(container)
    }
}
