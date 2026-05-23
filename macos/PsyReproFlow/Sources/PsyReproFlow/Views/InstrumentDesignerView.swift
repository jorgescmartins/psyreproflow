import SwiftUI

struct InstrumentDesignerView: View {
    @Binding var project: Project
    @State private var selectedInstrumentID: Instrument.ID?
    @State private var selectedFieldID: Field.ID?

    var body: some View {
        HSplitView {
            // Instrument list
            VStack(alignment: .leading) {
                HStack {
                    Text("Instruments").font(.headline)
                    Spacer()
                    Button {
                        let i = Instrument(name: "New Instrument")
                        project.instruments.append(i)
                        selectedInstrumentID = i.id
                    } label: { Image(systemName: "plus") }
                }
                .padding([.horizontal, .top])
                List(selection: $selectedInstrumentID) {
                    ForEach(project.instruments) { inst in
                        Text(inst.name).tag(inst.id as Instrument.ID?)
                            .contextMenu {
                                Button(role: .destructive) {
                                    project.instruments.removeAll { $0.id == inst.id }
                                    if selectedInstrumentID == inst.id { selectedInstrumentID = nil }
                                } label: { Text("Delete instrument") }
                            }
                    }
                }
            }
            .frame(minWidth: 200, idealWidth: 220)

            // Fields list for selected instrument
            if let iIdx = currentInstrumentIndex() {
                VStack(alignment: .leading) {
                    HStack {
                        TextField("Instrument name", text: $project.instruments[iIdx].name)
                            .textFieldStyle(.roundedBorder)
                        Button {
                            let f = Field(variableName: nextVariableName(in: project.instruments[iIdx]),
                                          label: "New field",
                                          type: .text)
                            project.instruments[iIdx].fields.append(f)
                            selectedFieldID = f.id
                        } label: { Image(systemName: "plus") }
                    }
                    .padding([.horizontal, .top])

                    List(selection: $selectedFieldID) {
                        ForEach(project.instruments[iIdx].fields) { f in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(f.label.isEmpty ? "(unnamed)" : f.label).font(.body)
                                    Text("[\(f.variableName)] · \(f.type.label)")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if f.required {
                                    Text("required").font(.caption2)
                                        .padding(.horizontal, 6).padding(.vertical, 2)
                                        .background(Color.red.opacity(0.15))
                                        .cornerRadius(4)
                                }
                            }
                            .tag(f.id as Field.ID?)
                            .contextMenu {
                                Button(role: .destructive) {
                                    project.instruments[iIdx].fields.removeAll { $0.id == f.id }
                                    if selectedFieldID == f.id { selectedFieldID = nil }
                                } label: { Text("Delete field") }
                            }
                        }
                        .onMove { from, to in
                            project.instruments[iIdx].fields.move(fromOffsets: from, toOffset: to)
                        }
                    }
                }
                .frame(minWidth: 280, idealWidth: 320)
            } else {
                placeholder("Select or create an instrument.")
                    .frame(minWidth: 280)
            }

            // Field inspector
            if let iIdx = currentInstrumentIndex(),
               let fIdx = currentFieldIndex(in: project.instruments[iIdx]) {
                FieldInspector(field: $project.instruments[iIdx].fields[fIdx])
                    .frame(minWidth: 340)
            } else {
                placeholder("Select a field to edit its properties.")
                    .frame(minWidth: 340)
            }
        }
        .onAppear {
            if selectedInstrumentID == nil { selectedInstrumentID = project.instruments.first?.id }
        }
    }

    private func currentInstrumentIndex() -> Int? {
        guard let id = selectedInstrumentID else { return nil }
        return project.instruments.firstIndex(where: { $0.id == id })
    }
    private func currentFieldIndex(in inst: Instrument) -> Int? {
        guard let id = selectedFieldID else { return nil }
        return inst.fields.firstIndex(where: { $0.id == id })
    }
    private func nextVariableName(in inst: Instrument) -> String {
        var n = inst.fields.count + 1
        while inst.fields.contains(where: { $0.variableName == "field_\(n)" }) { n += 1 }
        return "field_\(n)"
    }

    @ViewBuilder
    private func placeholder(_ text: String) -> some View {
        VStack {
            Spacer()
            Text(text).foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

struct FieldInspector: View {
    @Binding var field: Field

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Field").font(.headline)
                LabeledField("Variable name") {
                    TextField("variable_name", text: $field.variableName)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: field.variableName) { newValue in
                            field.variableName = sanitizeVariable(newValue)
                        }
                }
                LabeledField("Label / question") {
                    TextField("e.g. Age (years)", text: $field.label)
                        .textFieldStyle(.roundedBorder)
                }
                LabeledField("Type") {
                    Picker("", selection: $field.type) {
                        ForEach(FieldType.allCases) { t in Text(t.label).tag(t) }
                    }
                    .labelsHidden()
                }
                Toggle("Required", isOn: $field.required)

                if field.type == .integer || field.type == .decimal || field.type == .date {
                    HStack {
                        LabeledField("Min") {
                            TextField("", text: $field.minValue).textFieldStyle(.roundedBorder)
                        }
                        LabeledField("Max") {
                            TextField("", text: $field.maxValue).textFieldStyle(.roundedBorder)
                        }
                    }
                }

                if field.type.usesChoices {
                    ChoicesEditor(choices: $field.choices)
                }

                LabeledField("Branching logic") {
                    TextField("e.g. [age] > 18 and [sex] = \"f\"", text: $field.branchingLogic)
                        .textFieldStyle(.roundedBorder)
                    Text("Leave blank to always show. Supports = != < <= > >= and / or.")
                        .font(.caption).foregroundStyle(.secondary)
                }

                LabeledField("Field notes (designer only)") {
                    TextEditor(text: $field.notes)
                        .frame(minHeight: 60)
                        .border(Color.gray.opacity(0.3))
                }
            }
            .padding()
        }
    }

    private func sanitizeVariable(_ s: String) -> String {
        let lower = s.lowercased()
        let allowed = lower.unicodeScalars.map { scalar -> Character in
            if CharacterSet.alphanumerics.contains(scalar) || scalar == "_" {
                return Character(scalar)
            }
            return "_"
        }
        return String(allowed)
    }
}

struct ChoicesEditor: View {
    @Binding var choices: [Choice]
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text("Choices").font(.subheadline).bold()
                Spacer()
                Button {
                    choices.append(Choice(code: String(choices.count + 1), label: "Option \(choices.count + 1)"))
                } label: { Image(systemName: "plus") }
            }
            ForEach($choices) { $c in
                HStack {
                    TextField("code", text: $c.code).frame(width: 60).textFieldStyle(.roundedBorder)
                    TextField("label", text: $c.label).textFieldStyle(.roundedBorder)
                    Button(role: .destructive) {
                        choices.removeAll { $0.id == c.id }
                    } label: { Image(systemName: "trash") }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct LabeledField<Content: View>: View {
    let title: String
    let content: () -> Content
    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            content()
        }
    }
}
