import SwiftUI

/// 新建 / 编辑客户档案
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
        }
    }

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
            && !phone.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        Form {
            Section("客户信息") {
                TextField("姓名", text: $name)
                TextField("手机号", text: $phone)
                    .keyboardType(.phonePad)
                TextField("微信号", text: $wechat)
                    .textInputAutocapitalization(.never)
            }

            Section("车辆信息") {
                TextField("品牌车型，如 川崎 Ninja 400", text: $bikeModel)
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
        .navigationTitle(customer == nil ? "新建客户" : "编辑客户")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
        }
        .alert("请填写完整", isPresented: $showValidationAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text("姓名和手机号不能为空。")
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
