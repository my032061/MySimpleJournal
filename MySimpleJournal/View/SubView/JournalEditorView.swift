//
//  JournalEditorView.swift
//  MySimpleJournal
//
//  Created by Masahiro Yamashita on 2026/11/29.
//
import SwiftUI
import SwiftData

enum EditorPaneMode: String, CaseIterable {
    case edit = "edit"//"編集"
    case preview = "preview"//"プレビュー"
}

enum EditorFocusField: Hashable {
    case title
    case author
    case location
    case memo
}

struct JournalEditorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.colorScheme) private var colorScheme

    /// nil の場合は「新規追加」、値がある場合は「編集」モード
    let itemToEdit: JournalModel?
    /// 2ペイン（編集＋プレビュー同時表示）に切り替える横幅のしきい値
    private let splitLayoutThreshold: CGFloat = 820
    // プロパティに追加
    @State private var containerWidth: CGFloat = 960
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

    // 音声入力・フォーカス管理
    @FocusState private var focusedField: EditorFocusField?
    @StateObject private var speechManager = SpeechRecognizerManager()
    @State private var dictationTarget: EditorFocusField = .memo
    @State private var dictationStartRange: NSRange?
    @State private var dictationBaseText: String = ""
    @State private var lastInsertedLength: Int = 0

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
        GeometryReader { proxy in
            let isSplitLayout = proxy.size.width >= splitLayoutThreshold
            
            NavigationStack {
                Group {
                    if usesWideScrollLayout {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 20) {
                                editorSections(isSplitLayout: isSplitLayout)
                            }
                            .padding(20)
                        }
                    } else {
                        Form {
                            editorSections(isSplitLayout: isSplitLayout)
                        }
                        .formStyle(.grouped)
                    }
                }
                .navigationTitle(itemToEdit == nil ? "New record" : "Edit record")//"新規記録" : "記録を編集"
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            closeEditor()
                        }
                    }
                    
                    // 上部ツールバーの音声入力ボタン（フォーカス中の項目へ自動入力）
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            let target = focusedField ?? .memo
                            toggleSpeechInput(for: target)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: speechManager.isRecording ? "stop.circle.fill" : "mic.fill")
                                #if os(macOS)
                                Text(speechManager.isRecording ? "Stop" : "Voice input")//"停止" : "音声入力"
                                #endif
                            }
                            .foregroundStyle(speechManager.isRecording ? .red : .accentColor)
                        }
                        .help(speechManager.isRecording ? "Stop voice input" : "Voice input for the focused item")//"音声入力を停止" : "フォーカス中の項目へ音声入力"
                    }
                    
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            save()
                        }
                    }
                }
                .onDisappear {
                    if speechManager.isRecording {
                        speechManager.stopRecording()
                    }
                }
                .alert("Voice input error", isPresented: Binding(//音声入力エラー"
                    get: { speechManager.errorMessage != nil },
                    set: { if !$0 { speechManager.errorMessage = nil } }
                                                                ))
                        {
                            Button("OK", role: .cancel) {}
                        } message: {
                            Text(speechManager.errorMessage ?? "")
                        }
                        .alert("Do you want to delete this record?", isPresented: $isShowingDeleteAlert) {//この記録を削除しますか？
                            Button("Delete", role: .destructive) {
                                deleteItem()
                            }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("Deleting it will also remove it from iCloud.")//削除すると iCloud からも消去されます。
                        }
            }
            .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.width
            } action: { newWidth in
                containerWidth = newWidth
            }
            #if os(macOS)
            .frame(
                minWidth: 640,
                idealWidth: 960,
                maxWidth: .infinity,
                minHeight: 550,
                idealHeight: 740,
                maxHeight: .infinity
            )
            #endif
        }
    }

    @ViewBuilder
    //private var editorSections: some View {
    private func editorSections(isSplitLayout: Bool) -> some View {
        // 1. 基本情報（全タイプ共通：記録タイプ・タイトル・日時・ステータス）
        Section("Basic information") {//基本情報
            Picker("LogType", selection: $logType) {
                ForEach(LogType.allCases) { type in
                    Label(type.displayName, systemImage: type.systemImage).tag(type)
                }
            }
            .pickerStyle(.segmented)

            VoiceTextField(
                placeholder: "Title (automatically set if left blank)", //タイトル（未入力時は自動設定）
                text: $title,
                field: .title,
                focusedField: $focusedField,
                isRecordingThisField: speechManager.isRecording && dictationTarget == .title,
                onMicTap: { toggleSpeechInput(for: .title) }
            )

            DatePicker("Date", selection: $timestamp)

            Picker("Status", selection: $status) {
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
            Section("Feedback") { //
                Picker("Media", selection: $mediaType) {
                    ForEach(MediaType.allCases) { type in
                        Text(type.displayName).tag(type)
                    }
                }

                VoiceTextField(
                    placeholder: "Author",//著者・監督・制作
                    text: $author,
                    field: .author,
                    focusedField: $focusedField,
                    isRecordingThisField: speechManager.isRecording && dictationTarget == .author,
                    onMicTap: { toggleSpeechInput(for: .author) }
                )

                HStack {
                    Text("Star")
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
            Section("Activity Details") { //アクティビティ詳細
                Picker("Type", selection: $activityType) {
                    ForEach(ActivityType.allCases) { act in
                        Text(act.displayName).tag(act)
                    }
                }

                VoiceTextField(
                    placeholder: "Location",
                    text: $location,
                    field: .location,
                    focusedField: $focusedField,
                    isRecordingThisField: speechManager.isRecording && dictationTarget == .location,
                    onMicTap: { toggleSpeechInput(for: .location) }
                )
            }
        }

        // 3. Markdown メモエディタ（幅広時は左右2ペイン同時表示、狭幅時はタブ切り替え）
        Section {
            VStack(spacing: 0) {
                if isSplitLayout {
                    // 【ワイド表示】常にツールバーを表示し、その下に編集＋プレビューを左右並べる
                    MarkdownToolbar(
                        text: $memo,
                        selectedRange: $selectedRange,
                        speechManager: speechManager
                    )

                    Divider()

                    HStack(alignment: .top, spacing: 0) {
                        // 左ペイン：編集エディタ
                        VStack(alignment: .leading, spacing: 0) {
                            paneHeader(title: "Edit", systemImage: "pencil")
                            Divider()
                            CustomTextEditor(text: $memo, selectedRange: $selectedRange)
                                .focused($focusedField, equals: .memo)
                                .frame(minHeight: 360, maxHeight: .infinity)
                                .padding(6)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        Divider()

                        // 右ペイン：リアルタイムプレビュー
                        VStack(alignment: .leading, spacing: 0) {
                            paneHeader(title: "Preview", systemImage: "eye")
                            Divider()
                            previewContentView(minHeight: 360)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(colorScheme == .dark ? Color.black.opacity(0.15) : Color.secondary.opacity(0.04))
                    }
                } else {
                    // 【ナロー表示】従来のタブ切り替え表示
                    HStack {
                        Picker("Editor Mode", selection: $editorMode) {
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
                        MarkdownToolbar(
                            text: $memo,
                            selectedRange: $selectedRange,
                            speechManager: speechManager
                        )
                    }

                    Divider()

                    if editorMode == .edit {
                        CustomTextEditor(text: $memo, selectedRange: $selectedRange)
                            .focused($focusedField, equals: .memo)
                            .frame(minHeight: 260, maxHeight: .infinity)
                            .padding(6)
                    } else {
                        previewContentView(minHeight: 260)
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
            Text(isSplitLayout ? "Memo (Markdown editing / real-time preview)" : "Memo (Markdown supported)") //メモ (Markdown 編集 / リアルタイムプレビュー)" : "メモ (Markdown対応)
        }

        // 4. 編集モード時のみ削除ボタンを表示
        if itemToEdit != nil {
            Section {
                Button(role: .destructive) {
                    isShowingDeleteAlert = true
                } label: {
                    HStack {
                        Spacer()
                        Text("Delete this record")//この記録を削除
                        Spacer()
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    private func paneHeader(title: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.secondary.opacity(0.06))
    }

    @ViewBuilder
    private func previewContentView(minHeight: CGFloat) -> some View {
        if memo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Text("There is no content to preview.") //プレビューする内容がありません
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: minHeight, maxHeight: .infinity, alignment: .center)
        } else {
            RichMarkdownViewer(markdownContent: memo)
                .frame(maxWidth: .infinity, minHeight: minHeight, maxHeight: .infinity, alignment: .topLeading)        }
    }

    // MARK: - 音声入力制御
    private func toggleSpeechInput(for target: EditorFocusField) {
        // 別のフィールドを録音中に他のマイクボタンを押した場合は、一旦停止してから新しいフィールドで開始
        if speechManager.isRecording && dictationTarget != target {
            speechManager.stopRecording()
            startDictation(for: target)
            return
        }

        if speechManager.isRecording {
            speechManager.stopRecording()
            dictationStartRange = nil
            lastInsertedLength = 0
        } else {
            startDictation(for: target)
        }
    }

    private func startDictation(for target: EditorFocusField) {
        dictationTarget = target
        lastInsertedLength = 0
        focusedField = target

        switch target {
        case .title:
            dictationBaseText = title
        case .author:
            dictationBaseText = author
        case .location:
            dictationBaseText = location
        case .memo:
            if editorMode != .edit {
                editorMode = .edit
            }
            dictationStartRange = selectedRange
        }

        speechManager.toggleRecording { recognizedText in
            applyRecognizedText(recognizedText)
        }
    }

    private func applyRecognizedText(_ recognizedText: String) {
        guard !recognizedText.isEmpty else { return }

        switch dictationTarget {
        case .title:
            title = dictationBaseText.isEmpty ? recognizedText : "\(dictationBaseText) \(recognizedText)"
        case .author:
            author = dictationBaseText.isEmpty ? recognizedText : "\(dictationBaseText) \(recognizedText)"
        case .location:
            location = dictationBaseText.isEmpty ? recognizedText : "\(dictationBaseText) \(recognizedText)"
        case .memo:
            let nsText = memo as NSString
            let baseRange = dictationStartRange ?? selectedRange
            let safeLoc = min(max(0, baseRange.location), nsText.length)
            let replaceLen = min(lastInsertedLength == 0 ? baseRange.length : lastInsertedLength, nsText.length - safeLoc)

            let targetRange = NSRange(location: safeLoc, length: replaceLen)
            memo = nsText.replacingCharacters(in: targetRange, with: recognizedText)

            let newLength = (recognizedText as NSString).length
            lastInsertedLength = newLength
            selectedRange = NSRange(location: safeLoc + newLength, length: 0)
        }
    }

    // MARK: - 保存・削除
    private func save() {
        if speechManager.isRecording {
            speechManager.stopRecording()
        }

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
        closeEditor()
    }

    private func deleteItem() {
        if speechManager.isRecording {
            speechManager.stopRecording()
        }
        if let target = itemToEdit {
            modelContext.delete(target)
            try? modelContext.save()
        }
        closeEditor()
    }
    
    private func closeEditor() {
        #if os(macOS)
        dismissWindow()
        #else
        if UIDevice.current.userInterfaceIdiom == .pad {
            openWindow(id: "main")
            dismissWindow()
        } else {
            dismiss()
        }
        #endif
    }
    
    private var usesWideScrollLayout: Bool {
        #if os(macOS)
        return true
        #else
        return UIDevice.current.userInterfaceIdiom == .pad
        #endif
    }
}

// MARK: - 音声入力ボタン付き TextField コンポーネント
private struct VoiceTextField: View {
    let placeholder: String
    @Binding var text: String
    let field: EditorFocusField
    @FocusState.Binding var focusedField: EditorFocusField?
    let isRecordingThisField: Bool
    let onMicTap: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            TextField(placeholder, text: $text)
                .focused($focusedField, equals: field)

            Button(action: onMicTap) {
                Image(systemName: isRecordingThisField ? "stop.circle.fill" : "mic.fill")
                    .foregroundStyle(isRecordingThisField ? .red : .accentColor)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(isRecordingThisField ? "Stop voice input" : "Voice input for \(placeholder)")//"音声入力を停止" : "\(placeholder)を音声入力"
        }
    }
}
