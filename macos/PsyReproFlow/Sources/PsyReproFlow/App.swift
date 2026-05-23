import SwiftUI

@main
struct PsyReproFlowApp: App {
    @StateObject private var store = ProjectStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .frame(minWidth: 1000, minHeight: 640)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Project…") { store.beginNewProject() }
                    .keyboardShortcut("n", modifiers: [.command])
            }
            CommandGroup(after: .importExport) {
                Button("Import Records (CSV)…") { store.requestImportCSV() }
                Button("Export Records (CSV)…") { store.requestExportCSV() }
                Divider()
                Button("Import Data Dictionary (CSV)…") { store.requestImportDictionary() }
                Button("Export Data Dictionary (CSV)…") { store.requestExportDictionary() }
            }
        }
    }
}
