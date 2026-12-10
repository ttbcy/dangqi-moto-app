import SwiftUI

/// 改装清单详情：改件逐行 + 汇总 + 一键分享（复制文字 / 微信分享）
struct PartsListView: View {
    let record: ServiceRecord
    /// 客户信息（用于分享文案）；不传时文案不含客户信息
    var customer: Customer? = nil

    /// 分享用的纯文本清单（有客户信息时带客户名、车型、车牌）
    private var shareText: String {
        if let customer = customer {
            return serviceRecordShareText(customer: customer, record: record)
        }
        var lines: [String] = []
        lines.append("荡骑机车工作室 · 改装清单")
        lines.append("日期：\(dateText(record.date))")
        lines.append("----------------")
        for part in record.parts {
            var line = "\(part.name) · \(part.brand) ×\(part.quantity)  \(moneyText(part.subtotal))"
            if part.laborFee > 0 {
                line += "（工时 \(moneyText(part.laborFee))）"
            }
            lines.append(line)
        }
        lines.append("----------------")
        lines.append("共 \(record.parts.count) 个改件，改件合计 \(moneyText(record.partsTotal))")
        lines.append("工时合计 \(moneyText(record.partsLaborTotal + record.laborFee))")
        lines.append("总计 \(moneyText(record.total))")
        return lines.joined(separator: "\n")
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // 头部
                GarageCard {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("改装清单")
                                .font(.system(size: 22, weight: .heavy))
                                .foregroundColor(.white)
                            Spacer()
                            Text("共 \(record.parts.count) 个改件")
                                .font(.system(size: 14))
                                .foregroundColor(Color.mutedText)
                        }
                        Text(dateText(record.date))
                            .font(.system(size: 14))
                            .foregroundColor(Color.mutedText)
                    }
                }

                // 改件行
                VStack(spacing: 10) {
                    ForEach(record.parts) { part in
                        GarageCard {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(part.name)
                                        .font(.system(size: 17, weight: .bold))
                                        .foregroundColor(.white)
                                    Text("品牌：\(part.brand.isEmpty ? "未填写" : part.brand)")
                                        .font(.system(size: 14))
                                        .foregroundColor(Color.mutedText)
                                    if part.laborFee > 0 {
                                        Text("工时费 \(moneyText(part.laborFee))")
                                            .font(.system(size: 13))
                                            .foregroundColor(Color.mutedText)
                                    }
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 4) {
                                    Text("×\(part.quantity)  \(moneyText(part.unitPrice))")
                                        .font(.system(size: 14))
                                        .foregroundColor(Color.mutedText)
                                    Text("小计 \(moneyText(part.subtotal))")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(Color.racingOrange)
                                    if part.laborFee > 0 {
                                        Text("含工时 \(moneyText(part.partTotal))")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundColor(Color.racingOrange)
                                    }
                                }
                            }
                        }
                    }
                }

                // 汇总
                GarageCard {
                    VStack(spacing: 10) {
                        SummaryRow(label: "共 \(record.parts.count) 个改件", value: "改件合计 \(moneyText(record.partsTotal))")
                        SummaryRow(label: "工时合计", value: moneyText(record.partsLaborTotal + record.laborFee))
                        Divider().background(Color.white.opacity(0.12))
                        HStack {
                            Text("总计")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)
                            Spacer()
                            Text(moneyText(record.total))
                                .font(.system(size: 24, weight: .heavy))
                                .foregroundColor(Color.racingOrange)
                        }
                    }
                }

                ShareButtonsView(text: shareText, customer: customer, record: record)
            }
            .padding(16)
        }
        .background(Color.garageBackground)
        .navigationTitle("改装清单")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct SummaryRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 15))
                .foregroundColor(Color.mutedText)
            Spacer()
            Text(value)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)
        }
    }
}
