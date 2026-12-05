import SwiftUI

/// 主界面：首页 / 客户 / 提醒 / 统计 / 我的
struct ContentView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(selectedTab: $selectedTab)
                .tabItem {
                    Label("首页", systemImage: "house.fill")
                }
                .tag(0)

            CustomerListView()
                .tabItem {
                    Label("客户", systemImage: "person.2.fill")
                }
                .tag(1)

            RemindersView()
                .tabItem {
                    Label("提醒", systemImage: "bell.fill")
                }
                .tag(2)

            StatsView()
                .tabItem {
                    Label("统计", systemImage: "chart.bar.fill")
                }
                .tag(3)

            SettingsView()
                .tabItem {
                    Label("我的", systemImage: "gearshape.fill")
                }
                .tag(4)
        }
        .tint(Color.racingOrange)
        .hideKeyboardOnTap()
        .scrollDismissesKeyboard(.interactively)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Customer.self, ServiceRecord.self, PartItem.self], inMemory: true)
}
