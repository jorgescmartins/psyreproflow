import SwiftUI

enum WorkspaceTab: String, CaseIterable, Identifiable {
    case design = "Designer"
    case data = "Data Entry"
    case records = "Records"
    var id: String { rawValue }
}

struct ContentView: View {
    @EnvironmentObject var store: ProjectStore
    @State private var tab: WorkspaceTab = .design
    @State private var newProjectName: String = ""

    var body: some View {
        NavigationSplitView {
            ProjectSidebar()
        } detail: {
            if let pid = store.selectedProjectID, let pb = store.binding(forProject: pid) {
                VStack(spacing: 0) {
                    Picker("", selection: $tab) {
                        ForEach(WorkspaceTab.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .padding(8)
                    Divider()
                    Group {
                        switch tab {
                        case .design:  InstrumentDesignerView(project: pb)
                        case .data:    DataEntryView(project: pb)
                        case .records: RecordListView(project: pb)
                        }
                    }
                }
            } else {
                EmptyProjectView()
            }
        }
        .sheet(isPresented: $store.showNewProjectSheet) {
            NewProjectSheet(name: $newProjectName) { confirmed in
                if confirmed, !newProjectName.trimmingCharacters(in: .whitespaces).isEmpty {
                    store.createProject(named: newProjectName.trimmingCharacters(in: .whitespaces))
                }
                newProjectName = ""
                store.showNewProjectSheet = false
            }
        }
        .alert("Notice",
               isPresented: Binding(get: { store.pendingError != nil },
                                    set: { if !$0 { store.pendingError = nil } })) {
            Button("OK") { store.pendingError = nil }
        } message: {
            Text(store.pendingError ?? "")
        }
    }
}

struct ProjectSidebar: View {
    @EnvironmentObject var store: ProjectStore
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Projects").font(.headline)
                Spacer()
                Button { store.beginNewProject() } label: { Image(systemName: "plus") }
                    .help("New project (⌘N)")
            }
            .padding([.horizontal, .top])

            List(selection: $store.selectedProjectID) {
                ForEach(store.projects) { p in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(p.name).font(.body)
                            Text("\(p.records.count) record(s) · \(p.instruments.count) instrument(s)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .tag(p.id as Project.ID?)
                    .contextMenu {
                        Button(role: .destructive) {
                            store.deleteProject(p.id)
                        } label: { Text("Delete project") }
                    }
                }
            }
            .listStyle(.sidebar)
        }
        .frame(minWidth: 220)
    }
}

struct EmptyProjectView: View {
    @EnvironmentObject var store: ProjectStore
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "tray").font(.system(size: 48)).foregroundStyle(.secondary)
            Text("No project selected").font(.title2)
            Text("Create a project to begin designing instruments and entering records.")
                .foregroundStyle(.secondary)
            Button("New Project") { store.beginNewProject() }
                .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct NewProjectSheet: View {
    @Binding var name: String
    var onResult: (Bool) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("New Project").font(.title2)
            TextField("Project name", text: $name)
                .textFieldStyle(.roundedBorder)
                .frame(width: 320)
            HStack {
                Spacer()
                Button("Cancel") { onResult(false) }
                Button("Create") { onResult(true) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(minWidth: 380)
    }
}
