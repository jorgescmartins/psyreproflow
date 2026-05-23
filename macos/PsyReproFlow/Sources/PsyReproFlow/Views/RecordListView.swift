import SwiftUI

struct RecordListView: View {
    @Binding var project: Project
    @EnvironmentObject var store: ProjectStore
    @State private var search: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                TextField("Search by record id or value", text: $search)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 320)
                Spacer()
                Button("Export CSV…") { store.requestExportCSV() }
                Button("Import CSV…") { store.requestImportCSV() }
            }
            .padding(10)
            Divider()

            if project.records.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "doc.text").font(.system(size: 36)).foregroundStyle(.secondary)
                    Text("No records yet.")
                    Text("Add a record from the Data Entry tab.").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView([.horizontal, .vertical]) {
                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                        GridRow {
                            Text("record_id").bold()
                            ForEach(columns(), id: \.self) { col in
                                Text(col).bold()
                            }
                            Text("").bold()
                        }
                        Divider()
                        ForEach(filteredRecords()) { r in
                            GridRow {
                                Text(r.recordId)
                                ForEach(columns(), id: \.self) { col in
                                    Text(r.values[col] ?? "")
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                        .frame(minWidth: 80, alignment: .leading)
                                }
                                Button(role: .destructive) {
                                    project.records.removeAll { $0.id == r.id }
                                } label: { Image(systemName: "trash") }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding()
                }
            }
        }
    }

    private func columns() -> [String] {
        var cols: [String] = []
        for inst in project.instruments {
            for f in inst.fields where f.variableName != project.recordIdField {
                cols.append(Record.key(inst.name, f.variableName))
            }
        }
        return cols
    }

    private func filteredRecords() -> [Record] {
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return project.records }
        return project.records.filter { r in
            if r.recordId.lowercased().contains(q) { return true }
            return r.values.values.contains { $0.lowercased().contains(q) }
        }
    }
}
