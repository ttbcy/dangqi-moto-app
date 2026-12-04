import SwiftData
import SwiftUI

/// 数据统计：本月台次 / 收入 / 待提醒，月度柱状图，常见项目排行
struct StatsView: View {
    @Query private var customers: [Customer]

    private var allRecords: [ServiceRecord] {
        customers.flatMap { $0.records }
    }

    private var thisMonthRecords: [ServiceRecord] {
        let calendar = Calendar.current
        return allRecords.filter { calendar.isDate($0.date, equalTo: Date(), toGranularity: .month) }
    }

    private var thisMonthRevenue: Double {
        thisMonthRecords.reduce(0) { $0 + $1.total }
    }

    private var dueCount: Int {
        customers.filter { $0.isDue }.count
    }

    /// 近 6 个月的台次
    private var monthlyCounts: [(label: String, count: Int)] {
        let calendar = Calendar.current
        let now = Date()
        var result: [(String, Int)] = []
        for offset in (0..<6).reversed() {
            guard let month = calendar.date(byAdding: .month, value: -offset, to: now) else { continue }
            let count = allRecords.filter { calendar.isDate($0.date, equalTo: month, toGranularity: .month) }.count
            let label = "\(calendar.component(.month, from: month))月"
            result.append((label, count))
        }
        return result
    }

    /// 常见项目排行
    private var projectRanking: [(name: String, count: Int)] {
        var counts: [String: Int] = [:]
        for record in allRecords {
            for item in record.items {
                counts[item, default: 0] += 1
            }
        }
        return counts.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // 概览卡片
                    HStack(spacing: 12) {
                        StatCard(value: "\(thisMonthRecords.count)", label: "本月保养台次")
                        StatCard(value: moneyText(thisMonthRevenue), label: "本月收入")
                        StatCard(value: "\(dueCount)", label: "待提醒人数")
                    }

                    // 月度柱状图
                    GarageCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("每月服务台次")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(.white)
                            let maxCount = max(1, monthlyCounts.map { $0.count }.max() ?? 1)
                            HStack(alignment: .bottom, spacing: 12) {
                                ForEach(monthlyCounts, id: \.label) { entry in
                                    VStack(spacing: 6) {
                                        Text("\(entry.count)")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundColor(.white)
                                        Rectangle()
                                            .fill(Color.racingOrange)
                                            .frame(height: CGFloat(entry.count) / CGFloat(maxCount) * 120 + (entry.count > 0 ? 8 : 0))
                                            .cornerRadius(4)
                                        Text(entry.label)
                                            .font(.system(size: 12))
                                            .foregroundColor(Color.mutedText)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                            }
                            .frame(height: 170)
                        }
                    }

                    // 常见项目排行
                    GarageCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("常见项目排行")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(.white)
                            if projectRanking.isEmpty {
                                Text("暂无数据")
                                    .font(.system(size: 14))
                                    .foregroundColor(Color.mutedText)
                            } else {
                                let maxCount = max(1, projectRanking.first?.count ?? 1)
                                ForEach(Array(projectRanking.prefix(8).enumerated()), id: \.element.name) { index, entry in
                                    HStack(spacing: 10) {
                                        Text("\(index + 1)")
                                            .font(.system(size: 14, weight: .heavy))
                                            .foregroundColor(index < 3 ? Color.racingOrange : Color.mutedText)
                                            .frame(width: 18)
                                        Text(entry.name)
                                            .font(.system(size: 15))
                                            .foregroundColor(.white)
                                            .frame(width: 84, alignment: .leading)
                                        GeometryReader { geo in
                                            Rectangle()
                                                .fill(Color.racingOrange.opacity(0.85))
                                                .frame(width: geo.size.width * CGFloat(entry.count) / CGFloat(maxCount))
                                                .cornerRadius(4)
                                        }
                                        .frame(height: 12)
                                        Text("\(entry.count) 次")
                                            .font(.system(size: 13))
                                            .foregroundColor(Color.mutedText)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(Color.garageBackground)
            .navigationTitle("数据统计")
        }
    }
}

private struct StatCard: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.system(size: 20, weight: .heavy))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(size: 12))
                .foregroundColor(Color.mutedText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(Color.cardBackground)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.cardBorder, lineWidth: 1)
        )
    }
}
