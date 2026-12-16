//
//  JournalStatsView.swift
//  MySimpleJournal
//　https://my032061.github.io/MySimpleJournal/
//  Created by Masahiro Yamashita on 2026/11/30.
//


import SwiftUI
import SwiftData
import Charts

// MARK: - 集計用データ構造
struct MonthlyLogCount: Identifiable {
    let id = UUID()
    let month: Date
    let logType: LogType
    let count: Int
}

struct TypeBreakdown: Identifiable {
    var id: String { logType.rawValue }
    let logType: LogType
    let count: Int
}

// MARK: - 統計・サマリー画面
struct JournalStatsView: View {
    @Query(sort: \JournalModel.timestamp, order: .reverse) private var allItems: [JournalModel]
    @State private var monthsToShow: Int = 6

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if allItems.isEmpty {
                    ContentUnavailableView(
                        "No aggregated data available.", //集計データがありません
                        systemImage: "chart.bar.xaxis",
                        description: Text("Once you add diary entries or logs, statistics will be displayed here.") //日記やログを追加すると、ここに統計が表示されます。
                    )
                    .padding(.top, 60)
                } else {
                    // 1. サマリーKPIカード（総件数・今月の件数・連続記録など）
                    kpiSummaryRow

                    // 2. 月ごとの記録件数（積み上げ棒グラフ）
                    monthlyBarChartCard

                    // 3. LogType 別の内訳（ドーナツチャート）
                    typeBreakdownCard

                    // 4. カテゴリ別の詳細インサイト
                    categoryInsightsCard
                }
            }
            .padding()
        }
        .navigationTitle("Statistics & Summary") //統計・サマリー
    }

    // MARK: - 1. KPI サマリーカード
    private var kpiSummaryRow: some View {
        HStack(spacing: 12) {
            KPICard(
                title: "Total number of records",//総記録数
                value: "\(allItems.count)",
                unit: "item",//件
                systemImage: "tray.full.fill",
                color: .blue
            )

            KPICard(
                title: "This month's records", //今月の記録
                value: "\(thisMonthCount)",
                unit: "item",
                systemImage: "calendar",
                color: .green
            )

            KPICard(
                title: "Average rating", //平均評価
                value: averageStarRatingText,
                unit: "★",
                systemImage: "star.fill",
                color: .orange
            )
        }
    }

    // MARK: - 2. 月別記録件数グラフ
    private var monthlyBarChartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Monthly trends") //月別の記録推移
                    .font(.headline)
                Spacer()
                Picker("term", selection: $monthsToShow) {
                    Text("6 months").tag(6)
                    Text("12 months").tag(12)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 140)
            }

            Chart(monthlyChartData) { entry in
                BarMark(
                    x: .value("month", entry.month, unit: .month),
                    y: .value("item", entry.count)
                )
                .foregroundStyle(by: .value("type", entry.logType.displayName))
                .cornerRadius(4)
            }
            .chartForegroundStyleScale([
                LogType.idea.displayName: Color.blue,
                LogType.feedback.displayName: Color.orange,
                LogType.activities.displayName: Color.green
            ])
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.month(.abbreviated))
                }
            }
            .frame(height: 220)
        }
        .padding()
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - 3. LogType 別内訳（ドーナツチャート）
    private var typeBreakdownCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Breakdown by LogType") //LogType 別の内訳
                .font(.headline)

            HStack(spacing: 20) {
                Chart(typeBreakdownData) { item in
                    SectorMark(
                        angle: .value("item", item.count),
                        innerRadius: .ratio(0.58),
                        angularInset: 2
                    )
                    .foregroundStyle(color(for: item.logType))
                    .cornerRadius(4)
                }
                .frame(width: 140, height: 140)

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(typeBreakdownData) { item in
                        HStack {
                            Circle()
                                .fill(color(for: item.logType))
                                .frame(width: 10, height: 10)
                            Text(item.logType.localizedTitle)
                                .font(.subheadline)
                            Spacer()
                            Text("\(item.count)item")
                                .font(.subheadline.bold())
                            Text("(\(percentage(for: item.count))%)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - 4. カテゴリ別の詳細インサイト
    private var categoryInsightsCard: some View {
        
        
        VStack(alignment: .leading, spacing: 12) {
            // 全記録のステータス内訳
            VStack(alignment: .leading, spacing: 6) {
                Text("Breakdown of overall status") //全体のステータス内訳
                    .font(.subheadline.bold())
                    .foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    ForEach(StatusType.allCases) { st in
                        let count = allItems.filter { $0.status == st }.count
                        VStack {
                            Text("\(count)")
                                .font(.title3.bold())
                            Text(st.localizedTitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color.secondary.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
            Text("Highlights by Category") //カテゴリ別ハイライト
                .font(.headline)

            // Feedback ステータス内訳
            let feedbacks = allItems.filter { $0.logType == .feedback }
            if !feedbacks.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Status of feedback/reviews") //感想・レビューのステータス
                        .font(.subheadline.bold())
                        .foregroundStyle(.secondary)

                    HStack(spacing: 12) {
                        ForEach(StatusType.allCases) { st in
                            let count = feedbacks.filter { $0.status == st }.count
                            VStack {
                                Text("\(count)")
                                    .font(.title3.bold())
                                Text(st.localizedTitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color.secondary.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            }

            // Activities 種別内訳
            let activities = allItems.filter { $0.logType == .activities }
            if !activities.isEmpty {
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    Text("Activity type") //アクティビティ種別
                        .font(.subheadline.bold())
                        .foregroundStyle(.secondary)

                    ForEach(ActivityType.allCases) { act in
                        let count = activities.filter { $0.activityType == act }.count
                        if count > 0 {
                            HStack {
                                Text(act.localizedTitle)
                                    .font(.subheadline)
                                Spacer()
                                Text("\(count)times") //回
                                    .font(.subheadline.bold())
                            }
                        }
                    }
                }
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - 集計ロジック
    private var thisMonthCount: Int {
        let calendar = Calendar.current
        let now = Date()
        return allItems.filter { calendar.isDate($0.timestamp, equalTo: now, toGranularity: .month) }.count
    }

    private var averageStarRatingText: String {
        let feedbacks = allItems.filter { $0.logType == .feedback }
        guard !feedbacks.isEmpty else { return "-" }
        let avg = Double(feedbacks.map(\.starRate).reduce(0, +)) / Double(feedbacks.count)
        return String(format: "%.1f", avg)
    }

    private var monthlyChartData: [MonthlyLogCount] {
        let calendar = Calendar.current
        let now = Date()
        guard let currentMonthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) else {
            return []
        }

        var result: [MonthlyLogCount] = []
        for offset in (0..<monthsToShow).reversed() {
            guard let targetMonth = calendar.date(byAdding: .month, value: -offset, to: currentMonthStart) else { continue }
            for type in LogType.allCases {
                let count = allItems.filter {
                    $0.logType == type && calendar.isDate($0.timestamp, equalTo: targetMonth, toGranularity: .month)
                }.count
                result.append(MonthlyLogCount(month: targetMonth, logType: type, count: count))
            }
        }
        return result
    }

    private var typeBreakdownData: [TypeBreakdown] {
        LogType.allCases.map { type in
            TypeBreakdown(
                logType: type,
                count: allItems.filter { $0.logType == type }.count
            )
        }
    }

    private func percentage(for count: Int) -> Int {
        guard !allItems.isEmpty else { return 0 }
        return Int((Double(count) / Double(allItems.count) * 100).rounded())
    }

    private func color(for type: LogType) -> Color {
        switch type {
        case .idea: return .blue
        case .feedback: return .orange
        case .activities: return .green
        }
    }
}

// MARK: - KPI カードコンポーネント
private struct KPICard: View {
    let title: String
    let value: String
    let unit: String
    let systemImage: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: systemImage)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.title2.bold())
                    .foregroundStyle(color)
                Text(unit)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
