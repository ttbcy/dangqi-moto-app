import PencilKit
import SwiftUI

/// 新增服务记录：保养 / 维修 / 改装，改装带改装清单编辑
struct ServiceRecordFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let customer: Customer

    @State private var type: ServiceType = .maintenance
    @State private var selectedItems: Set<String> = []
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
    @State private var signatureDrawing = PKDrawing()
    @State private var showSignatureSheet = false
    @State private var draftParts: [DraftPart] = []
    @State private var showValidationAlert = false

    private var partsTotal: Double {
        draftParts.reduce(0) { $0 + $1.subtotal }
    }

    /// 各改件单独工时费之和
    private var partsLaborTotal: Double {
        draftParts.reduce(0) { $0 + (Double($1.laborFee) ?? 0) }
    }

    private var recordTotal: Double {
        if type == .modification {
            return partsTotal + partsLaborTotal
        }
        return Double(cost) ?? 0
    }

    private var isValid: Bool {
        if type == .modification {
            return draftParts.contains { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        }
        return !selectedItems.isEmpty || !(cost.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    /// 该客户车型的保养机油参考（数据库查到时显示）
    private var oilReference: String? {
        BikeDatabase.lookup(modelName: customer.bikeModel)?.oilReferenceText
    }

    /// 已签名的缩略图（白底黑字 PNG），未签时为 nil
    private var signatureImage: UIImage? {
        guard let data = signatureDrawing.signaturePNGData() else { return nil }
        return UIImage(data: data)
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
                    ForEach(projectOptions, id: \.self) { item in
                        let selected = selectedItems.contains(item)
                        let isCustom = CustomProjectStore.isCustom(item)
                        HStack(spacing: 4) {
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
                }
                .padding(.vertical, 4)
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

            // 客户手写签名：放在最下边、备注下面，客户直接在师傅手机上签名确认（可选）
            // 注意：画布不能直接嵌在 Form 里，Form 的滚动手势会拦截触摸导致写不上字；
            // 这里只放签名缩略图和按钮，画画在全屏弹窗 SignatureSheetView 里完成。
            Section("客户签名（可选）") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("请客户直接在手机上用手指签名确认。")
                        .font(.system(size: 13))
                        .foregroundColor(Color.mutedText)
                    if let signatureImage = signatureImage {
                        Image(uiImage: signatureImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: 120)
                            .background(Color.white)
                            .cornerRadius(12)
                    } else {
                        Text("未签名")
                            .font(.system(size: 14))
                            .foregroundColor(Color.mutedText)
                            .frame(maxWidth: .infinity, minHeight: 60)
                            .background(Color.white.opacity(0.08))
                            .cornerRadius(12)
                    }
                    HStack {
                        Button {
                            showSignatureSheet = true
                        } label: {
                            Label(signatureDrawing.strokes.isEmpty ? "点击签名" : "重新签名", systemImage: "pencil.and.scribble")
                                .foregroundColor(Color.racingOrange)
                        }
                        Spacer()
                        Button("清除重签") {
                            signatureDrawing = PKDrawing()
                        }
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Color.racingOrange)
                        .disabled(signatureDrawing.strokes.isEmpty)
                    }
                }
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
        .onAppear {
            projectOptions = CustomProjectStore.allProjects
        }
        .fullScreenCover(isPresented: $showSignatureSheet) {
            SignatureSheetView(drawing: $signatureDrawing)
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
            Text(type == .modification ? "改装至少要添加一个改件。" : "请至少选择一个项目或填写费用。")
        }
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
        // 客户签名：有笔画才存，没有签名也能正常保存
        let signatureData = signatureDrawing.signaturePNGData()
        let record = ServiceRecord(
            date: date,
            type: type,
            items: Array(selectedItems),
            cost: Double(cost) ?? 0,
            laborFee: 0,
            mileage: recordMileage,
            nextServiceDate: hasNextDate ? nextServiceDate : nil,
            nextServiceMileage: Int(nextServiceMileage),
            notes: notes,
            signatureData: signatureData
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

    var subtotal: Double {
        Double(quantity) * (Double(unitPrice) ?? 0)
    }

    /// 该改件小计（含单独工时费）
    var partTotal: Double {
        subtotal + (Double(laborFee) ?? 0)
    }
}
