import Foundation

enum FieldType: String, Codable, CaseIterable, Identifiable {
    case text
    case notes
    case integer
    case decimal
    case date
    case yesno
    case truefalse
    case dropdown
    case radio
    case checkbox

    var id: String { rawValue }

    var label: String {
        switch self {
        case .text: return "Text"
        case .notes: return "Notes (multi-line)"
        case .integer: return "Integer"
        case .decimal: return "Decimal"
        case .date: return "Date (Y-M-D)"
        case .yesno: return "Yes / No"
        case .truefalse: return "True / False"
        case .dropdown: return "Dropdown"
        case .radio: return "Radio"
        case .checkbox: return "Checkbox (multi)"
        }
    }

    var usesChoices: Bool {
        switch self {
        case .dropdown, .radio, .checkbox: return true
        default: return false
        }
    }
}

struct Choice: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var code: String
    var label: String

    enum CodingKeys: String, CodingKey { case id, code, label }
}

struct Field: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var variableName: String           // unique within instrument, e.g. "age"
    var label: String                  // human-facing prompt
    var type: FieldType
    var required: Bool = false
    var choices: [Choice] = []         // for dropdown/radio/checkbox
    var minValue: String = ""          // numeric/date bounds (string for flexibility)
    var maxValue: String = ""
    var branchingLogic: String = ""    // e.g. [age] > 18
    var notes: String = ""             // designer-only notes
}

struct Instrument: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String                   // "Demographics"
    var fields: [Field] = []
}

struct Project: Codable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var createdAt: Date = Date()
    var modifiedAt: Date = Date()
    var instruments: [Instrument] = []
    var records: [Record] = []
    var recordIdField: String = "record_id"
}

struct Record: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var recordId: String                       // human ID, e.g. "001"
    // values keyed by "<instrumentName>.<variableName>"
    var values: [String: String] = [:]
    var createdAt: Date = Date()
    var modifiedAt: Date = Date()
}

extension Record {
    static func key(_ instrument: String, _ variable: String) -> String {
        "\(instrument).\(variable)"
    }
}
