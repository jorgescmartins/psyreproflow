import Foundation

enum CSVError: Error, LocalizedError {
    case empty
    case unknownInstrument(String)
    case malformed(String)

    var errorDescription: String? {
        switch self {
        case .empty: return "The file is empty."
        case .unknownInstrument(let n): return "Unknown instrument: \(n)"
        case .malformed(let m): return "Malformed CSV: \(m)"
        }
    }
}

enum CSV {

    // MARK: - Records

    static func exportRecords(_ project: Project, to url: URL) throws {
        // Column order: record_id, then each field as "<instrument>.<variable>"
        var cols: [(String, String, String)] = []   // (instrument, variable, header)
        for inst in project.instruments {
            for f in inst.fields where f.variableName != project.recordIdField {
                cols.append((inst.name, f.variableName, "\(inst.name).\(f.variableName)"))
            }
        }
        var lines: [String] = []
        let header = (["record_id"] + cols.map { $0.2 }).map(escape).joined(separator: ",")
        lines.append(header)
        for r in project.records {
            var row = [escape(r.recordId)]
            for c in cols {
                let v = r.values[Record.key(c.0, c.1)] ?? ""
                row.append(escape(v))
            }
            lines.append(row.joined(separator: ","))
        }
        try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    @discardableResult
    static func importRecords(into project: inout Project, from url: URL) throws -> Int {
        let text = try String(contentsOf: url, encoding: .utf8)
        let rows = parseCSV(text)
        guard let header = rows.first else { throw CSVError.empty }
        let dataRows = rows.dropFirst()

        // Map header columns to (instrument, variable)
        var cols: [(String?, String?)] = []          // first column is record_id
        for h in header {
            if h == "record_id" { cols.append((nil, nil)); continue }
            let parts = h.split(separator: ".", maxSplits: 1).map(String.init)
            if parts.count == 2 { cols.append((parts[0], parts[1])) }
            else { cols.append((nil, nil)) }
        }

        var added = 0
        for row in dataRows {
            guard !row.isEmpty else { continue }
            var rec = Record(recordId: row.first ?? "")
            for (i, val) in row.enumerated() where i < cols.count {
                let (inst, varName) = cols[i]
                guard let inst, let varName else { continue }
                rec.values[Record.key(inst, varName)] = val
            }
            project.records.append(rec)
            added += 1
        }
        return added
    }

    // MARK: - Data dictionary

    // Columns: instrument, variable, label, type, required, choices, min, max, branching_logic, notes
    // Choices encoded as REDCap-style "1, Yes | 2, No"
    static func exportDictionary(_ project: Project, to url: URL) throws {
        var lines: [String] = []
        lines.append(["instrument","variable","label","type","required","choices","min","max","branching_logic","notes"]
                     .map(escape).joined(separator: ","))
        for inst in project.instruments {
            for f in inst.fields {
                let choicesStr = f.choices.map { "\($0.code), \($0.label)" }.joined(separator: " | ")
                let row = [
                    inst.name, f.variableName, f.label, f.type.rawValue,
                    f.required ? "y" : "",
                    choicesStr, f.minValue, f.maxValue, f.branchingLogic, f.notes
                ].map(escape).joined(separator: ",")
                lines.append(row)
            }
        }
        try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    static func importDictionary(into project: inout Project, from url: URL) throws {
        let text = try String(contentsOf: url, encoding: .utf8)
        let rows = parseCSV(text)
        guard let header = rows.first else { throw CSVError.empty }
        let dataRows = rows.dropFirst()
        let idxOf: (String) -> Int? = { col in header.firstIndex(of: col) }
        guard let iInst = idxOf("instrument"),
              let iVar = idxOf("variable"),
              let iLabel = idxOf("label"),
              let iType = idxOf("type") else {
            throw CSVError.malformed("Missing required columns instrument/variable/label/type")
        }
        let iReq = idxOf("required")
        let iChoices = idxOf("choices")
        let iMin = idxOf("min")
        let iMax = idxOf("max")
        let iLogic = idxOf("branching_logic")
        let iNotes = idxOf("notes")

        // Rebuild instruments from CSV.
        var instMap: [String: Instrument] = [:]
        var instOrder: [String] = []

        for row in dataRows {
            guard row.count > max(iInst, iVar, iLabel, iType) else { continue }
            let instName = row[iInst]
            let varName = row[iVar]
            let label = row[iLabel]
            guard let type = FieldType(rawValue: row[iType]) else { continue }
            var field = Field(variableName: varName, label: label, type: type)
            if let i = iReq, i < row.count { field.required = row[i].lowercased().hasPrefix("y") }
            if let i = iChoices, i < row.count, !row[i].isEmpty, type.usesChoices {
                field.choices = row[i].components(separatedBy: "|").compactMap { raw in
                    let parts = raw.split(separator: ",", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                    if parts.count == 2 { return Choice(code: parts[0], label: parts[1]) }
                    return nil
                }
            }
            if let i = iMin, i < row.count { field.minValue = row[i] }
            if let i = iMax, i < row.count { field.maxValue = row[i] }
            if let i = iLogic, i < row.count { field.branchingLogic = row[i] }
            if let i = iNotes, i < row.count { field.notes = row[i] }

            if instMap[instName] == nil {
                instMap[instName] = Instrument(name: instName)
                instOrder.append(instName)
            }
            instMap[instName]?.fields.append(field)
        }
        project.instruments = instOrder.compactMap { instMap[$0] }
    }

    // MARK: - Low-level CSV

    static func escape(_ s: String) -> String {
        if s.contains(",") || s.contains("\"") || s.contains("\n") {
            return "\"\(s.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return s
    }

    /// RFC4180-ish parser: handles quoted fields, escaped quotes, embedded newlines.
    static func parseCSV(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var i = text.startIndex
        while i < text.endIndex {
            let c = text[i]
            if inQuotes {
                if c == "\"" {
                    let next = text.index(after: i)
                    if next < text.endIndex, text[next] == "\"" {
                        field.append("\""); i = text.index(after: next); continue
                    } else {
                        inQuotes = false; i = next; continue
                    }
                } else {
                    field.append(c); i = text.index(after: i); continue
                }
            } else {
                if c == "\"" { inQuotes = true; i = text.index(after: i); continue }
                if c == "," { row.append(field); field = ""; i = text.index(after: i); continue }
                if c == "\n" || c == "\r" {
                    row.append(field); rows.append(row); row = []; field = ""
                    // handle CRLF: if this is CR and the next char is LF, skip the LF
                    if c == "\r" {
                        let next = text.index(after: i)
                        if next < text.endIndex, text[next] == "\n" {
                            i = text.index(after: next); continue
                        }
                    }
                    i = text.index(after: i); continue
                }
                field.append(c); i = text.index(after: i)
            }
        }
        if !field.isEmpty || !row.isEmpty {
            row.append(field); rows.append(row)
        }
        // drop trailing empty rows
        return rows.filter { !($0.count == 1 && $0[0].isEmpty) }
    }
}
