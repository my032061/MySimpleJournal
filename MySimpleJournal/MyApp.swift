import SwiftUI
import SwiftData

/// macOS の別ウィンドウを開く際の識別用ペイロード
enum EditorWindowPayload: Hashable, Codable {
    case create(targetDate: Date)
    case edit(itemID: PersistentIdentifier)
}

@main
struct JournalApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([JournalModel.self])
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .automatic
        )

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)") //ModelContainerの初期化に失敗しました:
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
        
        // macOS 専用：独立したリサイズ可能な編集ウィンドウ
        #if os(macOS)
        WindowGroup("Edit record", id: "journal-editor", for: EditorWindowPayload.self) { $payload in //記録の編集
            EditorWindowRootView(payload: payload)
                .modelContainer(sharedModelContainer)
                .frame(minWidth: 640, idealWidth: 960, maxWidth: .infinity, minHeight: 540, idealHeight: 740, maxHeight: .infinity)
        }
        .defaultSize(width: 960, height: 740)
        //.windowResizability(.contentMinSize)
        #endif
    }
}

#if os(macOS)
/// ペイロードから新規作成 or 既存レコードを復元して JournalEditorView を表示するラッパー
private struct EditorWindowRootView: View {
    @Environment(\.modelContext) private var modelContext
    let payload: EditorWindowPayload?

    var body: some View {
        switch payload {
        case .create(let targetDate):
            JournalEditorView(targetDate: targetDate)

        case .edit(let itemID):
            if let item = modelContext.model(for: itemID) as? JournalModel {
                JournalEditorView(itemToEdit: item)
            } else {
                ContentUnavailableView("No record found.", systemImage: "doc.questionmark") //No record found.記録が見つかりません
            }

        case .none:
            JournalEditorView(targetDate: Date())
        }
    }
}
#endif
