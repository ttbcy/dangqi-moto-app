import SwiftData
import SwiftUI

/// 新建 / 编辑客户档案：姓名、手机号、微信号均为选填
struct CustomerFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var customer: Customer?

    @Query(sort: \Customer.createdAt) private var allCustomers: [Customer]
    @State private var ignoreDuplicate = false
    @State private var showDuplicateAlert = false

    @State private var name = ""
    @State private var phone = ""
    @State private var wechat = ""
    @State private var bikeModel = ""
    @State private var displacement = ""
    @State private var plate = ""
    @State private var mileage = ""
    @State private var notes = ""
    @State private var selectedBike: BikeModel?
    @State private var showBikePicker = false
    @State private var showValidationAlert = false

    init(customer: Customer? = nil) {
        self.customer = customer
        if let customer = customer {
            _name = State(initialValue: customer.name)
            _phone = State(initialValue: customer.phone)
            _wechat = State(initialValue: customer.wechat)
            _bikeModel = State(initialValue: customer.bikeModel)
            _displacement = State(initialValue: customer.displacement > 0 ? "\(customer.displacement)" : "")
            _plate = State(initialValue: customer.plate)
            _mileage = State(initialValue: customer.mileage > 0 ? "\(customer.mileage)" : "")
            _notes = State(initialValue: customer.notes)
            _selectedBike = State(initialValue: BikeDatabase.lookup(modelName: customer.bikeModel))
        }
    }

    /// 至少填一项能认出这辆车/这个人的信息即可建档
    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
            || !bikeModel.trimmingCharacters(in: .whitespaces).isEmpty
            || !plate.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// 姓名和车牌都相同的历史客户（编辑自己时排除自己）
    /// 比对时去掉“·”（老数据存的是“豫A·88888”，新输入不带“·”，要能认出是同一辆车）
    private var duplicates: [Customer] {
        let n = name.trimmingCharacters(in: .whitespaces)
        let p = plate.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "·", with: "")
        guard !n.isEmpty, !p.isEmpty else { return [] }
        return allCustomers.filter { c in
            c.name.trimmingCharacters(in: .whitespaces) == n
                && c.plate.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "·", with: "") == p
                && c.persistentModelID != customer?.persistentModelID
        }
    }

    var body: some View {
        Form {
            Section("客户信息（选填）") {
                TextField("姓名（选填）", text: $name)
                TextField("手机号（选填）", text: $phone)
                    .keyboardType(.phonePad)
                TextField("微信号（选填）", text: $wechat)
                    .textInputAutocapitalization(.never)
            }

            Section("车辆信息") {
                HStack {
                    TextField("品牌车型，可手动输入", text: $bikeModel)
                        .onChange(of: bikeModel) { _, newValue in
                            // 手填车型时，若与已选数据库车型不一致，清除数据库关联
                            if let selected = selectedBike, selected.displayName != newValue {
                                selectedBike = nil
                            }
                        }
                    Button {
                        showBikePicker = true
                    } label: {
                        Label("数据库选择", systemImage: "book.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Color.racingOrange)
                    }
                    .buttonStyle(.plain)
                }
                if let selected = selectedBike {
                    Text(selected.oilReferenceText)
                        .font(.system(size: 13))
                        .foregroundColor(Color.racingOrange)
                }
                TextField("排量（cc），如 399", text: $displacement)
                    .keyboardType(.numberPad)
                PlateInputView(plate: $plate)
                TextField("当前公里数（km）", text: $mileage)
                    .keyboardType(.numberPad)
            }

            // 发现重复客户：姓名和车牌都相同，提示合并，避免重复录入
            if !duplicates.isEmpty && !ignoreDuplicate {
                Section {
                    ForEach(duplicates) { dup in
                        VStack(alignment: .leading, spacing: 8) {
                            Text("发现重复客户")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(Color.racingOrange)
                            Text("\(dup.displayName) · \(dup.bikeModel) · \(dup.plate)")
                                .font(.system(size: 14))
                                .foregroundColor(Color.mutedText)
                            Button {
                                mergeInto(dup)
                            } label: {
                                Text("合并到已有客户")
                                    .font(.system(size: 15, weight: .bold))
                                    .frame(maxWidth: .infinity, alignment: .center)
                            }
                            .buttonStyle(OrangeButtonStyle())
                            Button("这是不同客户，仍要新建") {
                                ignoreDuplicate = true
                            }
                            .font(.system(size: 14))
                            .foregroundColor(Color.mutedText)
                            .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                }
            }

            Section("备注") {
                TextField("备注（可选）", text: $notes, axis: .vertical)
                    .lineLimit(3...)
            }

            Section {
                Button {
                    save()
                } label: {
                    Text(customer == nil ? "保存档案" : "保存修改")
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
        .navigationTitle(customer == nil ? "新建客户" : "编辑客户")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
        }
        .sheet(isPresented: $showBikePicker) {
            NavigationStack {
                BikeDatabaseView { bike in
                    selectedBike = bike
                    bikeModel = bike.displayName
                    displacement = "\(bike.displacementCc)"
                }
            }
        }
        .alert("请填写完整", isPresented: $showValidationAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text("请至少填写姓名、车型或车牌号中的一项。")
        }
        .alert("发现重复客户", isPresented: $showDuplicateAlert) {
            Button("合并到已有客户") {
                if let dup = duplicates.first { mergeInto(dup) }
            }
            Button("仍要新建") {
                ignoreDuplicate = true
                save()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("已有同名同车牌的客户：\(duplicates.first?.displayName ?? "") · \(duplicates.first?.plate ?? "")。合并会把新填的内容补进已有档案，不会重复建档。")
        }
    }

    /// 合并到已有客户：只补空项，不覆盖已有内容
    private func mergeInto(_ dup: Customer) {
        if dup.name.isEmpty { dup.name = name.trimmingCharacters(in: .whitespaces) }
        if dup.phone.isEmpty { dup.phone = phone.trimmingCharacters(in: .whitespaces) }
        if dup.wechat.isEmpty { dup.wechat = wechat.trimmingCharacters(in: .whitespaces) }
        if dup.bikeModel.isEmpty { dup.bikeModel = bikeModel.trimmingCharacters(in: .whitespaces) }
        if dup.displacement == 0 { dup.displacement = Int(displacement) ?? 0 }
        if dup.plate.isEmpty { dup.plate = plate.trimmingCharacters(in: .whitespaces) }
        if dup.mileage == 0 { dup.mileage = Int(mileage) ?? 0 }
        if dup.notes.isEmpty { dup.notes = notes }
        try? modelContext.save()
        dismiss()
    }

    private func save() {
        if !isValid {
            showValidationAlert = true
            return
        }
        if !ignoreDuplicate, !duplicates.isEmpty {
            showDuplicateAlert = true
            return
        }
        let displacementValue = Int(displacement) ?? 0
        let mileageValue = Int(mileage) ?? 0
        if let customer = customer {
            customer.name = name.trimmingCharacters(in: .whitespaces)
            customer.phone = phone.trimmingCharacters(in: .whitespaces)
            customer.wechat = wechat.trimmingCharacters(in: .whitespaces)
            customer.bikeModel = bikeModel.trimmingCharacters(in: .whitespaces)
            customer.displacement = displacementValue
            customer.plate = plate.trimmingCharacters(in: .whitespaces)
            customer.mileage = mileageValue
            customer.notes = notes
        } else {
            let newCustomer = Customer(
                name: name.trimmingCharacters(in: .whitespaces),
                phone: phone.trimmingCharacters(in: .whitespaces),
                wechat: wechat.trimmingCharacters(in: .whitespaces),
                bikeModel: bikeModel.trimmingCharacters(in: .whitespaces),
                displacement: displacementValue,
                plate: plate.trimmingCharacters(in: .whitespaces),
                mileage: mileageValue,
                notes: notes
            )
            modelContext.insert(newCustomer)
        }
        try? modelContext.save()
        dismiss()
    }
}

/// 车牌快捷输入：先点省份简称（豫排第一），再点字母，最后手输号码，拼成“豫A·88888”
struct PlateInputView: View {
    @Binding var plate: String
    @State private var region = "豫"
    @State private var letter = "A"
    @State private var rest = ""

    /// 省份简称：豫排第一（本地河南），其余按常用顺序
    static let regions = ["豫", "晋", "湘", "京", "津", "冀", "辽", "吉", "黑", "沪", "苏", "浙", "皖", "闽", "赣", "鲁", "鄂", "粤", "桂", "琼", "渝", "川", "贵", "云", "藏", "陕", "甘", "青", "宁", "新", "蒙"]
    static let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ").map(String.init)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("省份简称")
                .font(.system(size: 13))
                .foregroundColor(Color.mutedText)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Self.regions, id: \.self) { r in
                        chip(r, selected: region == r) {
                            region = r
                            sync()
                        }
                    }
                }
            }
            Text("字母")
                .font(.system(size: 13))
                .foregroundColor(Color.mutedText)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Self.letters, id: \.self) { l in
                        chip(l, selected: letter == l) {
                            letter = l
                            sync()
                        }
                    }
                }
            }
            HStack(spacing: 6) {
                Text("\(region)\(letter)")
                    .font(.system(size: 17, weight: .bold))
                TextField("号码，如 88888", text: $rest)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .onChange(of: rest) { _, _ in sync() }
            }
        }
        .onAppear { parse() }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(selected ? .white : Color.mutedText)
                .frame(width: 36, height: 36)
                .background(selected ? Color.racingOrange : Color.white.opacity(0.1))
                .cornerRadius(8)
        }
        .buttonStyle(.plain)
    }

    /// 编辑已有客户时，把存着的车牌拆回省简称 + 字母 + 号码
    private func parse() {
        let p = plate.trimmingCharacters(in: .whitespaces)
        guard !p.isEmpty else { return }
        let chars = Array(p)
        if chars.count >= 2, Self.regions.contains(String(chars[0])), Self.letters.contains(String(chars[1])) {
            region = String(chars[0])
            letter = String(chars[1])
            var tail = String(chars.dropFirst(2))
            if tail.hasPrefix("·") { tail.removeFirst() }
            rest = tail
        } else {
            rest = p
        }
    }

    /// 拼回完整车牌写回绑定（不带“·”，如 豫A88888）
    private func sync() {
        let cleanRest = rest.trimmingCharacters(in: .whitespaces)
        plate = cleanRest.isEmpty ? "" : "\(region)\(letter)\(cleanRest)"
    }
}
