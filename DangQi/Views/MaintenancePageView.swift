import SwiftData
import SwiftUI

/// 保养页面：主界面“保养”入口，23 个保养项目唯一的出处。
/// 两块功能：(1) 给客户做保养记录（选客户、勾基础/深度保养项目、保存）；
/// (2) 管理保养项目清单（两类项目都能改名、新增、删除）。
/// 这 23 个项目只在这里出现，新增记录里选维修/改装时看不到它们。
struct MaintenancePageView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Customer.name) private var customers: [Customer]

    // MARK: - 选客户
    @State private var customerSearchText = ""
    @State private var selectedCustomer: Customer?
    @State private var showNewCustomerForm = false

    // MARK: - 勾选项目（默认全不勾，由师傅自己勾）
    @State private var selectedBasic: Set<String> = []
    @State private var selectedDeep: Set<String> = []
    @State private var basicItems: [String] = MaintenanceItemStore.items(for: .basic)
    @State private var deepItems: [String] = MaintenanceItemStore.items(for: .deep)

    // MARK: - 本次信息
    @State private var mileage = ""
    @State private var cost = ""
    @State private var hasNextDate = true
    @State private var nextServiceDate = Calendar.current.date(byAdding: .month, value: 12, to: Date()) ?? Date()
    @State private var nextServiceMileage = ""
    @State private var notes = ""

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

    /// 该客户车型的保养机油参考（数据库查到时显示）
    private var oilReference: String? {
        guard let customer = selectedCustomer else { return nil }
        return BikeDatabase.lookup(modelName: customer.bikeModel)?.oilReferenceText
    }

    /// 勾中的项目，按两类顺序排（基础在前，深度在后）
    private var orderedSelectedItems: [String] {
        basicItems.filter { selectedBasic.contains($0) }
            + deepItems.filter { selectedDeep.contains($0) }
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
                    if !customerSearchText.trimmingCharacters(in: .whitespaces).isEmpty {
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

            Section("基础保养（可多选）") {
                if basicItems.isEmpty {
                    Text("基础保养项目为空，去下面“管理项目”里添加。")
                        .font(.system(size: 14))
                        .foregroundColor(Color.mutedText)
                }
                FlowLayout(spacing: 8) {
                    ForEach(basicItems, id: \.self) { item in
                        maintenanceChip(item, selected: selectedBasic.contains(item)) {
                            if selectedBasic.contains(item) {
                                selectedBasic.remove(item)
                            } else {
                                selectedBasic.insert(item)
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
                Text("已选 \(selectedBasic.count) 项")
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
            }

            Section("深度保养（可多选）") {
                if deepItems.isEmpty {
                    Text("深度保养项目为空，去下面“管理项目”里添加。")
                        .font(.system(size: 14))
                        .foregroundColor(Color.mutedText)
                }
                FlowLayout(spacing: 8) {
                    ForEach(deepItems, id: \.self) { item in
                        maintenanceChip(item, selected: selectedDeep.contains(item)) {
                            if selectedDeep.contains(item) {
                                selectedDeep.remove(item)
                            } else {
                                selectedDeep.insert(item)
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
                Text("已选 \(selectedDeep.count) 项")
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
            }

            Section("本次信息") {
                TextField("本次里程（km）", text: $mileage)
                    .keyboardType(.numberPad)
                TextField("费用（元）", text: $cost)
                    .keyboardType(.decimalPad)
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

            Section("管理项目") {
                NavigationLink {
                    MaintenanceItemManageView(category: .basic)
                } label: {
                    HStack {
                        Text("基础保养项目管理")
                            .foregroundColor(.white)
                        Spacer()
                        Text("\(basicItems.count) 项")
                            .font(.system(size: 14))
                            .foregroundColor(Color.mutedText)
                    }
                }
                NavigationLink {
                    MaintenanceItemManageView(category: .deep)
                } label: {
                    HStack {
                        Text("深度保养项目管理")
                            .foregroundColor(.white)
                        Spacer()
                        Text("\(deepItems.count) 项")
                            .font(.system(size: 14))
                            .foregroundColor(Color.mutedText)
                    }
                }
                Text("两类项目都能改名、新增、删除，改完回来勾选就生效；之前已保存的保养记录里的项目名不会跟着变。这些项目只在保养页面出现，新增记录里选维修、改装时看不到。")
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

    /// 管理项目回来后刷新两类列表，并去掉已被删/改名的已选项
    private func refreshItems() {
        basicItems = MaintenanceItemStore.items(for: .basic)
        deepItems = MaintenanceItemStore.items(for: .deep)
        selectedBasic = selectedBasic.intersection(basicItems)
        selectedDeep = selectedDeep.intersection(deepItems)
    }

    /// 一个保养项目多选 chip（与 ServiceRecordFormView 的 projectChip 同款式）
    private func maintenanceChip(_ item: String, selected: Bool, toggle: @escaping () -> Void) -> some View {
        Button(action: toggle) {
            Text(item)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(selected ? .white : Color.mutedText)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(selected ? Color.racingOrange : Color.white.opacity(0.1))
        .cornerRadius(16)
    }

    private func save() {
        guard let customer = selectedCustomer else {
            validationMessage = "请先选择一位客户，搜不到就点“新建客户”建档。"
            showValidationAlert = true
            return
        }
        if selectedBasic.isEmpty && selectedDeep.isEmpty {
            validationMessage = "请至少勾选一个保养项目。"
            showValidationAlert = true
            return
        }
        let recordMileage = Int(mileage) ?? customer.mileage
        let record = ServiceRecord(
            date: Date(),
            type: .maintenance,
            items: orderedSelectedItems,
            cost: Double(cost) ?? 0,
            laborFee: 0,
            mileage: recordMileage,
            nextServiceDate: hasNextDate ? nextServiceDate : nil,
            nextServiceMileage: Int(nextServiceMileage),
            notes: notes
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

/// 管理一类保养项目：改名、新增、删除（存在 UserDefaults）
private struct MaintenanceItemManageView: View {
    let category: MaintenanceItemStore.Category
    @Environment(\.dismiss) private var dismiss

    @State private var items: [String]
    @State private var showAddAlert = false
    @State private var newName = ""
    @State private var renamingItem: String? = nil
    @State private var renameText = ""
    @State private var showRenameAlert = false

    init(category: MaintenanceItemStore.Category) {
        self.category = category
        _items = State(initialValue: MaintenanceItemStore.items(for: category))
    }

    var body: some View {
        List {
            Section("\(category.title)（\(items.count) 项）") {
                ForEach(items, id: \.self) { item in
                    HStack {
                        Text(item)
                            .font(.system(size: 16))
                            .foregroundColor(.white)
                        Spacer()
                        Button {
                            renamingItem = item
                            renameText = item
                            showRenameAlert = true
                        } label: {
                            Image(systemName: "pencil")
                                .foregroundColor(Color.racingOrange)
                        }
                        .buttonStyle(.plain)
                        Button(role: .destructive) {
                            MaintenanceItemStore.remove(item, from: category)
                            items = MaintenanceItemStore.items(for: category)
                        } label: {
                            Image(systemName: "trash")
                                .foregroundColor(.red)
                        }
                        .buttonStyle(.plain)
                    }
                    .listRowBackground(Color.cardBackground)
                }
            }
            Section {
                Button {
                    showAddAlert = true
                } label: {
                    Label("添加项目", systemImage: "plus.circle.fill")
                        .foregroundColor(Color.racingOrange)
                }
            }
            Section {
                Text("改名、删除只影响以后做保养记录时的可选项目，之前已保存的保养记录里的项目名不会跟着变。")
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.garageBackground)
        .navigationTitle("\(category.title)项目管理")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("完成") { dismiss() }
            }
        }
        .alert("添加项目", isPresented: $showAddAlert) {
            TextField("项目名称", text: $newName)
            Button("添加") {
                MaintenanceItemStore.add(newName, to: category)
                newName = ""
                items = MaintenanceItemStore.items(for: category)
            }
            Button("取消", role: .cancel) { newName = "" }
        } message: {
            Text("新项目会加到\(category.title)列表末尾，以后做保养记录都能直接勾选。")
        }
        .alert("改名", isPresented: $showRenameAlert) {
            TextField("项目名称", text: $renameText)
            Button("保存") {
                if let original = renamingItem {
                    MaintenanceItemStore.rename(original, to: renameText, in: category)
                }
                renamingItem = nil
                items = MaintenanceItemStore.items(for: category)
            }
            Button("取消", role: .cancel) { renamingItem = nil }
        } message: {
            Text("改名后，之前已保存的保养记录里的旧项目名不会跟着变。")
        }
    }
}
