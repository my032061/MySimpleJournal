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

    let item: JournalModel
    @State private var isShowingEditSheet = false
    @State private var isShowingDeleteAlert = false
    // JournalDetailView に状態変数を1つ追加
    @State private var isCopied = false
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // ヘッダー（共通）
                HStack {
                    Label(item.logType.displayName, systemImage: item.logType.systemImage)
                        .font(.subheadline.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.accentColor.opacity(0.15))
                        .clipShape(Capsule())
                    
                    // 全タイプ共通のステータス表示
                    Text(item.status.displayName)
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(statusColor(for: item.status).opacity(0.15))
                        .foregroundStyle(statusColor(for: item.status))
                        .clipShape(Capsule())

                    Spacer()

                    Text(item.timestamp.formatted(date: .long, time: .shortened))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                // LogType 別の専用メタ情報カード
                switch item.logType {
                case .idea:
                    EmptyView()

                case .feedback:
                    feedbackDetailCard

                case .activities:
                    activitiesDetailCard
                }

                Divider()

                // Markdown メモ本文（RichMarkdownViewer を利用）
                VStack(alignment: .leading, spacing: 8) {
                    Text("メモ")
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    if item.memo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("メモはありません")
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
        // JournalDetailView の .toolbar 内にコピーボタンを追加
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
                        isCopied ? "コピー完了" : "コピー",
                        systemImage: isCopied ? "checkmark" : "doc.on.doc"
                    )
                }
                .help("レコードの内容をクリップボードにコピー")
            }

            ToolbarItem(placement: .primaryAction) {
                Button {
                    isShowingEditSheet = true
                } label: {
                    Label("編集", systemImage: "pencil")
                }
            }

            ToolbarItem(placement: .destructiveAction) {
                Button(role: .destructive) {
                    isShowingDeleteAlert = true
                } label: {
                    Label("削除", systemImage: "trash")
                }
            }
        }
        .sheet(isPresented: $isShowingEditSheet) {
            JournalEditorView(itemToEdit: item)
        }
        .alert("記録を削除しますか？", isPresented: $isShowingDeleteAlert) {
            Button("削除", role: .destructive) {
                modelContext.delete(item)
                try? modelContext.save()
                dismiss()
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("この操作は取り消せません。")
        }
    }

    // MARK: - Feedback 専用表示
    private var feedbackDetailCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(item.title.isEmpty ? "無題" : item.title)
                .font(.title2.bold())

            HStack(spacing: 16) {
                Label(item.mediaType.displayName, systemImage: "tag")
                if !item.author.isEmpty {
                    Label(item.author, systemImage: "person")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            HStack {
                // 星評価
                HStack(spacing: 2) {
                    ForEach(1...5, id: \.self) { star in
                        Image(systemName: star <= item.starRate ? "star.fill" : "star")
                            .foregroundStyle(star <= item.starRate ? .orange : .gray.opacity(0.4))
                    }
                }

                Spacer()

                Text(item.status.displayName)
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.secondary.opacity(0.15))
                    .clipShape(Capsule())
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Activities 専用表示
    private var activitiesDetailCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("種別")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(item.activityType.displayName)
                    .bold()
            }

            Divider()

            HStack {
                Text("場所")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(item.location.isEmpty ? "未設定" : item.location)
                    .bold()
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private func statusColor(for status: StatusType) -> Color {
        switch status {
        case .open: return .secondary
        case .doing: return .blue
        case .done: return .green
        }
    }
}
