//
//  JournalDetailView.swift
//  MySimpleJournal
//
//  Created by Masahiro Yamashita on 2026/11/29.
//
import SwiftUI
import SwiftData

struct JournalDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openWindow) private var openWindow

    let item: JournalModel
    @State private var isShowingEditSheet = false
    @State private var isShowingDeleteAlert = false
    @State private var isCopied = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 1. ヘッダー（共通：タイプ・ステータス・日時）
                HStack(spacing: 8) {
                    Label(item.logType.localizedTitle, systemImage: item.logType.systemImage)
                        .font(.subheadline.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.accentColor.opacity(0.15))
                        .clipShape(Capsule())

                    Text(item.status.localizedTitle)
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(item.status.dispColor.opacity(0.15))
                        .foregroundStyle(item.status.dispColor)
                        .clipShape(Capsule())

                    Spacer()

                    Text(item.timestamp.formatted(date: .long, time: .shortened))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                // 2. 共通タイトル
                Text(item.displayTitle)
                    .font(.title2.bold())

                // 3. LogType 別の専用メタ情報カード
                switch item.logType {
                case .idea:
                    EmptyView()

                case .feedback:
                    feedbackDetailCard

                case .activities:
                    activitiesDetailCard
                }

                Divider()

                // 4. Markdown メモ本文
                VStack(alignment: .leading, spacing: 8) {
                    Text("memo")
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    if item.memo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("There are no memo.") //メモはありません
                            .foregroundStyle(.tertiary)
                            .padding(.vertical, 8)
                    } else {
                        RichMarkdownViewer(markdownContent: item.memo)
                    }
                }
            }
            .padding()
        }
        .navigationTitle(item.displayTitle)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    ClipboardHelper.copy(item.formattedTextForCopy)
                    withAnimation {
                        isCopied = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        withAnimation {
                            isCopied = false
                        }
                    }
                } label: {
                    Label(
                        isCopied ? "Copy complete" : "copy",
                        systemImage: isCopied ? "checkmark" : "doc.on.doc"
                    )
                }
                .help("Copy the record to the clipboard") //レコードの内容をクリップボードにコピー
            }

            ToolbarItem(placement: .primaryAction) {
                Button {
                    // 編集ボタンのアクション内
                    #if os(macOS)
                    openWindow(id: "journal-editor", value: EditorWindowPayload.edit(itemID: item.persistentModelID))
                    #else
                    if UIDevice.current.userInterfaceIdiom == .pad {
                        openWindow(id: "journal-editor", value: EditorWindowPayload.edit(itemID: item.persistentModelID))
                    } else {
                        isShowingEditSheet = true
                    }
                    #endif
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
            }

            ToolbarItem(placement: .destructiveAction) {
                Button(role: .destructive) {
                    isShowingDeleteAlert = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
        .sheet(isPresented: $isShowingEditSheet) {
            JournalEditorView(itemToEdit: item)
        }
        .alert("Do you want to delete the record?", isPresented: $isShowingDeleteAlert) { //記録を削除しますか？
            Button("delete", role: .destructive) {
                modelContext.delete(item)
                try? modelContext.save()
                dismiss()
            }
            Button("cancel", role: .cancel) {}
        } message: {
            Text("This action cannot be undone.") //この操作は取り消せません。
        }
    }

    // MARK: - Feedback 専用表示（メディア・著者・評価のみ）
    private var feedbackDetailCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 16) {
                Label(item.mediaType.localizedTitle, systemImage: "tag")
                if !item.author.isEmpty {
                    Label(item.author, systemImage: "person")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            HStack(spacing: 2) {
                ForEach(1...5, id: \.self) { star in
                    Image(systemName: star <= item.starRate ? "star.fill" : "star")
                        .foregroundStyle(star <= item.starRate ? .orange : .gray.opacity(0.4))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Activities 専用表示
    private var activitiesDetailCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("activityType") //種別
                    .foregroundStyle(.secondary)
                Spacer()
                Text(item.activityType.localizedTitle)
                    .bold()
            }

            Divider()

            HStack {
                Text("location")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(item.location.isEmpty ? "Not set" : item.location) //未設定
                    .bold()
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

}

