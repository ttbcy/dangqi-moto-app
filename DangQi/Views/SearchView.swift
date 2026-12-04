import SwiftData
import SwiftUI

/// 搜索与分组：按姓名/电话/车型/项目搜记录，按月或按项目分组
struct SearchView: View {
    @Query(sort: \Customer.name) private var customers: [Customer]
    @State private var searchText = ""
    @State private var grouping: Grouping = .byMonth

    enum Grouping: String, CaseIterable {
        case byMonth = "按月分组"
        case byProject = "按项目分组"
    }

    /// 所有记录（带所属客户）
    private var allEntries: [(customer: Customer, record: ServiceRecord)] {
        customers.flatMap { customer in
            customer.records.map { (customer, $0) }
        }
    }

    private var filteredEntries: [(customer: Customer, record: ServiceRecord)] {
        let keyword = searchText.trimmingCharacters(in: .whitespaces)
        if keyword.isEmpty {
            return allEntries.sorted { $0.record.date > $1.record.date }
        }
        return allEntries.filter { entry in
            let customer = entry.customer
            let record = entry.record
            if customer.name.localizedCaseInsensitiveContains(keyword) { return true }
            if customer.phone.localizedCaseInsensitiveContains(keyword) { return true }
            if customer.wechat.localizedCaseInsensitiveContains(keyword) { return true }
            if customer.bikeModel.localizedCaseInsensitiveContains(keyword) { return true }
            if customer.plate.localizedCaseInsensitiveContains(keyword) { return true }
            if record.items.contains(where: { $0.localizedCaseInsensitiveContains(keyword) }) { return true }
            return false
        }
        .sorted { $0.record.date > $1.record.date }
    }

    /// 按月分组：键为 "yyyy年M月"
    private var monthGroups: [(key: String, entries: [(customer: Customer, record: ServiceRecord)])] {
        let grouped = Dictionary(grouping: filteredEntries) { monthText($0.record.date) }
        return grouped.keys.sorted(by: >).map { key in
            (key, grouped[key] ?? [])
        }
    }

    /// 按项目分组：一条记录有多个项目时，会出现在每个项目组里
    private var projectGroups: [(key: String, entries: [(customer: Customer, record: ServiceRecord)])] {
        var grouped: [String: [(customer: Customer, record: ServiceRecord)]] = [:]
        for entry in filteredEntries {
            if entry.record.items.isEmpty {
                grouped[entry.record.type.rawValue, default: []].append(entry)
            } else {
                for item in entry.record.items {
                    grouped[item, default: []].append(entry)
                }
            }
        }
        return grouped.keys.sorted().map { key in
            (key, grouped[key] ?? [])
        }
    }

    var body: some View {
        List {
            Picker("分组方式", selection: $grouping) {
                ForEach(Grouping.allCases, id: \.self) { g in
                    Text(g.rawValue).tag(g)
                }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))

            let groups = grouping == .byMonth ? monthGroups : projectGroups
            if groups.isEmpty {
                Text(searchText.isEmpty ? "暂无记录" : "没有找到相关记录")
                    .foregroundColor(Color.mutedText)
                    .listRowBackground(Color.clear)
            } else {
                ForEach(groups, id: \.key) { group in
                    Section(header: Text("\(group.key) · \(group.entries.count) 条")) {
                        ForEach(group.entries, id: \.record.id) { entry in
                            NavigationLink(destination: CustomerDetailView(customer: entry.customer)) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(entry.customer.displayName)
                                            .font(.system(size: 16, weight: .bold))
                                            .foregroundColor(.white)
                                        ServiceTypeBadge(type: entry.record.type)
                                        Spacer()
                                        Text(moneyText(entry.record.total))
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundColor(Color.racingOrange)
                                    }
                                    Text("\(entry.customer.bikeModel) · \(entry.record.items.joined(separator: "、"))")
                                        .font(.system(size: 14))
                                        .foregroundColor(Color.mutedText)
                                    Text(dateText(entry.record.date))
                                        .font(.system(size: 13))
                                        .foregroundColor(Color.mutedText)
                                }
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.garageBackground)
        .navigationTitle("搜索与分组")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "搜姓名 / 电话 / 车型 / 项目")
    }
}
