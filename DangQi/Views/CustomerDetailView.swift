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
struct RecordDetailCard: View {
    let customer: Customer
    let record: ServiceRecord
    var onEdit: (() -> Void)? = nil

    var body: some View {
        GarageCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ServiceTypeBadge(type: record.type)
                    Text(dateText(record.date))
                        .font(.system(size: 14))
                        .foregroundColor(Color.mutedText)
                    Spacer()
                    Text(moneyText(record.total))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Color.racingOrange)
                    if let onEdit = onEdit {
                        Button("修改") { onEdit() }
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(Color.racingOrange)
                    }
                }
                // 项目标签
                if !record.items.isEmpty {
                    FlowChips(items: record.items)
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

/// 自动换行的标签云
struct FlowChips: View {
    let items: [String]

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(items, id: \.self) { item in
                Text(item)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.12))
                    .cornerRadius(14)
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
