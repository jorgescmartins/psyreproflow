import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

@MainActor
final class ProjectStore: ObservableObject {
    @Published var projects: [Project] = []
    @Published var selectedProjectID: Project.ID?
    @Published var selectedInstrumentID: Instrument.ID?
    @Published var selectedRecordID: Record.ID?

    // UI signals
    @Published var showNewProjectSheet: Bool = false
    @Published var pendingError: String?

    private let storageURL: URL

    init() {
        let fm = FileManager.default
        let base = try? fm.url(for: .applicationSupportDirectory,
                               in: .userDomainMask,
                               appropriateFor: nil, create: true)
        let dir = (base ?? fm.temporaryDirectory).appendingPathComponent("PsyReproFlow", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        self.storageURL = dir.appendingPathComponent("projects.json")
        load()
    }

    var selectedProject: Project? {
        get { projects.first(where: { $0.id == selectedProjectID }) }
        set {
            guard let newValue, let idx = projects.firstIndex(where: { $0.id == newValue.id }) else { return }
            projects[idx] = newValue
            projects[idx].modifiedAt = Date()
            save()
        }
    }

    func binding(forProject id: Project.ID) -> Binding<Project>? {
        guard projects.contains(where: { $0.id == id }) else { return nil }
        return Binding(
            get: {
                self.projects.first(where: { $0.id == id }) ?? Project(name: "")
            },
            set: { newValue in
                guard let idx = self.projects.firstIndex(where: { $0.id == id }) else { return }
                var p = newValue
                p.modifiedAt = Date()
                self.projects[idx] = p
                self.save()
            }
        )
    }

    // MARK: - Persistence

    func load() {
        guard FileManager.default.fileExists(atPath: storageURL.path) else { return }
        do {
            let data = try Data(contentsOf: storageURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            self.projects = try decoder.decode([Project].self, from: data)
            self.selectedProjectID = projects.first?.id
        } catch {
            self.pendingError = "Could not load saved projects: \(error.localizedDescription)"
        }
    }

    func save() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(projects)
            try data.write(to: storageURL, options: .atomic)
        } catch {
            self.pendingError = "Could not save: \(error.localizedDescription)"
        }
    }

    // MARK: - Project lifecycle

    func beginNewProject() { showNewProjectSheet = true }

    func createProject(named name: String) {
        var p = Project(name: name)
        // Seed with a default instrument so the user has somewhere to start.
        var demo = Instrument(name: "Demographics")
        demo.fields = [
            Field(variableName: "record_id", label: "Record ID", type: .text, required: true),
            Field(variableName: "age", label: "Age (years)", type: .integer),
            Field(variableName: "sex", label: "Sex", type: .radio,
                  choices: [Choice(code: "m", label: "Male"),
                            Choice(code: "f", label: "Female"),
                            Choice(code: "o", label: "Other / prefer not to say")])
        ]
        p.instruments = [demo]
        projects.append(p)
        selectedProjectID = p.id
        selectedInstrumentID = demo.id
        save()
    }

    func deleteProject(_ id: Project.ID) {
        projects.removeAll { $0.id == id }
        if selectedProjectID == id { selectedProjectID = projects.first?.id }
        save()
    }

    // MARK: - Records

    func addRecord(toProject pid: Project.ID) {
        guard let idx = projects.firstIndex(where: { $0.id == pid }) else { return }
        let nextNum = projects[idx].records.count + 1
        let rec = Record(recordId: String(format: "%03d", nextNum))
        projects[idx].records.append(rec)
        projects[idx].modifiedAt = Date()
        selectedRecordID = rec.id
        save()
    }

    func deleteRecord(_ rid: Record.ID, fromProject pid: Project.ID) {
        guard let idx = projects.firstIndex(where: { $0.id == pid }) else { return }
        projects[idx].records.removeAll { $0.id == rid }
        if selectedRecordID == rid { selectedRecordID = nil }
        save()
    }

    // MARK: - CSV import/export (menu hooks)

    func requestExportCSV() {
        guard let p = selectedProject else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "\(p.name)-records.csv"
        if panel.runModal() == .OK, let url = panel.url {
            do { try CSV.exportRecords(p, to: url) }
            catch { pendingError = "Export failed: \(error.localizedDescription)" }
        }
    }

    func requestImportCSV() {
        guard let pid = selectedProjectID,
              let idx = projects.firstIndex(where: { $0.id == pid }) else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let added = try CSV.importRecords(into: &projects[idx], from: url)
                projects[idx].modifiedAt = Date()
                save()
                pendingError = "Imported \(added) record(s)."
            } catch {
                pendingError = "Import failed: \(error.localizedDescription)"
            }
        }
    }

    func requestExportDictionary() {
        guard let p = selectedProject else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "\(p.name)-dictionary.csv"
        if panel.runModal() == .OK, let url = panel.url {
            do { try CSV.exportDictionary(p, to: url) }
            catch { pendingError = "Export failed: \(error.localizedDescription)" }
        }
    }

    func requestImportDictionary() {
        guard let pid = selectedProjectID,
              let idx = projects.firstIndex(where: { $0.id == pid }) else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try CSV.importDictionary(into: &projects[idx], from: url)
                projects[idx].modifiedAt = Date()
                save()
                pendingError = "Data dictionary imported."
            } catch {
                pendingError = "Import failed: \(error.localizedDescription)"
            }
        }
    }
}
