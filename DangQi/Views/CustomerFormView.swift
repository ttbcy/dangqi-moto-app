import SwiftUI

/// 新建 / 编辑客户档案：姓名、手机号、微信号均为选填
struct CustomerFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var customer: Customer?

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
                TextField("车牌号，如 豫A·88888", text: $plate)
                    .textInputAutocapitalization(.characters)
                TextField("当前公里数（km）", text: $mileage)
                    .keyboardType(.numberPad)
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
    }

    private func save() {
        if !isValid {
            showValidationAlert = true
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
