import SwiftData
import SwiftUI

/// 保养页面：主界面“保养”入口，常规保养项目唯一的出处。
/// 给客户做保养记录（选客户、12 个常规保养项目每行点着检查、填总价、填机油/滤芯品牌、保存）；
/// 每行标记三态循环：空白（还没检查）→ ✓（检查了，没问题）→ ✗（检查了，有问题）→ 空白。
/// 总价是手动填的一个数，不按项目算；全页面只有这一个价钱入口。
/// 12 个项目是固定清单，不再改名、新增、删除；深度保养已取消。
/// 这 12 个项目只在这里出现，新增记录里选维修/改装时看不到它们。
struct MaintenancePageView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Customer.name) private var customers: [Customer]

    // MARK: - 选客户
    @State private var customerSearchText = ""
    @State private var selectedCustomer: Customer?
    @State private var showNewCustomerForm = false

    // MARK: - 检查标记（三态：空白=还没检查，✓=检查了没问题，✗=检查了有问题）
    // 默认全部空白；没检查的项目不能算“有问题”
    @State private var checkedOK: Set<String> = []
    @State private var checkedIssue: Set<String> = []
    @State private var basicItems: [String] = MaintenanceItemStore.items(for: .basic)

    // MARK: - 本次信息
    @State private var mileage = ""
    @State private var cost = ""
    @State private var hasNextDate = true
    @State private var nextServiceDate = Calendar.current.date(byAdding: .month, value: 12, to: Date()) ?? Date()
    @State private var nextServiceMileage = ""
    @State private var notes = ""
    @State private var oilBrand = ""
    @State private var oilFilterBrand = ""

    @State private var showValidationAlert = false
    @State private var validationMessage = ""

    /// 按姓名 / 电话 / 微信 / 车型 / 车牌搜客户
    private var filteredCustomers: [Customer] {
        let q = customerSearchText.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        return customers.filter { c in
            c.name.localizedCaseInsensitiveContains(q)
                || c.phone.localizedCaseInsensitiveContains(q)
                || c.wechat.localizedCaseInsensitiveContains(q)
                || c.bikeModel.localizedCaseInsensitiveContains(q)
                || c.plate.localizedCaseInsensitiveContains(q)
        }
    }

    /// 最近活动的 3 位客户：按“最近建档或最近一次服务”排，搜框空着时显示，点一下直接选。
    /// “修改”以最近一条服务记录的日期为准；新客户用建档时间。
    private var recentCustomers: [Customer] {
        Array(customers.sorted { lastActivity(of: $0) > lastActivity(of: $1) }.prefix(3))
    }

    /// 一位客户的最近活动时间：建档时间和最近一次服务日期里较晚的那个
    private func lastActivity(of customer: Customer) -> Date {
        max(customer.createdAt, customer.lastServiceDate ?? .distantPast)
    }

    /// 最近活动的相对时间：今天 / 昨天 / M月d日
    private func relativeActivityText(for customer: Customer) -> String {
        let date = lastActivity(of: customer)
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "今天" }
        if calendar.isDateInYesterday(date) { return "昨天" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter.string(from: date)
    }

    /// 该客户车型的保养机油参考（数据库查到时显示）
    private var oilReference: String? {
        guard let customer = selectedCustomer else { return nil }
        return BikeDatabase.lookup(modelName: customer.bikeModel)?.oilReferenceText
    }

    /// 一项的检查标记
    private enum CheckMark {
        case unchecked, ok, issue
    }

    private func mark(of item: String) -> CheckMark {
        if checkedOK.contains(item) { return .ok }
        if checkedIssue.contains(item) { return .issue }
        return .unchecked
    }

    /// 点一行循环切换：空白 → ✓ → ✗ → 空白
    private func cycleMark(for item: String) {
        switch mark(of: item) {
        case .unchecked:
            checkedOK.insert(item)
        case .ok:
            checkedOK.remove(item)
            checkedIssue.insert(item)
        case .issue:
            checkedIssue.remove(item)
        }
    }

    /// 已检查的项数（✓ + ✗）
    private var checkedCount: Int {
        checkedOK.count + checkedIssue.count
    }

    /// 打 ✓ 的项目（检查了，没问题），按常规保养清单顺序排
    private var orderedSelectedItems: [String] {
        basicItems.filter { checkedOK.contains($0) }
    }

    /// 打 ✗ 的项目（检查了，有问题），按常规保养清单顺序排
    private var orderedIssueItems: [String] {
        basicItems.filter { checkedIssue.contains($0) }
    }

    var body: some View {
        Form {
            Section("客户") {
                if let customer = selectedCustomer {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(customer.displayName)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(.white)
                            Spacer()
                            Button("换一位") {
                                selectedCustomer = nil
                                mileage = ""
                                customerSearchText = ""
                            }
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Color.racingOrange)
                        }
                        Text("\(customer.bikeModel) · \(customer.plate)")
                            .font(.system(size: 14))
                            .foregroundColor(Color.mutedText)
                        if let oilReference = oilReference {
                            Text(oilReference)
                                .font(.system(size: 13))
                                .foregroundColor(Color.racingOrange)
                        }
                    }
                } else {
                    TextField("搜客户：姓名 / 电话 / 车牌 / 车型", text: $customerSearchText)
                    if customerSearchText.trimmingCharacters(in: .whitespaces).isEmpty {
                        // 搜框空着时：显示最近建档 / 修改过的 3 位客户，点一下直接选，不用搜
                        if !recentCustomers.isEmpty {
                            Text("最近")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(Color.mutedText)
                                .padding(.top, 4)
                            ForEach(recentCustomers) { recent in
                                Button {
                                    select(customer: recent)
                                } label: {
                                    HStack {
                                        Text(recent.displayName)
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundColor(.white)
                                        Text("\(recent.bikeModel) · \(recent.plate)")
                                            .font(.system(size: 13))
                                            .foregroundColor(Color.mutedText)
                                        Spacer()
                                        Text(relativeActivityText(for: recent))
                                            .font(.system(size: 12))
                                            .foregroundColor(Color.mutedText)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 12))
                                            .foregroundColor(Color.mutedText)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    } else {
                        if filteredCustomers.isEmpty {
                            Text("没找到这个客户，先点下方“新建客户”建档。")
                                .font(.system(size: 13))
                                .foregroundColor(Color.mutedText)
                        }
                        ForEach(filteredCustomers.prefix(8)) { result in
                            Button {
                                select(customer: result)
                            } label: {
                                HStack {
                                    Text(result.displayName)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(.white)
                                    Text("\(result.bikeModel) · \(result.plate)")
                                        .font(.system(size: 13))
                                        .foregroundColor(Color.mutedText)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12))
                                        .foregroundColor(Color.mutedText)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Button {
                        showNewCustomerForm = true
                    } label: {
                        Label("新建客户", systemImage: "person.badge.plus")
                            .foregroundColor(Color.racingOrange)
                    }
                }
            }

            Section("常规保养") {
                if basicItems.isEmpty {
                    Text("暂无常规保养项目。")
                        .font(.system(size: 14))
                        .foregroundColor(Color.mutedText)
                }
                ForEach(basicItems, id: \.self) { item in
                    let current = mark(of: item)
                    Button {
                        cycleMark(for: item)
                    } label: {
                        HStack {
                            Text(item)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(.white)
                            Spacer()
                            Text(current == .ok ? "✓" : current == .issue ? "✗" : "")
                                .font(.system(size: 20, weight: .heavy))
                                .foregroundColor(
                                    current == .ok ? Color(red: 0.2, green: 0.75, blue: 0.4)
                                    : current == .issue ? Color(red: 0.95, green: 0.3, blue: 0.25)
                                    : Color.clear
                                )
                                .frame(width: 28)
                        }
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                }
                Text("已检查 \(checkedCount) 项，发现问题 \(checkedIssue.count) 项")
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
                Text("点一行切换：空白是还没检查，✓ 是检查了没问题，✗ 是检查了有问题；有问题写在备注里。")
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
            }

            Section("本次信息") {
                TextField("本次里程（km）", text: $mileage)
                    .keyboardType(.numberPad)
                TextField("使用机油品牌，如 壳牌", text: $oilBrand)
                TextField("使用机油滤芯品牌，如 马勒", text: $oilFilterBrand)
                Toggle("设置下次保养日期", isOn: $hasNextDate)
                if hasNextDate {
                    DatePicker("下次保养日期", selection: $nextServiceDate, displayedComponents: .date)
                    Text("默认 12 个月后，可自行修改。")
                        .font(.system(size: 13))
                        .foregroundColor(Color.mutedText)
                }
                TextField("下次保养里程（km，可选）", text: $nextServiceMileage)
                    .keyboardType(.numberPad)
            }

            Section("备注") {
                TextField("备注（可选）", text: $notes, axis: .vertical)
                    .lineLimit(3...)
            }

            // 总价：全页面唯一的价钱入口，手动填，不按项目算；
            // 单独放保存按钮上面一行，字大、带 ¥，保存前一眼就能看到、能改
            Section {
                HStack(spacing: 8) {
                    Text("总价")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Text("¥")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(Color.racingOrange)
                    TextField("0", text: $cost)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 120)
                }
                Text("这次保养一共收客户多少钱，直接填。")
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
            }

            Section {
                Button {
                    save()
                } label: {
                    Text("保存保养记录")
                        .font(.system(size: 17, weight: .bold))
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .buttonStyle(OrangeButtonStyle())
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.garageBackground)
        .hideKeyboardOnTap()
        .scrollDismissesKeyboard(.interactively)
        .keyboardDoneButton()
        .navigationTitle("保养")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
        }
        .onAppear {
            refreshItems()
        }
        .sheet(isPresented: $showNewCustomerForm) {
            NavigationStack {
                CustomerFormView()
            }
        }
        .alert("请填写完整", isPresented: $showValidationAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text(validationMessage)
        }
    }

    /// 选中一位客户：填入他当前的公里数
    private func select(customer: Customer) {
        selectedCustomer = customer
        mileage = customer.mileage > 0 ? "\(customer.mileage)" : ""
        customerSearchText = ""
        hideKeyboard()
    }

    /// 刷新常规保养项目列表（12 个项目是固定清单，正常不会变）
    private func refreshItems() {
        basicItems = MaintenanceItemStore.items(for: .basic)
    }

    private func save() {
        guard let customer = selectedCustomer else {
            validationMessage = "请先选择一位客户，搜不到就点“新建客户”建档。"
            showValidationAlert = true
            return
        }
        if checkedCount == 0 {
            validationMessage = "请至少检查一个保养项目。"
            showValidationAlert = true
            return
        }
        let recordMileage = Int(mileage) ?? customer.mileage
        let record = ServiceRecord(
            date: Date(),
            type: .maintenance,
            items: orderedSelectedItems,
            issueItems: orderedIssueItems,
            cost: Double(cost) ?? 0,
            laborFee: 0,
            mileage: recordMileage,
            nextServiceDate: hasNextDate ? nextServiceDate : nil,
            nextServiceMileage: Int(nextServiceMileage),
            notes: notes,
            oilBrand: oilBrand.trimmingCharacters(in: .whitespaces),
            oilFilterBrand: oilFilterBrand.trimmingCharacters(in: .whitespaces)
        )
        modelContext.insert(record)
        customer.records.append(record)
        if recordMileage > customer.mileage {
            customer.mileage = recordMileage
        }
        try? modelContext.save()
        dismiss()
    }
}
