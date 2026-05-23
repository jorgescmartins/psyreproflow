# PsyReproFlow (Mac)

A native macOS app inspired by [REDCap](https://projectredcap.org/). Single-user, local-only. This is a first MVP — it covers the most common REDCap workflow (design instruments → enter records → import/export CSV) but is not a feature-complete clone.

## What works

- **Projects** — multiple projects stored locally as JSON under `~/Library/Application Support/PsyReproFlow/projects.json`
- **Instrument designer** — add instruments, add/reorder fields, set:
  - field types: text, notes, integer, decimal, date (ISO), yes/no, true/false, dropdown, radio, checkbox (multi)
  - required flag, min/max bounds
  - choices (code + label) for dropdown/radio/checkbox
  - branching logic (e.g. `[age] > 18 and [sex] = "f"`)
- **Data entry** — record list per project, instrument switcher, live branching logic, validation (required, numeric, date, range)
- **Records table** — sortable rough table view with search across record IDs and values
- **CSV import/export** for both records and the data dictionary (REDCap-style choice encoding: `1, Yes | 2, No`)

## What's *not* in this MVP

(Things REDCap has that this app does not yet do:)

- Longitudinal projects (arms/events) and repeating instruments
- Surveys (public links, invitations, queue, ASIs)
- User accounts, roles, DAGs, e-consent, signatures
- API, mobile sync, PDF auto-archive
- Reports, stats & charts, data quality rules
- Audit logging, record locking, double-data-entry
- File-upload field type
- SPSS / SAS / R / Stata export

Storage is a single JSON file. Suitable for small/medium studies; not transactional and not multi-user.

## Requirements

- macOS 13 Ventura or later
- Xcode 15 or later (Swift 5.9)

## Build & run

```bash
cd macos/PsyReproFlow
open Package.swift          # opens in Xcode as a Mac app target
# then Cmd-R to build & run
```

Or from the command line:

```bash
swift run
```

> Note: this project was committed from a Linux container with no Swift toolchain available, so it has not been compiled before first checkout. If you hit a compile error, please report it — the source is small and easy to fix.

## Project layout

```
Sources/PsyReproFlow/
  App.swift                  – @main + menu commands
  Models/Models.swift        – Project, Instrument, Field, Choice, Record, FieldType
  Storage/ProjectStore.swift – JSON persistence, save/import/export panels
  Logic/BranchingLogic.swift – REDCap-style expression evaluator
  Logic/CSV.swift            – RFC4180-ish parser, records & dictionary I/O
  Views/ContentView.swift    – root window, project sidebar
  Views/InstrumentDesignerView.swift
  Views/DataEntryView.swift
  Views/RecordListView.swift
```
