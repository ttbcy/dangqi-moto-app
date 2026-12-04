import SwiftUI

// MARK: - 主题：深炭黑 + 竞速橙（与设计图一致）

extension Color {
    /// 竞速橙，主强调色
    static let racingOrange = Color(red: 1.0, green: 0.45, blue: 0.05)
    /// 深炭黑，页面背景
    static let garageBackground = Color(red: 0.10, green: 0.10, blue: 0.11)
    /// 卡片底色
    static let cardBackground = Color(red: 0.17, green: 0.17, blue: 0.18)
    /// 卡片描边
    static let cardBorder = Color.white.opacity(0.08)
    /// 次要文字
    static let mutedText = Color(white: 0.65)
    /// 微信绿，用于“微信提醒”按钮
    static let wechatGreen = Color(red: 0.03, green: 0.76, blue: 0.38)
}

// MARK: - 格式化

private let moneyFormatter: NumberFormatter = {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.maximumFractionDigits = 0
    f.groupingSeparator = ","
    return f
}()

/// ¥1,234 样式
func moneyText(_ value: Double) -> String {
    "¥" + (moneyFormatter.string(from: NSNumber(value: value)) ?? "0")
}

private let dateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "zh_CN")
    f.dateFormat = "yyyy-MM-dd"
    return f
}()

private let monthFormatter: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "zh_CN")
    f.dateFormat = "yyyy年M月"
    return f
}()

/// 2026-12-04
func dateText(_ date: Date) -> String {
    dateFormatter.string(from: date)
}

/// 2026年12月
func monthText(_ date: Date) -> String {
    monthFormatter.string(from: date)
}

/// 距今天的天数（过去为负）
func daysFromToday(_ date: Date) -> Int {
    let start = Calendar.current.startOfDay(for: Date())
    let target = Calendar.current.startOfDay(for: date)
    return Calendar.current.dateComponents([.day], from: start, to: target).day ?? 0
}

// MARK: - 通用小组件

/// 圆角卡片容器
struct GarageCard<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    var body: some View {
        content
            .padding(16)
            .background(Color.cardBackground)
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.cardBorder, lineWidth: 1)
            )
    }
}

/// 服务类型小徽章
struct ServiceTypeBadge: View {
    let type: ServiceType
    var body: some View {
        Text(type.rawValue)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(type.color)
            .cornerRadius(6)
    }
}

/// 橙色大按钮样式
struct OrangeButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .bold))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.racingOrange)
            .cornerRadius(12)
            .opacity(configuration.isPressed ? 0.8 : 1.0)
    }
}

// MARK: - 分享文案与一键分享

/// 服务记录分享文本：保养/维修列项目，改装列改件（含品牌、数量、单价、工时费、小计）
func serviceRecordShareText(customer: Customer, record: ServiceRecord) -> String {
    var lines: [String] = []
    let kind = record.type == .modification ? "改装清单" : (record.type == .maintenance ? "保养清单" : "维修清单")
    lines.append("荡骑机车工作室 · \(kind)")
    lines.append("客户：\(customer.displayName)")
    lines.append("车型：\(customer.bikeModel)\(customer.plate.isEmpty ? "" : " · 车牌 \(customer.plate)")")
    lines.append("日期：\(dateText(record.date))")
    lines.append("----------------")
    if record.type == .modification {
        for part in record.parts {
            var line = "\(part.name) · \(part.brand.isEmpty ? "未注明品牌" : part.brand) ×\(part.quantity)  单价 \(moneyText(part.unitPrice))  小计 \(moneyText(part.subtotal))"
            if part.laborFee > 0 {
                line += "（工时 \(moneyText(part.laborFee))）"
            }
            lines.append(line)
        }
        lines.append("----------------")
        lines.append("共 \(record.parts.count) 个改件，改件合计 \(moneyText(record.partsTotal))")
        lines.append("工时合计 \(moneyText(record.partsLaborTotal + record.laborFee))")
    } else {
        for item in record.items {
            lines.append("· \(item)")
        }
        lines.append("本次里程：\(record.mileage) km")
        lines.append("费用：\(moneyText(record.cost))")
        if let next = record.nextServiceDate {
            lines.append("下次保养：\(dateText(next))")
        }
        if let nextMileage = record.nextServiceMileage {
            lines.append("下次保养里程：\(nextMileage) km")
        }
        if !record.notes.isEmpty {
            lines.append("备注：\(record.notes)")
        }
    }
    lines.append("总计 \(moneyText(record.total))")
    return lines.joined(separator: "\n")
}

/// 一键分享：两个操作——复制文字 / 微信分享（系统分享框，不接微信 SDK）
struct ShareButtonsView: View {
    let text: String
    @State private var showCopiedAlert = false

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Button {
                    UIPasteboard.general.string = text
                    showCopiedAlert = true
                } label: {
                    Label("复制文字", systemImage: "doc.on.doc")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color.white.opacity(0.12))
                        .cornerRadius(12)
                }
                ShareLink(item: text) {
                    Label("微信分享", systemImage: "square.and.arrow.up")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color.wechatGreen)
                        .cornerRadius(12)
                }
            }
            Text("微信分享通过系统分享框发送，在里面选微信、再选联系人发过去。")
                .font(.system(size: 12))
                .foregroundColor(Color.mutedText)
        }
        .alert("已复制", isPresented: $showCopiedAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text("清单文字已复制到剪贴板，可以粘贴发给客户。")
        }
    }
}
