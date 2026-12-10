import SwiftData
import SwiftUI

/// 新增服务记录：维修 / 改装，改装带改装清单编辑
/// 保养记录不在这里建，保养已单独拿出来做保养页面（MaintenancePageView）
struct ServiceRecordFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var customer: Customer
    @Query(sort: \Customer.createdAt, order: .reverse) private var allCustomers: [Customer]
    @State private var customerSearchText = ""
    var record: ServiceRecord? = nil

    init(customer: Customer, record: ServiceRecord? = nil) {
        _customer = State(initialValue: customer)
        self.record = record
        if let record = record {
            _type = State(initialValue: record.type)
            _selectedItems = State(initialValue: Set(record.items))
            _itemPartsCosts = State(initialValue: record.itemPartsCosts.mapValues { $0 > 0 ? String(format: "%g", $0) : "" })
            _itemLaborFees = State(initialValue: record.itemLaborFees.mapValues { $0 > 0 ? String(format: "%g", $0) : "" })
            _date = State(initialValue: record.date)
            _cost = State(initialValue: record.cost > 0 ? String(format: "%g", record.cost) : "")
            _mileage = State(initialValue: record.mileage > 0 ? "\(record.mileage)" : "")
            _hasNextDate = State(initialValue: record.nextServiceDate != nil)
            _nextServiceDate = State(initialValue: record.nextServiceDate ?? Calendar.current.date(byAdding: .month, value: 12, to: Date()) ?? Date())
            _nextServiceMileage = State(initialValue: record.nextServiceMileage.map { "\($0)" } ?? "")
            _notes = State(initialValue: record.notes)
            _draftParts = State(initialValue: record.parts.map { DraftPart(from: $0) })
        }
    }

    @State private var type: ServiceType = .repair
    @State private var selectedItems: Set<String> = []
    /// 改装/维修每项小项目的配件费用（项目名 → 金额文字，TextField 绑定用 String）
    @State private var itemPartsCosts: [String: String] = [:]
    /// 改装/维修每项小项目的工时费（项目名 → 金额文字）
    @State private var itemLaborFees: [String: String] = [:]
    @State private var projectOptions: [String] = CustomProjectStore.allProjects
    @State private var showAddProject = false
    @State private var newProjectName = ""
    @State private var date = Date()
    @State private var cost = ""
    @State private var mileage = ""
    @State private var hasNextDate = true
    @State private var nextServiceDate = Calendar.current.date(byAdding: .month, value: 12, to: Date()) ?? Date()
    @State private var nextServiceMileage = ""
    @State private var notes = ""
    @State private var draftParts: [DraftPart] = []
    @State private var showValidationAlert = false
    @State private var projectSearchText = ""

    private var partsTotal: Double {
        draftParts.reduce(0) { $0 + $1.subtotal }
    }

    /// 各改件单独工时费之和
    private var partsLaborTotal: Double {
        draftParts.reduce(0) { $0 + (Double($1.laborFee) ?? 0) }
    }

    /// 已选项目配件费用合计（只算当前选中的项目）
    private var selectedItemPartsTotal: Double {
        selectedItems.reduce(0) { $0 + (Double(itemPartsCosts[$1] ?? "") ?? 0) }
    }

    /// 已选项目工时费合计（只算当前选中的项目）
    private var selectedItemLaborTotal: Double {
        selectedItems.reduce(0) { $0 + (Double(itemLaborFees[$1] ?? "") ?? 0) }
    }

    private var recordTotal: Double {
        if type == .modification {
            return selectedItemPartsTotal + selectedItemLaborTotal + partsTotal + partsLaborTotal
        }
        // 维修：整单费用 + 各项目配件费 + 各项目工时费
        return (Double(cost) ?? 0) + selectedItemPartsTotal + selectedItemLaborTotal
    }

    private var isValid: Bool {
        if type == .modification {
            // 改装：至少要有一个改件，或至少一个已选项目填了配件费/工时费
            if draftParts.contains(where: { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }) {
                return true
            }
            return selectedItems.contains { item in
                (Double(itemPartsCosts[item] ?? "") ?? 0) > 0
                    || (Double(itemLaborFees[item] ?? "") ?? 0) > 0
            }
        }
        return !selectedItems.isEmpty || !(cost.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    /// 该客户车型的保养机油参考（数据库查到时显示）
    private var oilReference: String? {
        BikeDatabase.lookup(modelName: customer.bikeModel)?.oilReferenceText
    }

    /// 按姓名 / 电话 / 微信 / 车型 / 车牌搜客户（不含当前这位）
    private var filteredCustomers: [Customer] {
        let q = customerSearchText.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        return allCustomers.filter { c in
            c.persistentModelID != customer.persistentModelID
                && (c.name.localizedCaseInsensitiveContains(q)
                    || c.phone.localizedCaseInsensitiveContains(q)
                    || c.wechat.localizedCaseInsensitiveContains(q)
                    || c.bikeModel.localizedCaseInsensitiveContains(q)
                    || c.plate.localizedCaseInsensitiveContains(q))
        }
    }

    /// 按搜索词过滤项目（搜不到时可点下方添加新项目）
    private var filteredProjects: [String] {
        let q = projectSearchText.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return projectOptions }
        return projectOptions.filter { $0.localizedCaseInsensitiveContains(q) }
    }

    // MARK: - 改件草稿的安全绑定
    //
    // 闪退修复：v1.0 用 ForEach($draftParts) 直接绑定数组，删除某一行时，
    // 正在编辑的输入框仍持有已删除行的绑定，SwiftUI 在回写时越界闪退。
    // 改为按 id 查找的安全绑定：行被删后读写均为无操作，不再崩溃。
    private func partBinding(for id: UUID) -> Binding<DraftPart> {
        Binding(
            get: { draftParts.first(where: { $0.id == id }) ?? DraftPart() },
            set: { newValue in
                guard let index = draftParts.firstIndex(where: { $0.id == id }) else { return }
                draftParts[index] = newValue
            }
        )
    }

    /// 改装项目配件费用的安全绑定（按项目名查字典；取消选中后字典里还留着，再选回来价格还在）
    private func itemPartsCostBinding(for item: String) -> Binding<String> {
        Binding(
            get: { itemPartsCosts[item] ?? "" },
            set: { itemPartsCosts[item] = $0 }
        )
    }

    /// 改装项目工时费的安全绑定（同上）
    private func itemLaborFeeBinding(for item: String) -> Binding<String> {
        Binding(
            get: { itemLaborFees[item] ?? "" },
            set: { itemLaborFees[item] = $0 }
        )
    }

    /// 已选的改装项目，按项目库顺序排（顺序稳定，不随点选顺序乱跳）
    private var orderedSelectedItems: [String] {
        projectOptions.filter { selectedItems.contains($0) }
            + selectedItems.filter { !projectOptions.contains($0) }.sorted()
    }

    /// 保存用的项目配件费字典：只保留当前选中的项目（维修和改装都存）
    private var savedItemPartsCosts: [String: Double] {
        var result: [String: Double] = [:]
        for item in selectedItems {
            if let value = Double(itemPartsCosts[item] ?? ""), value > 0 {
                result[item] = value
            }
        }
        return result
    }

    /// 保存用的项目工时费字典（同上）
    private var savedItemLaborFees: [String: Double] {
        var result: [String: Double] = [:]
        for item in selectedItems {
            if let value = Double(itemLaborFees[item] ?? ""), value > 0 {
                result[item] = value
            }
        }
        return result
    }

    private func deletePart(id: UUID) {
        // 先收起键盘，再删行，避免输入框持有失效绑定
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        withAnimation {
            draftParts.removeAll { $0.id == id }
        }
    }

    var body: some View {
        Form {
            Section("客户") {
                HStack {
                    Text(customer.displayName)
                        .font(.system(size: 16, weight: .bold))
                    Text("\(customer.bikeModel) · \(customer.plate)")
                        .font(.system(size: 14))
                        .foregroundColor(Color.mutedText)
                }
                if let oilReference = oilReference {
                    Text(oilReference)
                        .font(.system(size: 13))
                        .foregroundColor(Color.racingOrange)
                }
                // 上次的信息：回头客来做新项目时，快速看上次做了什么
                if let latest = customer.latestRecord {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("上次：\(dateText(latest.date)) · \(latest.type.rawValue)")
                            .font(.system(size: 13, weight: .bold))
                        if !latest.items.isEmpty {
                            Text(latest.items.joined(separator: "、"))
                                .font(.system(size: 13))
                                .foregroundColor(Color.mutedText)
                        }
                        Text("上次里程 \(latest.mileage) km · 费用 \(moneyText(latest.total))")
                            .font(.system(size: 13))
                            .foregroundColor(Color.mutedText)
                        if let next = latest.nextServiceDate {
                            Text("下次保养 \(dateText(next))")
                                .font(.system(size: 13))
                                .foregroundColor(Color.racingOrange)
                        }
                    }
                }
                // 新建记录时可搜客户切换（改记录时不显示）
                if record == nil {
                    TextField("搜客户：姓名 / 电话 / 车牌 / 车型", text: $customerSearchText)
                    if !customerSearchText.trimmingCharacters(in: .whitespaces).isEmpty {
                        if filteredCustomers.isEmpty {
                            Text("没找到这个客户，先去建档再记。")
                                .font(.system(size: 13))
                                .foregroundColor(Color.mutedText)
                        }
                        ForEach(filteredCustomers.prefix(5)) { result in
                            Button {
                                customer = result
                                customerSearchText = ""
                                hideKeyboard()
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
                }
            }

            Section("类型") {
                Picker("类型", selection: $type) {
                    // 保养已单独拿出来做保养页面，这里只留维修和改装
                    ForEach([ServiceType.repair, ServiceType.modification], id: \.self) { t in
                        Text(t.rawValue).tag(t)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("项目（可多选）") {
                TextField("搜项目，如 换机油", text: $projectSearchText)
                if filteredProjects.isEmpty {
                    Text("没找到相关项目，点下方“添加项目”新建一个。")
                        .font(.system(size: 14))
                        .foregroundColor(Color.mutedText)
                }
                FlowLayout(spacing: 8) {
                    ForEach(filteredProjects, id: \.self) { item in
                        projectChip(for: item)
                    }
                }
                .padding(.vertical, 4)
                // 改装/维修：每个已选的小项目单独填配件费用和工时费
                if !selectedItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("已选项目费用")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Color.mutedText)
                        ForEach(orderedSelectedItems, id: \.self) { item in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(item)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(.white)
                                HStack(spacing: 12) {
                                    HStack(spacing: 4) {
                                        Text("配件")
                                            .font(.system(size: 14))
                                            .foregroundColor(Color.mutedText)
                                        TextField("0", text: itemPartsCostBinding(for: item))
                                            .keyboardType(.decimalPad)
                                            .font(.system(size: 15))
                                            .foregroundColor(.white)
                                            .multilineTextAlignment(.trailing)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 6)
                                            .background(Color.white.opacity(0.08))
                                            .cornerRadius(8)
                                    }
                                    HStack(spacing: 4) {
                                        Text("工时")
                                            .font(.system(size: 14))
                                            .foregroundColor(Color.mutedText)
                                        TextField("0", text: itemLaborFeeBinding(for: item))
                                            .keyboardType(.decimalPad)
                                            .font(.system(size: 15))
                                            .foregroundColor(.white)
                                            .multilineTextAlignment(.trailing)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 6)
                                            .background(Color.white.opacity(0.08))
                                            .cornerRadius(8)
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        HStack {
                            Text("项目费用合计")
                                .font(.system(size: 14))
                                .foregroundColor(Color.mutedText)
                            Spacer()
                            Text(moneyText(selectedItemPartsTotal + selectedItemLaborTotal))
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(Color.racingOrange)
                        }
                    }
                    .padding(.top, 6)
                }
                Button {
                    showAddProject = true
                } label: {
                    Label("添加项目", systemImage: "plus.circle.fill")
                        .foregroundColor(Color.racingOrange)
                }
            }

            // 改装清单
            if type == .modification {
                Section("改装清单") {
                    ForEach(draftParts) { part in
                        partRow(for: part)
                            .id(part.id)
                    }
                    Button {
                        draftParts.append(DraftPart())
                    } label: {
                        Label("添加改件", systemImage: "plus.circle.fill")
                            .foregroundColor(Color.racingOrange)
                    }
                    HStack {
                        Text("共 \(draftParts.count) 个改件")
                            .font(.system(size: 15))
                        Spacer()
                        Text("改件合计 \(moneyText(partsTotal))")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Color.racingOrange)
                    }
                    HStack {
                        Text("工时合计")
                            .font(.system(size: 15))
                        Spacer()
                        Text(moneyText(partsLaborTotal))
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Color.racingOrange)
                    }
                }
            } else {
                Section("费用") {
                    TextField("费用（元）", text: $cost)
                        .keyboardType(.decimalPad)
                }
            }

            Section("本次信息") {
                DatePicker("服务日期", selection: $date, displayedComponents: .date)
                TextField("本次里程（km）", text: $mileage)
                    .keyboardType(.numberPad)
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

            Section {
                HStack {
                    Text("本次总计")
                        .font(.system(size: 16))
                    Spacer()
                    Text(moneyText(recordTotal))
                        .font(.system(size: 20, weight: .heavy))
                        .foregroundColor(Color.racingOrange)
                }
                Button {
                    save()
                } label: {
                    Text(record == nil ? "保存记录" : "保存修改")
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
        .navigationTitle(record == nil ? "新增记录" : "修改记录")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
        }
        .onAppear {
            projectOptions = CustomProjectStore.allProjects
        }
        .alert("添加项目", isPresented: $showAddProject) {
            TextField("项目名称，如 换轮胎", text: $newProjectName)
            Button("添加") {
                CustomProjectStore.add(newProjectName)
                newProjectName = ""
                projectOptions = CustomProjectStore.allProjects
            }
            Button("取消", role: .cancel) {
                newProjectName = ""
            }
        } message: {
            Text("自定义项目会保存下来，以后记账都能直接选。")
        }
        .alert("请填写完整", isPresented: $showValidationAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text(type == .modification ? "改装至少要添加一个改件，或给已选项目填配件费/工时费。" : "请至少选择一个项目或填写费用。")
        }
    }

    /// 一个项目多选 chip（抽出来给编译器减负，避免 Section 里表达式过大报 type-check 超时）
    private func projectChip(for item: String) -> some View {
        let selected = selectedItems.contains(item)
        let isCustom = CustomProjectStore.isCustom(item)
        return HStack(spacing: 4) {
            Button {
                if selected {
                    selectedItems.remove(item)
                } else {
                    selectedItems.insert(item)
                }
            } label: {
                Text(item)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(selected ? .white : Color.mutedText)
            }
            .buttonStyle(.plain)
            if isCustom {
                Button {
                    selectedItems.remove(item)
                    CustomProjectStore.remove(item)
                    projectOptions = CustomProjectStore.allProjects
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundColor(selected ? .white.opacity(0.8) : Color.mutedText)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(selected ? Color.racingOrange : Color.white.opacity(0.1))
        .cornerRadius(16)
    }

    /// 一行改件编辑（通过安全绑定读写，删除不会闪退）
    private func partRow(for part: DraftPart) -> some View {
        let binding = partBinding(for: part.id)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("改件名称，如 排气", text: binding.name)
                Button(role: .destructive) {
                    deletePart(id: part.id)
                } label: {
                    Image(systemName: "trash")
                        .foregroundColor(.red)
                }
            }
            TextField("品牌，如 天蝎 Akrapovič", text: binding.brand)
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Button {
                        if binding.wrappedValue.quantity > 1 { binding.wrappedValue.quantity -= 1 }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .foregroundColor(Color.racingOrange)
                    }
                    Text("×\(binding.wrappedValue.quantity)")
                        .font(.system(size: 15, weight: .bold))
                        .frame(minWidth: 28)
                    Button {
                        binding.wrappedValue.quantity += 1
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(Color.racingOrange)
                    }
                }
                TextField("单价", text: binding.unitPrice)
                    .keyboardType(.decimalPad)
                Spacer()
                Text("小计 \(moneyText(binding.wrappedValue.subtotal))")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Color.racingOrange)
            }
            HStack(spacing: 8) {
                Text("工时费")
                    .font(.system(size: 14))
                    .foregroundColor(Color.mutedText)
                TextField("该改件的工时费（元）", text: binding.laborFee)
                    .keyboardType(.decimalPad)
                Spacer()
                Text("含工时 \(moneyText(binding.wrappedValue.partTotal))")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Color.racingOrange)
            }
        }
        .padding(.vertical, 4)
    }

    private func save() {
        if !isValid {
            showValidationAlert = true
            return
        }
        let recordMileage = Int(mileage) ?? customer.mileage
        if let record = record {
            // 修改已有记录：原地更新各字段
            record.date = date
            record.typeRaw = type.rawValue
            record.items = Array(selectedItems)
            record.itemPartsCosts = savedItemPartsCosts
            record.itemLaborFees = savedItemLaborFees
            record.cost = Double(cost) ?? 0
            record.mileage = recordMileage
            record.nextServiceDate = hasNextDate ? nextServiceDate : nil
            record.nextServiceMileage = Int(nextServiceMileage)
            record.notes = notes
            // 改装清单：先删旧改件，再按新草稿重建（工时费跟着改件一起改）
            let oldParts = record.parts
            record.parts.removeAll()
            for old in oldParts { modelContext.delete(old) }
            if type == .modification {
                for draft in draftParts where !draft.name.trimmingCharacters(in: .whitespaces).isEmpty {
                    let part = PartItem(
                        name: draft.name.trimmingCharacters(in: .whitespaces),
                        brand: draft.brand.trimmingCharacters(in: .whitespaces),
                        quantity: max(1, draft.quantity),
                        unitPrice: Double(draft.unitPrice) ?? 0,
                        laborFee: Double(draft.laborFee) ?? 0
                    )
                    modelContext.insert(part)
                    record.parts.append(part)
                }
            }
            if recordMileage > customer.mileage {
                customer.mileage = recordMileage
            }
            try? modelContext.save()
            dismiss()
            return
        }
        let record = ServiceRecord(
            date: date,
            type: type,
            items: Array(selectedItems),
            itemPartsCosts: savedItemPartsCosts,
            itemLaborFees: savedItemLaborFees,
            cost: Double(cost) ?? 0,
            laborFee: 0,
            mileage: recordMileage,
            nextServiceDate: hasNextDate ? nextServiceDate : nil,
            nextServiceMileage: Int(nextServiceMileage),
            notes: notes
        )
        if type == .modification {
            for draft in draftParts where !draft.name.trimmingCharacters(in: .whitespaces).isEmpty {
                let part = PartItem(
                    name: draft.name.trimmingCharacters(in: .whitespaces),
                    brand: draft.brand.trimmingCharacters(in: .whitespaces),
                    quantity: max(1, draft.quantity),
                    unitPrice: Double(draft.unitPrice) ?? 0,
                    laborFee: Double(draft.laborFee) ?? 0
                )
                modelContext.insert(part)
                record.parts.append(part)
            }
        }
        modelContext.insert(record)
        customer.records.append(record)
        if recordMileage > customer.mileage {
            customer.mileage = recordMileage
        }
        try? modelContext.save()
        dismiss()
    }
}

/// 改件草稿（表单内编辑用）
struct DraftPart: Identifiable {
    let id = UUID()
    var name = ""
    var brand = ""
    var quantity = 1
    var unitPrice = ""
    var laborFee = ""

    /// 无参初始化（显式保留：加了 init(from:) 后 Swift 不再自动生成 DraftPart()）
    init() {}

    /// 从已有改件生成草稿（修改记录时回填表单）
    init(from part: PartItem) {
        self.name = part.name
        self.brand = part.brand
        self.quantity = part.quantity
        self.unitPrice = part.unitPrice > 0 ? String(format: "%g", part.unitPrice) : ""
        self.laborFee = part.laborFee > 0 ? String(format: "%g", part.laborFee) : ""
    }

    var subtotal: Double {
        Double(quantity) * (Double(unitPrice) ?? 0)
    }

    /// 该改件小计（含单独工时费）
    var partTotal: Double {
        subtotal + (Double(laborFee) ?? 0)
    }
}
