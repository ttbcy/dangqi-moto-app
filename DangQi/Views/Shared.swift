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
