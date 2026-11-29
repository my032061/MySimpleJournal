//
//  JournalPasteParser.swift
//  MySimpleJournal
//
//  Created by Masahiro Yamashita on 2026/11/30.
//


import Foundation

enum JournalPasteParser {
    /// クリップボードのテキストから JournalModel を生成する
    static func createModel(from rawText: String, targetDate: Date = Date()) -> JournalModel {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        let lines = trimmed.components(separatedBy: .newlines)

        // アプリのコピーフォーマット（1行目が "# " で始まり、メタデータ行を含む）か判定
        guard let firstLine = lines.first, firstLine.hasPrefix("# "),
              lines.contains(where: { $0.hasPrefix("- **タイプ**: ") }) else {
            // 通常のテキストや外部からのコピーは「アイデア」のメモとして取り込む
            return JournalModel(
                timestamp: targetDate,
                logType: .idea,
                memo: trimmed
            )
        }

        let extractedTitle = String(firstLine.dropFirst(2)).trimmingCharacters(in: .whitespaces)
        var logType: LogType = .idea
        var mediaType: MediaType = .book
        var author = ""
        var starRate = 3
        var status: StatusType = .open
        var activityType: ActivityType = .walking
        var location = ""
        var bodyStartIndex = lines.count

        // メタデータ行（"- **キー**: 値"）を解析
        for (index, line) in lines.dropFirst().enumerated() {
            let actualIndex = index + 1
            if line.hasPrefix("- **タイプ**: ") {
                let val = extractValue(from: line)
                logType = LogType.allCases.first { $0.displayName == val } ?? .idea
            } else if line.hasPrefix("- **メディア**: ") {
                let val = extractValue(from: line)
                mediaType = MediaType.allCases.first { $0.displayName == val } ?? .book
            } else if line.hasPrefix("- **著者・制作**: ") {
                author = extractValue(from: line)
            } else if line.hasPrefix("- **評価**: ") {
                // "★★★☆☆ (3/5)" から数値を抽出
                if let match = line.range(of: #"\((\d)/5\)"#, options: .regularExpression),
                   let rate = Int(line[match].dropFirst().prefix(1)) {
                    starRate = min(max(1, rate), 5)
                }
            } else if line.hasPrefix("- **ステータス**: ") {
                let val = extractValue(from: line)
                status = StatusType.allCases.first { $0.displayName == val } ?? .open
            } else if line.hasPrefix("- **種別**: ") {
                let val = extractValue(from: line)
                activityType = ActivityType.allCases.first { $0.displayName == val } ?? .walking
            } else if line.hasPrefix("- **場所**: ") {
                location = extractValue(from: line)
            } else if line.hasPrefix("- **日時**: ") {
                // 日時はペースト先の日付（targetDate）を優先するためスキップ
                continue
            } else {
                // メタデータ行が終わった位置から先をメモ本文とする
                bodyStartIndex = actualIndex
                break
            }
        }

        let memoLines = lines.dropFirst(bodyStartIndex)
        let memo = memoLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)

        return JournalModel(
            timestamp: targetDate,
            logType: logType,
            memo: memo,
            mediaType: mediaType,
            title: logType == .feedback ? extractedTitle : "",
            author: author,
            starRate: starRate,
            status: status,
            activityType: activityType,
            location: location
        )
    }

    private static func extractValue(from line: String) -> String {
        guard let range = line.range(of: "**: ") else { return "" }
        return String(line[range.upperBound...]).trimmingCharacters(in: .whitespaces)
    }
}