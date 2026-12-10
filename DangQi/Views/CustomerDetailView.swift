import SwiftData
import SwiftUI

/// 客户档案详情：信息卡 + 服务历史时间线
struct CustomerDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let customer: Customer

    @State private var showRecordForm = false
    @State private var showEditForm = false
    @State private var showDeleteConfirm = false
    @State private var showCopyAlert = false
    @State private var showContactOptions = false
    @State private var recordToEdit: ServiceRecord?

    private var sortedRecords: [ServiceRecord] {
        customer.records.sorted { $0.date > $1.date }
    }

    /// 拨打客户电话（只留数字后拨号）
    private func callCustomer() {
        let digits = customer.phone.filter { $0.isNumber }
        guard let url = URL(string: "tel://\(digits)"), UIApplication.shared.canOpenURL(url) else { return }
        UIApplication.shared.open(url)
    }

    /// 给客户发短信（打开系统短信 App，内容自己填）
    private func messageCustomer() {
        let digits = customer.phone.filter { $0.isNumber }
        guard let url = URL(string: "sms://\(digits)"), UIApplication.shared.canOpenURL(url) else { return }
        UIApplication.shared.open(url)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // 信息卡
                GarageCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(customer.displayName)
                                .font(.system(size: 24, weight: .heavy))
                                .foregroundColor(.white)
                            Spacer()
                            if customer.isDue {
                                Text("待提醒")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.racingOrange)
                                    .cornerRadius(10)
                            }
                        }
                        InfoRow(label: "手机号", value: customer.phone) {
                            if let url = URL(string: "tel://\(customer.phone)") {
                                UIApplication.shared.open(url)
                            }
                        }
                        InfoRow(label: "微信号", value: customer.wechat.isEmpty ? "未填写" : customer.wechat) {
                            if !customer.wechat.isEmpty {
                                UIPasteboard.general.string = customer.wechat
                                showCopyAlert = true
                            }
                        }
                        InfoRow(label: "车型", value: customer.bikeModel)
                        InfoRow(label: "排量", value: customer.displacement > 0 ? "\(customer.displacement)cc" : "未填写")
                        InfoRow(label: "车牌号", value: customer.plate.isEmpty ? "未填写" : customer.plate)
                        InfoRow(label: "当前公里数", value: "\(customer.mileage) km")
                        if !customer.notes.isEmpty {
                            InfoRow(label: "备注", value: customer.notes)
                        }
                    }
                }

                // 联系客户：有电话时可一键打电话或发短信
                if !customer.phone.isEmpty {
                    Button {
                        showContactOptions = true
                    } label: {
                        Label("联系客户", systemImage: "phone.fill")
                    }
                    .buttonStyle(OrangeButtonStyle())
                }

                // 服务历史
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("服务历史")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(.white)
                        Spacer()
                        Text("\(sortedRecords.count) 条")
                            .font(.system(size: 14))
                            .foregroundColor(Color.mutedText)
                    }
                    if sortedRecords.isEmpty {
                        Text("暂无记录，点下方按钮记第一笔。")
                            .font(.system(size: 15))
                            .foregroundColor(Color.mutedText)
                            .padding(.vertical, 8)
                    } else {
                        ForEach(sortedRecords) { record in
                            RecordDetailCard(customer: customer, record: record) {
                                recordToEdit = record
                            }
                        }
                    }
                }

                Button {
                    showRecordForm = true
                } label: {
                    Label("新增维修记录", systemImage: "plus")
                }
                .buttonStyle(OrangeButtonStyle())
            }
            .padding(16)
        }
        .background(Color.garageBackground)
        .navigationTitle("客户档案")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button("编辑客户") { showEditForm = true }
                    Button("删除客户", role: .destructive) { showDeleteConfirm = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showRecordForm) {
            NavigationStack {
                ServiceRecordFormView(customer: customer)
            }
        }
        .sheet(isPresented: $showEditForm) {
            NavigationStack {
                CustomerFormView(customer: customer)
            }
        }
        .sheet(item: $recordToEdit) { record in
            NavigationStack {
                ServiceRecordFormView(customer: customer, record: record)
            }
        }
        .confirmationDialog("联系 \(customer.displayName)", isPresented: $showContactOptions) {
            Button("打电话 \(customer.phone)") { callCustomer() }
            Button("发短信") { messageCustomer() }
            Button("取消", role: .cancel) {}
        }
        .alert("已复制微信号", isPresented: $showCopyAlert) {
            Button("好", role: .cancel) {}
        }
        .alert("删除客户？", isPresented: $showDeleteConfirm) {
            Button("删除", role: .destructive) {
                modelContext.delete(customer)
                try? modelContext.save()
                dismiss()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将同时删除该客户的全部服务记录与改装清单，无法恢复。")
        }
    }
}

private struct InfoRow: View {
    let label: String
    let value: String
    var onTap: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.system(size: 14))
                .foregroundColor(Color.mutedText)
                .frame(width: 84, alignment: .leading)
            if let onTap = onTap {
                Button(action: onTap) {
                    Text(value)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Color.racingOrange)
                }
            } else {
                Text(value)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.white)
            }
            Spacer()
        }
    }
}

/// 时间线里的一条记录卡片（保养/维修记录带一键分享；改装记录在清单页分享）
/// 项目 chip 每个都带删除叉，点一下直接从这条记录里删掉并保存，不用进完整表单；
/// 卡片上的“添加项目”从统一池子里选，点一下立即加上并保存
struct RecordDetailCard: View {
    @Environment(\.modelContext) private var modelContext
    let customer: Customer
    let record: ServiceRecord
    var onEdit: (() -> Void)? = nil

    @State private var showAddItem = false

    var body: some View {
        GarageCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ServiceTypeBadge(type: record.type)
                    Text(dateText(record.date))
                        .font(.system(size: 14))
                        .foregroundColor(Color.mutedText)
                    Spacer()
                    Text("总价 \(moneyText(record.total))")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(Color.racingOrange)
                    if let onEdit = onEdit {
                        Button("修改") { onEdit() }
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(Color.racingOrange)
                    }
                }
                // 项目标签：✓ 的项目带绿色 ✓，点 × 从这条记录里删掉并立即保存
                if !record.items.isEmpty {
                    FlowChips(items: record.items, mark: "✓", markColor: Color(red: 0.2, green: 0.75, blue: 0.4)) { item in
                        record.items.removeAll { $0 == item }
                        record.itemPartsCosts.removeValue(forKey: item)
                        record.itemLaborFees.removeValue(forKey: item)
                        try? modelContext.save()
                    }
                }
                // 改装/维修项目费用：每项小项目的配件费和工时费
                if (record.type == .modification || record.type == .repair) && (!record.itemPartsCosts.isEmpty || !record.itemLaborFees.isEmpty) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("项目费用")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                        ForEach(record.items.sorted(), id: \.self) { item in
                            let partsCost = record.itemPartsCosts[item] ?? 0
                            let laborFee = record.itemLaborFees[item] ?? 0
                            if partsCost > 0 || laborFee > 0 {
                                HStack {
                                    Text(item)
                                        .font(.system(size: 13))
                                        .foregroundColor(Color.mutedText)
                                    Spacer()
                                    Text("配件 \(moneyText(partsCost))")
                                        .font(.system(size: 13))
                                        .foregroundColor(Color.mutedText)
                                    Text("工时 \(moneyText(laborFee))")
                                        .font(.system(size: 13))
                                        .foregroundColor(Color.mutedText)
                                }
                            }
                        }
                        HStack {
                            Text("项目费用合计")
                                .font(.system(size: 13))
                                .foregroundColor(Color.mutedText)
                            Spacer()
                            Text(moneyText(record.itemPartsCostsTotal + record.itemLaborFeesTotal))
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(Color.racingOrange)
                        }
                    }
                }
                // 发现问题：✗ 的项目单独一块红底显示，点 × 从问题列表里删掉并立即保存
                if !record.issueItems.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("发现问题")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Color(red: 0.95, green: 0.3, blue: 0.25))
                        FlowChips(items: record.issueItems, mark: "✗", markColor: Color(red: 0.95, green: 0.3, blue: 0.25), textColor: Color(red: 1.0, green: 0.55, blue: 0.5)) { item in
                            record.issueItems.removeAll { $0 == item }
                            try? modelContext.save()
                        }
                    }
                    .padding(10)
                    .background(Color(red: 0.95, green: 0.3, blue: 0.25).opacity(0.12))
                    .cornerRadius(12)
                }
                Button {
                    showAddItem = true
                } label: {
                    Label("添加项目", systemImage: "plus.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Color.racingOrange)
                }
                .buttonStyle(.plain)
                .sheet(isPresented: $showAddItem) {
                    NavigationStack {
                        AddItemToRecordView(record: record)
                    }
                }
                HStack(spacing: 16) {
                    Label("\(record.mileage) km", systemImage: "gauge.with.dots.needle.50percent")
                        .font(.system(size: 13))
                        .foregroundColor(Color.mutedText)
                    if let next = record.nextServiceDate {
                        Label("下次保养 \(dateText(next))", systemImage: "calendar")
                            .font(.system(size: 13))
                            .foregroundColor(daysFromToday(next) <= 0 ? Color.racingOrange : Color.mutedText)
                    }
                }
                if !record.oilBrand.isEmpty || !record.oilFilterBrand.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        if !record.oilBrand.isEmpty {
                            Text("使用机油品牌：\(record.oilBrand)")
                                .font(.system(size: 13))
                                .foregroundColor(Color.mutedText)
                        }
                        if !record.oilFilterBrand.isEmpty {
                            Text("使用机油滤芯品牌：\(record.oilFilterBrand)")
                                .font(.system(size: 13))
                                .foregroundColor(Color.mutedText)
                        }
                    }
                }
                if !record.notes.isEmpty {
                    Text(record.notes)
                        .font(.system(size: 14))
                        .foregroundColor(Color.mutedText)
                }
                // 客户手写签名确认
                if let data = record.signatureData, let uiImage = UIImage(data: data) {
                    VStack(alignment: .leading, spacing: 4) {
                        Divider().background(Color.white.opacity(0.12))
                        Text("客户已签名确认")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(Color.racingOrange)
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 64)
                            .background(Color.white)
                            .cornerRadius(8)
                    }
                }
                // 保养/维修清单一键分享（复制文字 / 微信分享）
                if record.type != .modification {
                    Divider().background(Color.white.opacity(0.12))
                    ShareButtonsView(text: serviceRecordShareText(customer: customer, record: record))
                }
                // 改装清单摘要
                if record.type == .modification && !record.parts.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Divider().background(Color.white.opacity(0.12))
                        Text("改装清单 · 共 \(record.parts.count) 个改件")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                        ForEach(record.parts.prefix(3)) { part in
                            HStack {
                                Text("\(part.name) · \(part.brand)")
                                    .font(.system(size: 13))
                                    .foregroundColor(Color.mutedText)
                                Spacer()
                                Text("×\(part.quantity)  \(moneyText(part.subtotal))")
                                    .font(.system(size: 13))
                                    .foregroundColor(Color.mutedText)
                            }
                        }
                        NavigationLink(destination: PartsListView(record: record, customer: customer)) {
                            Text("查看清单")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(Color.racingOrange)
                        }
                    }
                }
            }
        }
    }
}

/// 自动换行的标签云；传 onDelete 时每个 chip 都带删除叉，点一下回调删掉该项目；
/// 传 mark 时每个 chip 前面带一个标记（如 ✓ / ✗），textColor 可改文字颜色
struct FlowChips: View {
    let items: [String]
    var mark: String? = nil
    var markColor: Color = .white
    var textColor: Color = .white
    var onDelete: ((String) -> Void)? = nil

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(items, id: \.self) { item in
                HStack(spacing: 4) {
                    if let mark = mark {
                        Text(mark)
                            .font(.system(size: 13, weight: .heavy))
                            .foregroundColor(markColor)
                    }
                    Text(item)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(textColor)
                    if let onDelete = onDelete {
                        Button {
                            onDelete(item)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundColor(.white.opacity(0.8))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.white.opacity(0.12))
                .cornerRadius(14)
            }
        }
    }
}

/// 给一条已有记录加项目：保养记录从 12 个常规保养项目里选，
/// 维修/改装记录从原项目库里选；已经在记录里的不出现，
/// 点一下立即加进这条记录并保存，不用再点保存；可连续加多个，点“完成”返回
private struct AddItemToRecordView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let record: ServiceRecord

    @State private var searchText = ""

    /// 这条记录能加的项目：保养记录从 12 个常规保养项目里选，
    /// 维修/改装记录从原项目库里选；已经在记录里的项目不出现
    private var availableItems: [String] {
        let pool: [String]
        if record.type == .maintenance {
            pool = MaintenanceItemStore.items(for: .basic)
        } else {
            pool = CustomProjectStore.allProjects
        }
        let q = searchText.trimmingCharacters(in: .whitespaces)
        return pool.filter { item in
            !isAlreadyInRecord(item)
                && (q.isEmpty || item.localizedCaseInsensitiveContains(q))
        }
    }

    /// 这个项目是不是已经在记录里（在 items 或 issueItems 里都算已有；
    /// 保养记录里旧叫法也算已有：老记录存的“换机油”和保养库里的“机油更换”是同一个项目）
    private func isAlreadyInRecord(_ item: String) -> Bool {
        if record.items.contains(item) || record.issueItems.contains(item) { return true }
        guard record.type == .maintenance,
              let legacy = Self.legacyName(of: item)
        else { return false }
        return record.items.contains(legacy) || record.issueItems.contains(legacy)
    }

    /// 保养项目规范名 → 老记录里可能存的旧叫法
    private static let legacyNames: [String: String] = [
        "机油更换": "换机油",
        "机油滤芯更换": "换机滤",
        "刹车片更换": "换刹车片",
        "轮胎更换": "换轮胎",
        "链条更换": "换链条",
        "火花塞更换": "换火花塞",
        "空气滤芯更换": "换空滤",
        "刹车制动油更换": "换刹车油",
    ]

    private static func legacyName(of canonicalName: String) -> String? {
        legacyNames[canonicalName]
    }

    var body: some View {
        List {
            Section {
                TextField("搜项目", text: $searchText)
            }
            if availableItems.isEmpty {
                Text(searchText.trimmingCharacters(in: .whitespaces).isEmpty
                     ? "项目库里的项目都已经在这条记录里了。"
                     : "没找到相关项目。")
                    .font(.system(size: 15))
                    .foregroundColor(Color.mutedText)
            }
            ForEach(availableItems, id: \.self) { item in
                Button {
                    record.items.append(item)
                    try? modelContext.save()
                } label: {
                    HStack {
                        Text(item)
                            .font(.system(size: 16))
                            .foregroundColor(.white)
                        Spacer()
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(Color.racingOrange)
                    }
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.cardBackground)
            }
            Section {
                Text("点一下就加进这条记录并保存，不用再点保存；加完的项目会从列表里消失，点右上角“完成”返回。")
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.garageBackground)
        .navigationTitle("添加项目")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("完成") { dismiss() }
            }
        }
    }
}

/// 简单流式布局
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > width && x > 0 {
                x = 0
                y += lineHeight + spacing
                lineHeight = 0
            }
            lineHeight = max(lineHeight, size.height)
            x += size.width + spacing
        }
        return CGSize(width: width, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += lineHeight + spacing
                lineHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
            lineHeight = max(lineHeight, size.height)
            x += size.width + spacing
        }
    }
}
