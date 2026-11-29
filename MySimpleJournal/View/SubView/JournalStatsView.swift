//
//  JournalStatsView.swift
//  MySimpleJournal
//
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
                        "集計データがありません",
                        systemImage: "chart.bar.xaxis",
                        description: Text("日記やログを追加すると、ここに統計が表示されます。")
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
        .navigationTitle("統計・サマリー")
    }

    // MARK: - 1. KPI サマリーカード
    private var kpiSummaryRow: some View {
        HStack(spacing: 12) {
            KPICard(
                title: "総記録数",
                value: "\(allItems.count)",
                unit: "件",
                systemImage: "tray.full.fill",
                color: .blue
            )

            KPICard(
                title: "今月の記録",
                value: "\(thisMonthCount)",
                unit: "件",
                systemImage: "calendar",
                color: .green
            )

            KPICard(
                title: "平均評価",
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
                Text("月別の記録推移")
                    .font(.headline)
                Spacer()
                Picker("期間", selection: $monthsToShow) {
                    Text("6ヶ月").tag(6)
                    Text("12ヶ月").tag(12)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 140)
            }

            Chart(monthlyChartData) { entry in
                BarMark(
                    x: .value("月", entry.month, unit: .month),
                    y: .value("件数", entry.count)
                )
                .foregroundStyle(by: .value("タイプ", entry.logType.displayName))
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
            Text("LogType 別の内訳")
                .font(.headline)

            HStack(spacing: 20) {
                Chart(typeBreakdownData) { item in
                    SectorMark(
                        angle: .value("件数", item.count),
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
                            Text(item.logType.displayName)
                                .font(.subheadline)
                            Spacer()
                            Text("\(item.count)件")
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
                Text("全体のステータス内訳")
                    .font(.subheadline.bold())
                    .foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    ForEach(StatusType.allCases) { st in
                        let count = allItems.filter { $0.status == st }.count
                        VStack {
                            Text("\(count)")
                                .font(.title3.bold())
                            Text(st.displayName)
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
            Text("カテゴリ別ハイライト")
                .font(.headline)

            // Feedback ステータス内訳
            let feedbacks = allItems.filter { $0.logType == .feedback }
            if !feedbacks.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("感想・レビューのステータス")
                        .font(.subheadline.bold())
                        .foregroundStyle(.secondary)

                    HStack(spacing: 12) {
                        ForEach(StatusType.allCases) { st in
                            let count = feedbacks.filter { $0.status == st }.count
                            VStack {
                                Text("\(count)")
                                    .font(.title3.bold())
                                Text(st.displayName)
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
                    Text("アクティビティ種別")
                        .font(.subheadline.bold())
                        .foregroundStyle(.secondary)

                    ForEach(ActivityType.allCases) { act in
                        let count = activities.filter { $0.activityType == act }.count
                        if count > 0 {
                            HStack {
                                Text(act.displayName)
                                    .font(.subheadline)
                                Spacer()
                                Text("\(count)回")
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
