import SwiftUI

struct DataEntryView: View {
    @Binding var project: Project
    @State private var selectedRecordID: Record.ID?
    @State private var selectedInstrumentID: Instrument.ID?
    @State private var validationErrors: [String: String] = [:]   // key -> message

    var body: some View {
        HSplitView {
            // Records column
            VStack(alignment: .leading) {
                HStack {
                    Text("Records").font(.headline)
                    Spacer()
                    Button {
                        let n = project.records.count + 1
                        let rec = Record(recordId: String(format: "%03d", n))
                        project.records.append(rec)
                        selectedRecordID = rec.id
                    } label: { Image(systemName: "plus") }
                }
                .padding([.horizontal, .top])

                List(selection: $selectedRecordID) {
                    ForEach(project.records) { r in
                        Text(r.recordId.isEmpty ? "(no id)" : r.recordId)
                            .tag(r.id as Record.ID?)
                            .contextMenu {
                                Button(role: .destructive) {
                                    project.records.removeAll { $0.id == r.id }
                                    if selectedRecordID == r.id { selectedRecordID = nil }
                                } label: { Text("Delete record") }
                            }
                    }
                }
            }
            .frame(minWidth: 180, idealWidth: 200)

            // Instrument selector + form
            if let rIdx = currentRecordIndex() {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("Record:")
                        TextField("ID", text: $project.records[rIdx].recordId)
                            .textFieldStyle(.roundedBorder).frame(width: 120)
                        Spacer()
                        if !project.instruments.isEmpty {
                            Picker("Instrument", selection: $selectedInstrumentID) {
                                ForEach(project.instruments) { Text($0.name).tag($0.id as Instrument.ID?) }
                            }
                            .frame(maxWidth: 260)
                        }
                    }
                    .padding(10)
                    Divider()

                    if let iIdx = currentInstrumentIndex() {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 14) {
                                ForEach(visibleFields(in: project.instruments[iIdx],
                                                      values: project.records[rIdx].values)) { f in
                                    FieldEditor(
                                        field: f,
                                        instrumentName: project.instruments[iIdx].name,
                                        value: binding(for: f,
                                                       instrumentName: project.instruments[iIdx].name,
                                                       recordIdx: rIdx),
                                        validationMessage: validationErrors[Record.key(project.instruments[iIdx].name, f.variableName)]
                                    )
                                }
                                HStack {
                                    Spacer()
                                    Button("Validate") { runValidation(recordIdx: rIdx) }
                                    Button("Save") {
                                        runValidation(recordIdx: rIdx)
                                        project.records[rIdx].modifiedAt = Date()
                                    }
                                    .keyboardShortcut("s", modifiers: [.command])
                                    .buttonStyle(.borderedProminent)
                                }
                                .padding(.top, 8)
                            }
                            .padding()
                        }
                    } else {
                        placeholder("Select an instrument to enter data.")
                    }
                }
            } else {
                placeholder("Select a record to begin data entry.")
            }
        }
        .onAppear {
            if selectedInstrumentID == nil { selectedInstrumentID = project.instruments.first?.id }
            if selectedRecordID == nil { selectedRecordID = project.records.first?.id }
        }
    }

    private func currentRecordIndex() -> Int? {
        guard let id = selectedRecordID else { return nil }
        return project.records.firstIndex(where: { $0.id == id })
    }
    private func currentInstrumentIndex() -> Int? {
        guard let id = selectedInstrumentID else { return nil }
        return project.instruments.firstIndex(where: { $0.id == id })
    }

    private func binding(for field: Field, instrumentName: String, recordIdx: Int) -> Binding<String> {
        let key = Record.key(instrumentName, field.variableName)
        return Binding(
            get: { project.records[recordIdx].values[key] ?? "" },
            set: { project.records[recordIdx].values[key] = $0 }
        )
    }

    private func visibleFields(in inst: Instrument, values: [String: String]) -> [Field] {
        inst.fields.filter { f in
            BranchingLogic.evaluate(f.branchingLogic) { name in
                // first try fully-qualified lookup, then inst-local
                if let v = values[Record.key(inst.name, name)] { return v }
                return values["\(inst.name).\(name)"]
            }
        }
    }

    private func runValidation(recordIdx: Int) {
        validationErrors.removeAll()
        guard let iIdx = currentInstrumentIndex() else { return }
        let inst = project.instruments[iIdx]
        let values = project.records[recordIdx].values
        for f in visibleFields(in: inst, values: values) {
            let key = Record.key(inst.name, f.variableName)
            let val = values[key] ?? ""
            if f.required, val.isEmpty {
                validationErrors[key] = "Required."
                continue
            }
            if val.isEmpty { continue }
            switch f.type {
            case .integer:
                if Int(val) == nil { validationErrors[key] = "Must be an integer." }
                else { rangeCheck(val: val, field: f, key: key, numeric: true) }
            case .decimal:
                if Double(val) == nil { validationErrors[key] = "Must be a number." }
                else { rangeCheck(val: val, field: f, key: key, numeric: true) }
            case .date:
                if !isISODate(val) { validationErrors[key] = "Use YYYY-MM-DD." }
                else { rangeCheck(val: val, field: f, key: key, numeric: false) }
            default: break
            }
        }
    }

    private func rangeCheck(val: String, field: Field, key: String, numeric: Bool) {
        if !field.minValue.isEmpty {
            if numeric, let v = Double(val), let m = Double(field.minValue), v < m {
                validationErrors[key] = "Must be ≥ \(field.minValue)."
            } else if !numeric, val < field.minValue {
                validationErrors[key] = "Must be ≥ \(field.minValue)."
            }
        }
        if !field.maxValue.isEmpty {
            if numeric, let v = Double(val), let m = Double(field.maxValue), v > m {
                validationErrors[key] = "Must be ≤ \(field.maxValue)."
            } else if !numeric, val > field.maxValue {
                validationErrors[key] = "Must be ≤ \(field.maxValue)."
            }
        }
    }

    private func isISODate(_ s: String) -> Bool {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.date(from: s) != nil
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

struct FieldEditor: View {
    let field: Field
    let instrumentName: String
    @Binding var value: String
    let validationMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(field.label.isEmpty ? field.variableName : field.label)
                    .font(.body).bold()
                if field.required { Text("*").foregroundColor(.red) }
                Text("[\(field.variableName)]")
                    .font(.caption).foregroundStyle(.secondary)
            }

            inputControl

            if let msg = validationMessage {
                Text(msg).font(.caption).foregroundColor(.red)
            }
        }
    }

    @ViewBuilder
    private var inputControl: some View {
        switch field.type {
        case .text:
            TextField("", text: $value).textFieldStyle(.roundedBorder)
        case .notes:
            TextEditor(text: $value)
                .frame(minHeight: 80)
                .border(Color.gray.opacity(0.3))
        case .integer, .decimal:
            TextField("", text: $value).textFieldStyle(.roundedBorder)
        case .date:
            HStack {
                TextField("YYYY-MM-DD", text: $value).textFieldStyle(.roundedBorder)
                Text("e.g. 2025-01-31").font(.caption).foregroundStyle(.secondary)
            }
        case .yesno:
            Picker("", selection: $value) {
                Text("—").tag("")
                Text("Yes").tag("1")
                Text("No").tag("0")
            }
            .pickerStyle(.segmented).labelsHidden()
        case .truefalse:
            Picker("", selection: $value) {
                Text("—").tag("")
                Text("True").tag("1")
                Text("False").tag("0")
            }
            .pickerStyle(.segmented).labelsHidden()
        case .dropdown:
            Picker("", selection: $value) {
                Text("—").tag("")
                ForEach(field.choices) { c in Text(c.label).tag(c.code) }
            }
            .labelsHidden()
        case .radio:
            VStack(alignment: .leading) {
                ForEach(field.choices) { c in
                    HStack {
                        Image(systemName: value == c.code ? "largecircle.fill.circle" : "circle")
                        Text(c.label)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { value = c.code }
                }
            }
        case .checkbox:
            VStack(alignment: .leading) {
                ForEach(field.choices) { c in
                    let codes = Set(value.split(separator: ",").map { String($0) })
                    let checked = codes.contains(c.code)
                    HStack {
                        Image(systemName: checked ? "checkmark.square.fill" : "square")
                        Text(c.label)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        var s = codes
                        if checked { s.remove(c.code) } else { s.insert(c.code) }
                        value = s.sorted().joined(separator: ",")
                    }
                }
            }
        }
    }
}
