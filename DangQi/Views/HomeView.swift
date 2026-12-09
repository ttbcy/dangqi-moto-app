import SwiftData
import SwiftUI

/// 首页：店名横幅、快捷入口、今日到期、本月概览、最近记录
struct HomeView: View {
    @Binding var selectedTab: Int
    @Query(sort: \Customer.createdAt, order: .reverse) private var customers: [Customer]

    @State private var showNewCustomer = false
    @State private var showPickCustomer = false
    @State private var showMaintenancePage = false
    @State private var recordCustomer: Customer?

    private var dueCustomers: [Customer] {
        customers.filter { $0.isDue }
    }

    private var allRecords: [ServiceRecord] {
        customers.flatMap { $0.records }.sorted { $0.date > $1.date }
    }

    private var thisMonthRecords: [ServiceRecord] {
        let calendar = Calendar.current
        return allRecords.filter { calendar.isDate($0.date, equalTo: Date(), toGranularity: .month) }
    }

    private var thisMonthRevenue: Double {
        thisMonthRecords.reduce(0) { $0 + $1.total }
    }

    private func customer(of record: ServiceRecord) -> Customer? {
        customers.first { $0.records.contains { $0.id == record.id } }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // 店名横幅
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "wrench.and.screwdriver.fill")
                                .font(.system(size: 28))
                                .foregroundColor(Color.racingOrange)
                            Spacer()
                            Text("\(dueCustomers.count) 人待提醒")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.racingOrange)
                                .cornerRadius(12)
                        }
                        Text("荡骑机车工作室")
                            .font(.system(size: 34, weight: .heavy))
                            .foregroundColor(.white)
                        Text("摩托车改装 · 保养 · 维修")
                            .font(.system(size: 15))
                            .foregroundColor(Color.mutedText)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        LinearGradient(
                            colors: [Color(red: 0.25, green: 0.14, blue: 0.06), Color.cardBackground],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .cornerRadius(20)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.cardBorder, lineWidth: 1)
                    )

                    // 快捷入口
                    HStack(spacing: 12) {
                        QuickEntryButton(title: "新建客户", icon: "person.badge.plus") {
                            showNewCustomer = true
                        }
                        QuickEntryButton(title: "新增记录", icon: "wrench.fill") {
                            showPickCustomer = true
                        }
                        QuickEntryButton(title: "保养", icon: "wrench.and.screwdriver.fill") {
                            showMaintenancePage = true
                        }
                        QuickEntryButton(title: "发提醒", icon: "message.fill") {
                            selectedTab = 2
                        }
                    }

                    // 摩托车数据库入口
                    NavigationLink(destination: BikeDatabaseView()) {
                        HStack(spacing: 12) {
                            Image(systemName: "book.fill")
                                .font(.system(size: 20))
                                .foregroundColor(Color.racingOrange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("摩托车数据库")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.white)
                                Text("查车型 · 保养机油量（\(BikeDatabase.all.count) 款在售车型）")
                                    .font(.system(size: 13))
                                    .foregroundColor(Color.mutedText)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundColor(Color.mutedText)
                        }
                        .padding(16)
                        .background(Color.cardBackground)
                        .cornerRadius(16)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.cardBorder, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)

                    // 维修手册入口
                    NavigationLink(destination: ManualsView()) {
                        HStack(spacing: 12) {
                            Image(systemName: "wrench.and.screwdriver.fill")
                                .font(.system(size: 20))
                                .foregroundColor(Color.racingOrange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("维修手册")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.white)
                                Text("按车型搜手册 · 已收录 \(ManualStore.downloadableCount) 本可下载手册")
                                    .font(.system(size: 13))
                                    .foregroundColor(Color.mutedText)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundColor(Color.mutedText)
                        }
                        .padding(16)
                        .background(Color.cardBackground)
                        .cornerRadius(16)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.cardBorder, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)

                    // 本月概览
                    GarageCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("本月概览")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(.white)
                            HStack(spacing: 0) {
                                OverviewStat(value: "\(thisMonthRecords.count)", label: "服务台次")
                                Divider().frame(height: 36).background(Color.white.opacity(0.15))
                                OverviewStat(value: moneyText(thisMonthRevenue), label: "本月收入")
                                Divider().frame(height: 36).background(Color.white.opacity(0.15))
                                OverviewStat(value: "\(customers.count)", label: "客户总数")
                            }
                        }
                    }

                    // 最近记录
                    if !allRecords.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("最近记录")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(.white)
                            ForEach(allRecords.prefix(5)) { record in
                                if let owner = customer(of: record) {
                                    NavigationLink(destination: CustomerDetailView(customer: owner)) {
                                        RecordRowView(record: record, customerName: owner.displayName)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(Color.garageBackground)
            .navigationTitle("首页")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showNewCustomer) {
                NavigationStack {
                    CustomerFormView()
                }
            }
            .sheet(isPresented: $showPickCustomer) {
                NavigationStack {
                    PickCustomerView { customer in
                        recordCustomer = customer
                    }
                }
            }
            .sheet(isPresented: $showMaintenancePage) {
                NavigationStack {
                    MaintenancePageView()
                }
            }
            .sheet(item: $recordCustomer) { customer in
                NavigationStack {
                    ServiceRecordFormView(customer: customer)
                }
            }
        }
    }
}

private struct QuickEntryButton: View {
    let title: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 22))
                    .foregroundColor(Color.racingOrange)
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color.cardBackground)
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.cardBorder, lineWidth: 1)
            )
        }
    }
}

private struct OverviewStat: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 20, weight: .heavy))
                .foregroundColor(.white)
            Text(label)
                .font(.system(size: 13))
                .foregroundColor(Color.mutedText)
        }
        .frame(maxWidth: .infinity)
    }
}

/// 一条服务记录的行展示
struct RecordRowView: View {
    let record: ServiceRecord
    let customerName: String

    var body: some View {
        GarageCard {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(customerName)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                        ServiceTypeBadge(type: record.type)
                    }
                    Text(record.items.joined(separator: "、"))
                        .font(.system(size: 14))
                        .foregroundColor(Color.mutedText)
                        .lineLimit(2)
                    Text(dateText(record.date))
                        .font(.system(size: 13))
                        .foregroundColor(Color.mutedText)
                }
                Spacer()
                Text(moneyText(record.total))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Color.racingOrange)
            }
        }
    }
}

/// 选择一位客户（新增记录时用）
struct PickCustomerView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Customer.name) private var customers: [Customer]
    let onPick: (Customer) -> Void

    var body: some View {
        List(customers) { customer in
            Button {
                dismiss()
                onPick(customer)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(customer.displayName)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white)
                    Text("\(customer.bikeModel) · \(customer.plate)")
                        .font(.system(size: 14))
                        .foregroundColor(Color.mutedText)
                }
            }
            .listRowBackground(Color.cardBackground)
        }
        .scrollContentBackground(.hidden)
        .background(Color.garageBackground)
        .navigationTitle("选择客户")
        .navigationBarTitleDisplayMode(.inline)
    }
}
