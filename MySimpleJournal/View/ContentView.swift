import SwiftUI
import SwiftData

enum MainTab: String, CaseIterable, Identifiable {
    case daily = "Daily"
    case list = "List"
    case stats = "Stats"
    
    var id: String { rawValue }
    
    /// ローカライズされた表示名（SwiftUIのTextに直接渡せる）
    var localizedTitle: LocalizedStringResource {
        switch self {
        case .daily:
            return "Daily"
        case .list:
            return "List"
        case .stats:
            return "Stats"
        }
    }
}


struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openWindow) private var openWindow
    
    @Query(sort: \JournalModel.timestamp, order: .reverse) private var allItems: [JournalModel]

    @State private var selectedTab: MainTab = .daily
    @State private var selectedDate: Date = Date()
    @State private var filterLogType: LogType? = nil
    @State private var searchText: String = ""
    @State private var isShowingAddSheet = false
    // ContentView に状態変数を追加
    @State private var pasteAlertMessage: String? = nil
    // プロパティにフィルター状態の追加
    @State private var filterStatus: StatusType? = nil

    #if os(iOS)
    private var isIPhone: Bool {
        UIDevice.current.userInterfaceIdiom == .phone
    }
    #endif

    /// iPhone ではタイトル文字を空にして上部の余白を削減
    private var navigationTitleText: String {
        #if os(iOS)
        return isIPhone ? "" : String(localized:selectedTab.localizedTitle)
        #else
        return String(localized:selectedTab.localizedTitle)
        #endif
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Display mode", selection: $selectedTab) {
                    ForEach(MainTab.allCases, id: \.self) { tab in
                        Text(tab.localizedTitle).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                switch selectedTab {
                case .daily:
                    DailyJournalView(
                        selectedDate: $selectedDate,
                        items: itemsForSelectedDate,
                        onAddTapped: {
                            openNewEditor()
                        }
                    )
                // switch selectedTab 内の .list を更新
                case .list:
                    AllJournalListView(
                        items: filteredAllItems,
                        filterLogType: $filterLogType,
                        filterStatus: $filterStatus,
                        searchText: $searchText
                    )
                case .stats:
                    JournalStatsView()
                }
            }
            .navigationTitle(navigationTitleText)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            // iPhone かつ「日別表示」以外（ツールバーボタンが不要なタブ）はナビゲーションバー自体を非表示にして最大化
            .toolbarVisibility(
                (isIPhone && selectedTab != .daily) ? .hidden : .visible,
                for: .navigationBar
            )
            #endif
            // ContentView の .toolbar 内にペーストボタンを追加
            .toolbar {
                if selectedTab == .daily {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            pasteFromClipboard()
                        } label: {
                            Label("Paste and add", systemImage: "doc.on.clipboard") //ペーストして追加
                        }
                        .keyboardShortcut("v", modifiers: .command)
                        .help("Add a record from the clipboard contents(⌘V)") //クリップボードの内容からレコードを追加
                    }

                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            openNewEditor()
                        } label: {
                            Label("Add new log entry", systemImage: "plus") //新規ログ追加
                        }
                        .keyboardShortcut("n", modifiers: .command)
                    }
                }
            }
            .alert("Paste error", isPresented: Binding( //ペーストエラー
                get: { pasteAlertMessage != nil },
                set: { if !$0 { pasteAlertMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(pasteAlertMessage ?? "")
            }
            #if os(iOS)
            .sheet(isPresented: $isShowingAddSheet) {
                // 新規追加画面（選択中の日付を初期値として渡す）
                JournalEditorView(targetDate: selectedDate)
                    .presentationSizing(.page)
            }
            #endif
        }
    }

    private var itemsForSelectedDate: [JournalModel] {
        let calendar = Calendar.current
        return allItems.filter { calendar.isDate($0.timestamp, inSameDayAs: selectedDate) }
    }

    // filteredAllItems に matchesStatus 条件を追加
    private var filteredAllItems: [JournalModel] {
        allItems.filter { item in
            let matchesType = (filterLogType == nil) || (item.logType == filterLogType)
            let matchesStatus = (filterStatus == nil) || (item.status == filterStatus) // ← 追加
            let matchesSearch = searchText.isEmpty
                || item.displayTitle.localizedCaseInsensitiveContains(searchText)
                || item.memo.localizedCaseInsensitiveContains(searchText)
                || item.location.localizedCaseInsensitiveContains(searchText)
                || item.author.localizedCaseInsensitiveContains(searchText)
            return matchesType && matchesStatus && matchesSearch
        }
    }
    
    // ContentView にペースト実行メソッドを追加
    private func pasteFromClipboard() {
        guard let text = ClipboardHelper.paste(),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            pasteAlertMessage = "There is no text available to paste from the clipboard."//クリップボードに貼り付け可能なテキストがありません。
            return
        }

        // 選択中の日付の現在時刻を合わせてレコードを作成
        let calendar = Calendar.current
        let nowComponents = calendar.dateComponents([.hour, .minute, .second], from: Date())
        let targetTimestamp = calendar.date(
            bySettingHour: nowComponents.hour ?? 12,
            minute: nowComponents.minute ?? 0,
            second: nowComponents.second ?? 0,
            of: selectedDate
        ) ?? selectedDate

        let newItem = JournalPasteParser.createModel(from: text, targetDate: targetTimestamp)
        modelContext.insert(newItem)
        try? modelContext.save()
    }
    
    // 新規追加ボタンのアクションを共通化
    private func openNewEditor() {
        #if os(macOS)
        openWindow(id: "journal-editor", value: EditorWindowPayload.create(targetDate: selectedDate))
        #else
        isShowingAddSheet = true
        #endif
    }
}

// MARK: - 2. 日別表示ビュー
struct DailyJournalView: View {
    @Binding var selectedDate: Date
    let items: [JournalModel]
    let onAddTapped: () -> Void

    /// 選択中の日付が「今日」かどうかを判定
    private var isToday: Bool {
        Calendar.current.isDateInToday(selectedDate)
    }

    var body: some View {
        List {
            // スリム化した日付ナビゲーションバー
            Section {
                VStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Button {
                            moveDate(byDays: -1)
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.subheadline.weight(.semibold))
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        .keyboardShortcut(.leftArrow, modifiers: .command)
                        .help("previous day (⌘←)")

                        Spacer(minLength: 4)

                        DatePicker(
                            "",
                            selection: $selectedDate,
                            displayedComponents: [.date]
                        )
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .controlSize(.small)

                        Spacer(minLength: 4)

                        Button {
                            moveDate(byDays: 1)
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.subheadline.weight(.semibold))
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        .keyboardShortcut(.rightArrow, modifiers: .command)
                        .help("next day (⌘→)")
                    }

                    if !isToday {
                        Button {
                            withAnimation {
                                selectedDate = Date()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.uturn.backward.circle.fill")
                                Text("Today")
                                    .fontWeight(.bold)
                            }
                            .font(.caption)
                            .frame(maxWidth: .infinity)
                            .frame(height: 32)
                            .background(Color.teal)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }

            // 記録一覧セクション
            Section {
                if items.isEmpty {
                    VStack(spacing: 12) {
                        Text("There is no record for this day.")
                            .foregroundStyle(.secondary)
                        Button {
                            onAddTapped()
                        } label: {
                            Label("Add a log for this day", systemImage: "plus.circle.fill")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                } else {
                    ForEach(items) { item in
                        NavigationLink {
                            JournalDetailView(item: item)
                        } label: {
                            JournalRowView(item: item)
                        }
                        .contextMenu {
                            Button {
                                ClipboardHelper.copy(item.formattedTextForCopy)
                            } label: {
                                Label("copy", systemImage: "doc.on.doc")
                            }
                        }
                    }
                }
            } header: {
                HStack(spacing: 8) {
                    Text(selectedDate.formatted(date: .long, time: .omitted))

                    Spacer()

                    Text("\(items.count)item")
                }
            }
        }
        #if os(iOS)
        .listSectionSpacing(.compact)
        .contentMargins(.top, 4, for: .scrollContent)
        #endif
    }
    
    /// 指定した日数だけ日付を前後に移動
    private func moveDate(byDays days: Int) {
        if let newDate = Calendar.current.date(byAdding: .day, value: days, to: selectedDate) {
            withAnimation {
                selectedDate = newDate
            }
        }
    }
}

// MARK: - 1. 一覧表示ビュー
struct AllJournalListView: View {
    @Environment(\.modelContext) private var modelContext
    let items: [JournalModel]
    @Binding var filterLogType: LogType?
    @Binding var filterStatus: StatusType? // ← 追加
    @Binding var searchText: String

    @State private var isBulkCopied = false

    /// フィルター（種別選択 または 検索ワード）が適用されているか判定
    private var isFiltered: Bool {
        filterLogType != nil || filterStatus != nil // ← 追加
        || !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var body: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(title: "All", isSelected: filterLogType == nil) {
                            filterLogType = nil
                        }
                        ForEach(LogType.allCases) { type in
                            FilterChip(title: type.displayName, isSelected: filterLogType == type) {
                                filterLogType = type
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                
                // macOSのみ：フィルター適用中かつ該当レコードがある場合に一括コピーボタンを表示
                #if os(macOS)
                if isFiltered && !items.isEmpty {
                    Button {
                        copyFilteredMemos()
                    } label: {
                        Label(
                            isBulkCopied ? "Copy complete (\(items.count)item)" : "Copy all notes (\(items.count)item)",
                            //isBulkCopied ? "コピー完了 (\(items.count)件)" : "メモを一括コピー (\(items.count)件)",
                            systemImage: isBulkCopied ? "checkmark" : "doc.on.doc"
                        )
                        .font(.caption.bold())
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .help("Copy notes from the filtered records to the clipboard")
                    //.help("フィルターされたレコードのメモをまとめてクリップボードにコピー")
                }
                #endif
                
                // 2段目：ステータスフィルター（ピッカー表示）＋ 件数・クリアボタン
                HStack(spacing: 8) {
                    Picker("Status", selection: $filterStatus) {
                        Text("All Status").tag(StatusType?.none)
                        Divider()
                        ForEach(StatusType.allCases) { status in
                            Text(status.displayName).tag(StatusType?.some(status))
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    #if os(macOS)
                    .frame(maxWidth: 180)
                    #endif
                    
                    Spacer()
                    
                    Text("\(items.count) item")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    if filterLogType != nil || filterStatus != nil {
                        Button("Clear") {
                            withAnimation {
                                filterLogType = nil
                                filterStatus = nil
                            }
                        }
                        .font(.caption)
                        .buttonStyle(.borderless)
                    }
                }
                .padding(.vertical, 2)
            }

            Section {
                ForEach(items) { item in
                    NavigationLink {
                        JournalDetailView(item: item)
                    } label: {
                        JournalRowView(item: item, showDate: true)
                    }
                    .contextMenu {
                        Button {
                            ClipboardHelper.copy(item.formattedTextForCopy)
                        } label: {
                            Label("copy", systemImage: "doc.on.doc")
                        }
                    }
                }
                .onDelete(perform: deleteItems)
            }
        }
        .searchable(text: $searchText, prompt: "Search by title, body, or location") //タイトル・本文・場所で検索
    }

    private func deleteItems(offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(items[index])
        }
        try? modelContext.save()
    }
    
#if os(macOS)
    /// フィルターされたレコードのメモをまとめてクリップボードにコピー
    private func copyFilteredMemos() {
        let combinedText = items.map { item -> String in
            let dateStr = item.timestamp.formatted(date: .numeric, time: .shortened)
            let memoBody = item.memo.trimmingCharacters(in: .whitespacesAndNewlines)
            let bodyText = memoBody.isEmpty ? "（メモなし）" : memoBody
            return """
            ## \(item.displayTitle) (\(dateStr))
            \(bodyText)
            """
        }.joined(separator: "\n\n---\n\n")

        ClipboardHelper.copy(combinedText)

        withAnimation {
            isBulkCopied = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation {
                isBulkCopied = false
            }
        }
    }
#endif
}

// MARK: - 共通行コンポーネント
struct JournalRowView: View {
    @Environment(\.modelContext) private var modelContext // ← 追加
    let item: JournalModel
    var showDate: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.logType.systemImage)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.displayTitle)
                    .font(.headline)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Text(item.logType.displayName)
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.12))
                        .clipShape(Capsule())

                    // ステータスバッジ（タップで直接ステータス変更可能）
                    Menu {
                        ForEach(StatusType.allCases) { st in
                            Button {
                                item.status = st
                                try? modelContext.save()
                            } label: {
                                if item.status == st {
                                    Label(st.displayName, systemImage: "checkmark")
                                } else {
                                    Text(st.displayName)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 2) {
                            Text(item.status.displayName)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8, weight: .bold))
                        }
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(item.status.dispColor.opacity(0.15))
                        .foregroundStyle(item.status.dispColor)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    if item.logType == .feedback {
                        Text("★\(item.starRate)")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    } else if item.logType == .activities, !item.location.isEmpty {
                        Text(item.location)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if showDate {
                        Text(item.timestamp.formatted(date: .numeric, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.15))
                .foregroundStyle(isSelected ? .white : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
