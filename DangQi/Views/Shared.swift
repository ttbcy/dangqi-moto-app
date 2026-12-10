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

/// 服务记录分享文本：保养列项目（✓ 没问题、✗ 有问题，有问题的再单列一行“发现问题”）、
/// 总价行叫“总价”且只出现一次；维修列项目，改装列改件（含品牌、数量、单价、工时费、小计）
func serviceRecordShareText(customer: Customer, record: ServiceRecord) -> String {
    var lines: [String] = []
    let kind = record.type == .modification ? "改装清单" : (record.type == .maintenance ? "保养清单" : "维修清单")
    lines.append("荡骑机车工作室 · \(kind)")
    lines.append("客户：\(customer.displayName)")
    lines.append("车型：\(customer.bikeModel)\(customer.plate.isEmpty ? "" : " · 车牌 \(customer.plate)")")
    lines.append("日期：\(dateText(record.date))")
    lines.append("----------------")
    if record.type == .modification {
        // 改装项目：每项小项目单独的配件费和工时费
        if !record.items.isEmpty {
            for item in record.items.sorted() {
                let partsCost = record.itemPartsCosts[item] ?? 0
                let laborFee = record.itemLaborFees[item] ?? 0
                if partsCost > 0 || laborFee > 0 {
                    lines.append("\(item)  配件 \(moneyText(partsCost))  工时 \(moneyText(laborFee))")
                } else {
                    lines.append("\(item)")
                }
            }
            if !record.itemPartsCosts.isEmpty || !record.itemLaborFees.isEmpty {
                lines.append("项目费用合计 \(moneyText(record.itemPartsCostsTotal + record.itemLaborFeesTotal))")
            }
            lines.append("----------------")
        }
        for part in record.parts {
            var line = "\(part.name) · \(part.brand.isEmpty ? "未注明品牌" : part.brand) ×\(part.quantity)  单价 \(moneyText(part.unitPrice))  小计 \(moneyText(part.subtotal))"
            if part.laborFee > 0 {
                line += "（工时 \(moneyText(part.laborFee))）"
            }
            lines.append(line)
        }
        if !record.parts.isEmpty {
            lines.append("----------------")
            lines.append("共 \(record.parts.count) 个改件，改件合计 \(moneyText(record.partsTotal))")
            lines.append("工时合计 \(moneyText(record.partsLaborTotal + record.laborFee))")
        }
    } else {
        if record.type == .maintenance {
            // 保养记录：✓ 是检查了没问题，✗ 是检查了有问题；有问题的单独列一行让客户一眼看到
            for item in record.items {
                lines.append("· \(item) ✓")
            }
            for item in record.issueItems {
                lines.append("· \(item) ✗")
            }
            if !record.issueItems.isEmpty {
                lines.append("发现问题：\(record.issueItems.joined(separator: "、"))")
            }
        } else {
            // 维修：每项小项目单独的配件费和工时费
            for item in record.items.sorted() {
                let partsCost = record.itemPartsCosts[item] ?? 0
                let laborFee = record.itemLaborFees[item] ?? 0
                if partsCost > 0 || laborFee > 0 {
                    lines.append("· \(item)  配件 \(moneyText(partsCost))  工时 \(moneyText(laborFee))")
                } else {
                    lines.append("· \(item)")
                }
            }
            if !record.itemPartsCosts.isEmpty || !record.itemLaborFees.isEmpty {
                lines.append("项目费用合计 \(moneyText(record.itemPartsCostsTotal + record.itemLaborFeesTotal))")
            }
        }
        if !record.oilBrand.isEmpty {
            lines.append("使用机油品牌：\(record.oilBrand)")
        }
        if !record.oilFilterBrand.isEmpty {
            lines.append("使用机油滤芯品牌：\(record.oilFilterBrand)")
        }
        lines.append("本次里程：\(record.mileage) km")
        // 保养记录的总价行叫“总价”；维修记录保持“费用”不动
        if record.type == .maintenance {
            lines.append("总价：\(moneyText(record.cost))")
        } else {
            lines.append("费用：\(moneyText(record.cost))")
        }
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
    // 保养记录的总价已经在上面写过一次，这里不再重复；
    // 维修/改装记录保持原来的“总计”行不动
    if record.type != .maintenance {
        lines.append("总计 \(moneyText(record.total))")
    }
    return lines.joined(separator: "\n")
}

// MARK: - 微信分享（排除短信）

/// 是否装了微信：需 Info.plist 里 LSApplicationQueriesSchemes 声明 weixin，
/// 否则 canOpenURL 永远返回 false。
func isWeChatInstalled() -> Bool {
    guard let url = URL(string: "weixin://") else { return false }
    return UIApplication.shared.canOpenURL(url)
}

/// 微信分享弹窗：UIActivityViewController 封装，分享同一份文案，
/// 但把短信（信息）排除在外，分享框里根本不出现短信，不会再一点就进短信。
/// ShareLink 没法指定 excludedActivityTypes，所以不用它。
struct WeChatShareSheet: UIViewControllerRepresentable {
    let text: String
    /// 分享框关闭（选了应用或取消）时回调，调用方用来复位 sheet 状态
    var onDismiss: (() -> Void)? = nil

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        controller.excludedActivityTypes = [.message]
        controller.completionWithItemsHandler = { _, _, _, _ in
            onDismiss?()
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {
        // iPad 上分享框以气泡形式弹出，需要锚点，否则会闪退
        if let popover = uiViewController.popoverPresentationController, popover.sourceView == nil {
            popover.sourceView = uiViewController.view
            popover.sourceRect = CGRect(x: uiViewController.view.bounds.midX, y: uiViewController.view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
    }
}

/// 微信分享按钮：点之前先判断装没装微信，没装弹提示、不打开分享框；
/// 装了打开分享框（短信已排除）。按钮样式由调用方按原有样式传入。
struct WeChatShareButton<Label: View>: View {
    let text: String
    let label: Label
    @State private var showShareSheet = false
    @State private var showNoWeChatAlert = false

    init(text: String, @ViewBuilder label: () -> Label) {
        self.text = text
        self.label = label()
    }

    var body: some View {
        Button {
            if isWeChatInstalled() {
                showShareSheet = true
            } else {
                showNoWeChatAlert = true
            }
        } label: {
            label
        }
        .sheet(isPresented: $showShareSheet) {
            WeChatShareSheet(text: text) {
                showShareSheet = false
            }
        }
        .alert("请先安装微信再分享", isPresented: $showNoWeChatAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text("这台手机上没有安装微信，装好微信后再分享。")
        }
    }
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
                WeChatShareButton(text: text) {
                    Label("微信分享", systemImage: "square.and.arrow.up")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color.wechatGreen)
                        .cornerRadius(12)
                }
            }
            Text("点微信分享后，在分享框里选微信、再选联系人发过去（不会再跳到短信）。")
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

// MARK: - 收起键盘

/// 收起当前键盘。数字键盘（numberPad / decimalPad / phonePad）自带键盘上没有确定键，
/// 只能靠点空白处或键盘上方的“完成”按钮收起。
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

/// 点空白处收起键盘：给 keyWindow 挂一个只旁观、不拦截的点击识别器。
/// 之前两版的问题：onTapGesture / simultaneousGesture 挂在 Form、TabView 上会抢走
/// 按钮和列表行的点击——v1.1.5 添加改件点不动；v1.1.6 单指点不动，要两个手指一起点
/// 才行（多一个触点让手势识别失败，点击才漏到按钮上）。
/// cancelsTouchesInView = false 的识别器只看不拦，按钮、列表行照常响应。
final class KeyboardDismissTap: NSObject {
    static let shared = KeyboardDismissTap()
    private var recognizer: UITapGestureRecognizer?

    func install() {
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap({ $0.windows })
            .first(where: { $0.isKeyWindow }) else { return }
        if let recognizer = recognizer {
            // 已装过：确认还在当前 keyWindow 上，不在就挪过去
            if recognizer.view != window {
                recognizer.view?.removeGestureRecognizer(recognizer)
                window.addGestureRecognizer(recognizer)
            }
            return
        }
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        window.addGestureRecognizer(tap)
        recognizer = tap
    }

    @objc private func dismissKeyboard() {
        hideKeyboard()
    }
}

extension View {
    /// 点空白处收起键盘（不抢按钮点击，见 KeyboardDismissTap）。
    /// 装一次全 App 生效，各页面调它只是确保装上。
    func hideKeyboardOnTap() -> some View {
        self.onAppear {
            KeyboardDismissTap.shared.install()
        }
    }

    /// 在键盘上方加一排工具条，右端放“完成”按钮，数字键盘没有确定键时用它收起。
    func keyboardDoneButton() -> some View {
        self.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") {
                    hideKeyboard()
                }
            }
        }
    }
}
