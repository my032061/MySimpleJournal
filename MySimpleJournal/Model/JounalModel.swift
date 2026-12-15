//
//  JounalModel.swift
//  MySimpleJournal
//
//  Created by Masahiro Yamashita on 2026/11/29.
//


import Foundation
import SwiftData
import SwiftUI

// MARK: - Enums
enum LogType: String, CaseIterable, Codable, Identifiable {
    case idea
    case feedback
    case activities

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .idea: return "idea"
        case .feedback: return "feedback" //"感想・レビュー"
        case .activities: return "activities"// "アクティビティ"
        }
    }

    var localizedTitle: LocalizedStringResource {
        switch self {
        case .idea: return "idea"
        case .feedback: return "feedback" //"感想・レビュー"
        case .activities: return "activities"// "アクティビティ"
        }
    }

    var systemImage: String {
        switch self {
        case .idea: return "lightbulb.fill"
        case .feedback: return "star.bubble.fill"
        case .activities: return "accessibility"
        }
    }
}

enum MediaType: String, CaseIterable, Codable, Identifiable {
    case book
    case manga
    case movie_theatre
    case movie_streaming
    case series
    case video
    case music
    case podcast

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .book: return "Book"//"本"
        case .manga: return "Manga"//"マンガ"
        case .movie_theatre: return "Movie theatre"//"映画 映画館"
        case .movie_streaming: return "Movie streaming" //"映画配信"
        case .series: return "Series"//"ドラマ・シリーズ"
        case .video: return "Video" //"動画"
        case .music: return "Music"
        case .podcast: return "Podcast"
        }
    }
    
    var localizedTitle: LocalizedStringResource {
        switch self {
        case .book: return "Book"//"本"
        case .manga: return "Manga"//"マンガ"
        case .movie_theatre: return "Movie theatre"//"映画 映画館"
        case .movie_streaming: return "Movie streaming" //"映画配信"
        case .series: return "Series"//"ドラマ・シリーズ"
        case .video: return "Video" //"動画"
        case .music: return "Music"
        case .podcast: return "Podcast"
        }
    }

}

enum ActivityType: String, CaseIterable, Codable, Identifiable {
    case walking
    case exercise
    case goingout
    case shopping
    case create
    case work
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .walking: return "Walking" //"ウォーキング"
        case .exercise: return "Exercise" // "運動"
        case .goingout: return "Going out" // "外出"
        case .shopping: return "Shopping" //"買い物"
        case .create: return "Create" //"開発"
        case .work: return "Work" // "作業"
        case .other: return "Other" // "その他"
        }
    }
    
    var localizedTitle: LocalizedStringResource {
        switch self {
        case .walking: return "Walking" //"ウォーキング"
        case .exercise: return "Exercise" // "運動"
        case .goingout: return "Going out" // "外出"
        case .shopping: return "Shopping" //"買い物"
        case .create: return "Create" //"開発"
        case .work: return "Work" // "作業"
        case .other: return "Other" // "その他"
        }
    }

}

enum StatusType: String, CaseIterable, Codable, Identifiable {
    case open
    case doing
    case done

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .open: return "Open" //"未着手"
        case .doing: return "Doing" //"進行中"
        case .done: return "Done" //"完了"
        }
    }
    
    var localizedTitle: LocalizedStringResource {
        switch self {
        case .open: return "Open" //"未着手"
        case .doing: return "Doing" //"進行中"
        case .done: return "Done" //"完了"
        }
    }
    
    var dispColor: Color {
        switch self {
        case .open: return .purple
        case .doing: return .cyan
        case .done: return .green
        }

    }
}

// MARK: - SwiftData + CloudKit Model
@Model
final class JournalModel {
    // CloudKit要件: すべてのプロパティにデフォルト値を設定（@Attribute(.unique)は使わない）
    var id: UUID = UUID()
    var timestamp: Date = Date()
    var logTypeRaw: String = LogType.idea.rawValue
    var title: String = ""
    var memo: String = ""
    var statusRaw: String = StatusType.open.rawValue

    // feedback プロパティ
    var mediaTypeRaw: String = MediaType.book.rawValue
    var author: String = ""
    var starRate: Int = 3

    // activities プロパティ
    var activityTypeRaw: String = ActivityType.walking.rawValue
    var location: String = ""

    // MARK: - Type-Safe Computed Properties
    var logType: LogType {
        get { LogType(rawValue: logTypeRaw) ?? .idea }
        set { logTypeRaw = newValue.rawValue }
    }

    var mediaType: MediaType {
        get { MediaType(rawValue: mediaTypeRaw) ?? .book }
        set { mediaTypeRaw = newValue.rawValue }
    }

    var activityType: ActivityType {
        get { ActivityType(rawValue: activityTypeRaw) ?? .walking }
        set { activityTypeRaw = newValue.rawValue }
    }

    var status: StatusType {
        get { StatusType(rawValue: statusRaw) ?? .open }
        set { statusRaw = newValue.rawValue }
    }

    /// 一覧・見出し用の自動タイトル
    var displayTitle: String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTitle.isEmpty {
            return trimmedTitle
        }
        switch logType {
        case .idea:
            let firstLine = memo.components(separatedBy: .newlines).first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) ?? "無題のアイデア"
            return firstLine.replacingOccurrences(of: "^#{1,6}\\s+", with: "", options: .regularExpression)
        case .feedback:
            return "無題のレビュー (\(mediaType.displayName))"
        case .activities:
            return location.isEmpty ? activityType.displayName : "\(activityType.displayName) @ \(location)"
        }
    }

/// クリップボードコピー用の整形済みMarkdownテキスト
    var formattedTextForCopy: String {
        var lines: [String] = []
        let dateStr = timestamp.formatted(
            Date.FormatStyle()
                .month(.wide)
                .day()
                .year()
                .hour(.twoDigits(amPM: .omitted)) // 24時間表記（AM/PMなし）
                .minute(.twoDigits)
                .locale(Locale(identifier: "en_US"))
        )
        //.formatted(date: .long, time: .shortened)

        lines.append("# \(displayTitle)")
        lines.append("- **日時**: \(dateStr)")
        lines.append("- **タイプ**: \(logType.displayName)")
        lines.append("- **ステータス**: \(status.displayName)") //ステータス

        switch logType {
        case .idea:
            break

        case .feedback:
            lines.append("- **メディア**: \(mediaType.displayName)") //メディア
            if !author.isEmpty {
                lines.append("- **著者・制作**: \(author)") //著者・制作
            }
            let stars = String(repeating: "★", count: starRate) + String(repeating: "☆", count: max(0, 5 - starRate))
            lines.append("- **評価**: \(stars) (\(starRate)/5)") //評価

        case .activities:
            lines.append("- **種別**: \(activityType.displayName)") //種別
            if !location.isEmpty {
                lines.append("- **場所**: \(location)") //場所
            }
        }

        if !memo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("")
            lines.append(memo)
        }

        return lines.joined(separator: "\n")
    }

    
    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        logType: LogType = .idea,
        memo: String = "",
        mediaType: MediaType = .book,
        title: String = "",
        author: String = "",
        starRate: Int = 3,
        status: StatusType = .open,
        activityType: ActivityType = .walking,
        location: String = ""
    ) {
        self.id = id
        self.timestamp = timestamp
        self.logTypeRaw = logType.rawValue
        self.memo = memo
        self.mediaTypeRaw = mediaType.rawValue
        self.title = title
        self.author = author
        self.starRate = starRate
        self.statusRaw = status.rawValue
        self.activityTypeRaw = activityType.rawValue
        self.location = location
    }
}
