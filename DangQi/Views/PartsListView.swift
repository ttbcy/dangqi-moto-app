import SwiftUI

/// 改装清单详情：改件逐行 + 汇总 + 导出/分享
struct PartsListView: View {
    let record: ServiceRecord

    /// 分享用的纯文本清单
    private var shareText: String {
        var lines: [String] = []
        lines.append("荡骑机车工作室 · 改装清单")
        lines.append("日期：\(dateText(record.date))")
        lines.append("----------------")
        for part in record.parts {
            lines.append("\(part.name) · \(part.brand) ×\(part.quantity)  \(moneyText(part.subtotal))")
        }
        lines.append("----------------")
        lines.append("共 \(record.parts.count) 个改件，改件合计 \(moneyText(record.partsTotal))")
        lines.append("工时费 \(moneyText(record.laborFee))")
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
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 4) {
                                    Text("×\(part.quantity)  \(moneyText(part.unitPrice))")
                                        .font(.system(size: 14))
                                        .foregroundColor(Color.mutedText)
                                    Text("小计 \(moneyText(part.subtotal))")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(Color.racingOrange)
                                }
                            }
                        }
                    }
                }

                // 汇总
                GarageCard {
                    VStack(spacing: 10) {
                        SummaryRow(label: "共 \(record.parts.count) 个改件", value: "改件合计 \(moneyText(record.partsTotal))")
                        SummaryRow(label: "工时费", value: moneyText(record.laborFee))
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

                ShareLink(item: shareText) {
                    Label("导出 / 分享清单", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(OrangeButtonStyle())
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
