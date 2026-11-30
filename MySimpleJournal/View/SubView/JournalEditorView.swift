//
//  JournalEditorView.swift
//  MySimpleJournal
//
//  Created by Masahiro Yamashita on 2026/11/29.
//

import SwiftUI
import SwiftData

enum EditorPaneMode: String, CaseIterable {
    case edit = "編集"
    case preview = "プレビュー"
}

struct JournalEditorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    /// nil の場合は「新規追加」、値がある場合は「編集」モード
    let itemToEdit: JournalModel?

    // 共通フィールド
    @State private var timestamp: Date
    @State private var logType: LogType
    @State private var status: StatusType
    @State private var title: String
    @State private var memo: String
    @State private var selectedRange = NSRange(location: 0, length: 0)
    @State private var editorMode: EditorPaneMode = .edit

    // feedback フィールド
    @State private var mediaType: MediaType
    @State private var author: String
    @State private var starRate: Int

    // activities フィールド
    @State private var activityType: ActivityType
    @State private var location: String

    @State private var isShowingDeleteAlert = false

    /// 新規追加用イニシャライザ
    init(targetDate: Date = Date()) {
        self.itemToEdit = nil
        _timestamp = State(initialValue: targetDate)
        _logType = State(initialValue: .idea)
        _status = State(initialValue: .open)
        _title = State(initialValue: "")
        _memo = State(initialValue: "")
        _mediaType = State(initialValue: .book)
        _author = State(initialValue: "")
        _starRate = State(initialValue: 3)
        _activityType = State(initialValue: .walking)
        _location = State(initialValue: "")
    }

    /// 編集用イニシャライザ
    init(itemToEdit: JournalModel) {
        self.itemToEdit = itemToEdit
        _timestamp = State(initialValue: itemToEdit.timestamp)
        _logType = State(initialValue: itemToEdit.logType)
        _status = State(initialValue: itemToEdit.status)
        _title = State(initialValue: itemToEdit.title)
        _memo = State(initialValue: itemToEdit.memo)
        _mediaType = State(initialValue: itemToEdit.mediaType)
        _author = State(initialValue: itemToEdit.author)
        _starRate = State(initialValue: itemToEdit.starRate)
        _activityType = State(initialValue: itemToEdit.activityType)
        _location = State(initialValue: itemToEdit.location)
    }

    var body: some View {
        NavigationStack {
            Group {
                #if os(macOS)
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        editorSections
                    }
                    .padding(20)
                }
                #else
                Form {
                    editorSections
                }
                .formStyle(.grouped)
                #endif
            }
            .navigationTitle(itemToEdit == nil ? "新規記録" : "記録を編集")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        save()
                    }
                }
            }
            .alert("この記録を削除しますか？", isPresented: $isShowingDeleteAlert) {
                Button("削除", role: .destructive) {
                    deleteItem()
                }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("削除すると iCloud からも消去されます。")
            }
        }
        #if os(macOS)
        .frame(
            minWidth: 620,
            idealWidth: 760,
            maxWidth: .infinity,
            minHeight: 550,
            idealHeight: 700,
            maxHeight: .infinity
        )
        #endif
    }

    @ViewBuilder
    private var editorSections: some View {
        // 1. 基本情報（全タイプ共通：記録タイプ・タイトル・日時・ステータス）
        Section("基本情報") {
            Picker("記録タイプ", selection: $logType) {
                ForEach(LogType.allCases) { type in
                    Label(type.displayName, systemImage: type.systemImage).tag(type)
                }
            }
            .pickerStyle(.segmented)

            TextField("タイトル（未入力時は自動設定）", text: $title)

            DatePicker("日時", selection: $timestamp)

            Picker("ステータス", selection: $status) {
                ForEach(StatusType.allCases) { st in
                    Text(st.displayName).tag(st)
                }
            }
        }

        // 2. LogType ごとの専用入力フィールド
        switch logType {
        case .idea:
            EmptyView()

        case .feedback:
            Section("作品・レビュー情報") {
                Picker("メディア", selection: $mediaType) {
                    ForEach(MediaType.allCases) { type in
                        Text(type.displayName).tag(type)
                    }
                }

                TextField("著者・監督・制作", text: $author)

                HStack {
                    Text("評価")
                    Spacer()
                    ForEach(1...5, id: \.self) { rate in
                        Button {
                            starRate = rate
                        } label: {
                            Image(systemName: rate <= starRate ? "star.fill" : "star")
                                .foregroundStyle(rate <= starRate ? .orange : .gray)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

        case .activities:
            Section("アクティビティ詳細") {
                Picker("種別", selection: $activityType) {
                    ForEach(ActivityType.allCases) { act in
                        Text(act.displayName).tag(act)
                    }
                }

                TextField("場所", text: $location)
            }
        }

        // 3. Markdown メモエディタ（編集 / プレビュー切り替えタブ付き）
        Section {
            VStack(spacing: 0) {
                HStack {
                    Picker("表示モード", selection: $editorMode) {
                        ForEach(EditorPaneMode.allCases, id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 180)

                    Spacer()
                }
                .padding(8)

                if editorMode == .edit {
                    Divider()
                    MarkdownToolbar(text: $memo, selectedRange: $selectedRange)
                }

                Divider()

                if editorMode == .edit {
                    CustomTextEditor(text: $memo, selectedRange: $selectedRange)
                        .frame(minHeight: 240)
                        .padding(6)
                } else {
                    Group {
                        if memo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text("プレビューする内容がありません")
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, minHeight: 240, alignment: .center)
                        } else {
                            RichMarkdownViewer(markdownContent: memo)
                                .frame(minHeight: 240)
                        }
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(colorScheme == .dark ? Color(white: 0.18) : Color(white: 0.98))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
            )
        } header: {
            Text("メモ (Markdown対応)")
        }

        // 4. 編集モード時のみ削除ボタンを表示
        if itemToEdit != nil {
            Section {
                Button(role: .destructive) {
                    isShowingDeleteAlert = true
                } label: {
                    HStack {
                        Spacer()
                        Text("この記録を削除")
                        Spacer()
                    }
                }
            }
        }
    }

    private func save() {
        if let target = itemToEdit {
            target.timestamp = timestamp
            target.logType = logType
            target.status = status
            target.title = title
            target.memo = memo
            target.mediaType = mediaType
            target.author = author
            target.starRate = starRate
            target.activityType = activityType
            target.location = location
        } else {
            let newItem = JournalModel(
                timestamp: timestamp,
                logType: logType,
                memo: memo,
                mediaType: mediaType,
                title: title,
                author: author,
                starRate: starRate,
                status: status,
                activityType: activityType,
                location: location
            )
            modelContext.insert(newItem)
        }

        try? modelContext.save()
        dismiss()
    }

    private func deleteItem() {
        if let target = itemToEdit {
            modelContext.delete(target)
            try? modelContext.save()
        }
        dismiss()
    }
}
