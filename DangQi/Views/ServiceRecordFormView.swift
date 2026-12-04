import SwiftUI

/// 新增服务记录：保养 / 维修 / 改装，改装带改装清单编辑
struct ServiceRecordFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let customer: Customer

    @State private var type: ServiceType = .maintenance
    @State private var selectedItems: Set<String> = []
    @State private var date = Date()
    @State private var cost = ""
    @State private var laborFee = ""
    @State private var mileage = ""
    @State private var hasNextDate = true
    @State private var nextServiceDate = Calendar.current.date(byAdding: .month, value: 3, to: Date()) ?? Date()
    @State private var nextServiceMileage = ""
    @State private var notes = ""
    @State private var draftParts: [DraftPart] = []
    @State private var showValidationAlert = false

    /// 常用项目
    private let allItems = [
        "换机油", "换机滤", "换刹车片", "换轮胎", "换链条",
        "换火花塞", "洗链条", "调气门", "换空滤", "换刹车油",
        "改排气", "改避震", "改刹车", "改轮毂", "改车灯", "改坐垫",
    ]

    private var partsTotal: Double {
        draftParts.reduce(0) { $0 + $1.subtotal }
    }

    private var recordTotal: Double {
        if type == .modification {
            return partsTotal + (Double(laborFee) ?? 0)
        }
        return Double(cost) ?? 0
    }

    private var isValid: Bool {
        if type == .modification {
            return draftParts.contains { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        }
        return !selectedItems.isEmpty || !(cost.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    var body: some View {
        Form {
            Section("客户") {
                HStack {
                    Text(customer.name)
                        .font(.system(size: 16, weight: .bold))
                    Text("\(customer.bikeModel) · \(customer.plate)")
                        .font(.system(size: 14))
                        .foregroundColor(Color.mutedText)
                }
            }

            Section("类型") {
                Picker("类型", selection: $type) {
                    ForEach(ServiceType.allCases, id: \.self) { t in
                        Text(t.rawValue).tag(t)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("项目（可多选）") {
                FlowLayout(spacing: 8) {
                    ForEach(allItems, id: \.self) { item in
                        let selected = selectedItems.contains(item)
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
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(selected ? Color.racingOrange : Color.white.opacity(0.1))
                                .cornerRadius(16)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }

            // 改装清单
            if type == .modification {
                Section("改装清单") {
                    ForEach($draftParts) { $part in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                TextField("改件名称，如 排气", text: $part.name)
                                Button(role: .destructive) {
                                    draftParts.removeAll { $0.id == part.id }
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundColor(.red)
                                }
                            }
                            TextField("品牌，如 天蝎 Akrapovič", text: $part.brand)
                            HStack(spacing: 12) {
                                HStack(spacing: 8) {
                                    Button {
                                        if part.quantity > 1 { part.quantity -= 1 }
                                    } label: {
                                        Image(systemName: "minus.circle.fill")
                                            .foregroundColor(Color.racingOrange)
                                    }
                                    Text("×\(part.quantity)")
                                        .font(.system(size: 15, weight: .bold))
                                        .frame(minWidth: 28)
                                    Button {
                                        part.quantity += 1
                                    } label: {
                                        Image(systemName: "plus.circle.fill")
                                            .foregroundColor(Color.racingOrange)
                                    }
                                }
                                TextField("单价", text: $part.unitPrice)
                                    .keyboardType(.decimalPad)
                                Spacer()
                                Text("小计 \(moneyText(part.subtotal))")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(Color.racingOrange)
                            }
                        }
                        .padding(.vertical, 4)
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
                    TextField("工时费（元）", text: $laborFee)
                        .keyboardType(.decimalPad)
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
                    Text("保存记录")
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
        .navigationTitle("新增记录")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
        }
        .alert("请填写完整", isPresented: $showValidationAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text(type == .modification ? "改装至少要添加一个改件。" : "请至少选择一个项目或填写费用。")
        }
    }

    private func save() {
        if !isValid {
            showValidationAlert = true
            return
        }
        let recordMileage = Int(mileage) ?? customer.mileage
        let record = ServiceRecord(
            date: date,
            type: type,
            items: Array(selectedItems),
            cost: Double(cost) ?? 0,
            laborFee: Double(laborFee) ?? 0,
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
                    unitPrice: Double(draft.unitPrice) ?? 0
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

    var subtotal: Double {
        Double(quantity) * (Double(unitPrice) ?? 0)
    }
}
