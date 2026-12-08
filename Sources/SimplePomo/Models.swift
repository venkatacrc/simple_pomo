import Foundation
import SwiftUI

// MARK: - Phase

enum Phase: String, Codable, CaseIterable, Identifiable {
    case focus
    case shortBreak
    case longBreak

    var id: String { rawValue }

    var title: String {
        switch self {
        case .focus: return "Pomodoro"
        case .shortBreak: return "Short Break"
        case .longBreak: return "Long Break"
        }
    }

    var tint: Color {
        switch self {
        case .focus: return Color(red: 0.86, green: 0.31, blue: 0.31)        // tomato
        case .shortBreak: return Color(red: 0.27, green: 0.62, blue: 0.55)   // teal
        case .longBreak: return Color(red: 0.30, green: 0.47, blue: 0.74)    // ocean
        }
    }

    var accentBackground: Color {
        switch self {
        case .focus: return Color(red: 0.74, green: 0.27, blue: 0.27)
        case .shortBreak: return Color(red: 0.23, green: 0.52, blue: 0.47)
        case .longBreak: return Color(red: 0.25, green: 0.40, blue: 0.62)
        }
    }
}

// MARK: - Task note (append-only)

/// One dated note on a task. Entries are never overwritten — new session notes
/// are always appended so multi-day work keeps a full history.
struct TaskNoteEntry: Identifiable, Codable, Equatable, Hashable {
    var id: UUID = UUID()
    var text: String
    var createdAt: Date = Date()
}

// MARK: - Work vs Personal

/// The two lanes a task, plan, and focus session belong to.
/// Existing tasks without this field are placed by category name
/// (Personal, Reading, Health, and similar → Personal; everything else → Work).
enum LifeArea: String, Codable, CaseIterable, Identifiable {
    case work, personal

    var id: String { rawValue }
    var label: String {
        switch self {
        case .work: return "Work"
        case .personal: return "Personal"
        }
    }

    private static let personalNames: Set<String> = [
        "personal", "reading", "health", "home", "family", "hobby", "life", "errands", "fitness"
    ]

    static func inferred(from category: String) -> LifeArea {
        let key = category.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return personalNames.contains(key) ? .personal : .work
    }
}

// MARK: - Task

struct PomoTask: Identifiable, Codable, Equatable, Hashable {
    var id: UUID = UUID()
    var title: String
    var category: String
    /// Work or Personal. Separate from the finer category tag.
    var area: LifeArea = .work
    var estimatedPomodoros: Int = 1
    var completedPomodoros: Int = 0
    /// Legacy flat notes string. Kept in sync with `noteEntries` for older
    /// report/PDF paths. Prefer `noteEntries` / `notesLog` for new code.
    var notes: String = ""
    /// Append-only session notes with timestamps.
    var noteEntries: [TaskNoteEntry] = []
    var isCompleted: Bool = false
    var isArchived: Bool = false
    var createdAt: Date = Date()
    /// First calendar day this task is planned for (inclusive).
    var plannedFor: Date? = nil
    /// Last calendar day this task is planned for (inclusive). `nil` means
    /// a single-day plan on `plannedFor` only.
    var plannedUntil: Date? = nil
    /// True when the user explicitly added this to their plan (vs. ad-hoc focus).
    var isPlanned: Bool = false
    /// Set when another app handed this task over (e.g. `coach:<step>`), so it can find it again.
    var ref: String? = nil
    /// Optional timer preset selected for this task (e.g. when planning).
    /// `nil` means keep whatever timer durations are currently active.
    var timerPreset: TimerPreset? = nil
    /// Specific days picked inside `plannedFor...plannedUntil` (start of day).
    /// Empty means every day in the span, which keeps older plans working.
    var plannedDays: [Date] = []
    /// Days marked "done for the day" on a multi-day plan (start of day), even
    /// if pomodoros remain on the task overall.
    var completedDays: [Date] = []

    /// Inclusive day span for planning. Single-day tasks return one date.
    var plannedDayRange: ClosedRange<Date>? {
        guard isPlanned, let start = plannedFor.map({ Calendar.current.startOfDay(for: $0) }) else {
            return nil
        }
        let end = Calendar.current.startOfDay(for: plannedUntil ?? start)
        return start <= end ? start...end : end...start
    }

    func isPlanned(on day: Date) -> Bool {
        let d = Calendar.current.startOfDay(for: day)
        return plannedDayList.contains(d)
    }

    /// Every planned calendar day (start of day), oldest first.
    var plannedDayList: [Date] {
        guard let range = plannedDayRange else { return [] }
        let span = Self.days(in: range)
        guard !plannedDays.isEmpty else { return span }
        let picked = Set(plannedDays.map { Calendar.current.startOfDay(for: $0) })
        return span.filter(picked.contains)
    }

    var isMultiDay: Bool { plannedDayList.count > 1 }

    /// True when any planned day falls inside `range` (e.g. a week).
    func isPlanned(within range: ClosedRange<Date>) -> Bool {
        plannedDayList.contains { range.contains($0) }
    }

    func isDayDone(_ day: Date) -> Bool {
        completedDays.contains { Calendar.current.isDate($0, inSameDayAs: day) }
    }

    /// Finished for planning purposes: completed outright, or every planned day
    /// was marked done (even if pomodoros remain).
    var isPlanFinished: Bool {
        let days = plannedDayList
        return isCompleted || (!days.isEmpty && days.allSatisfy(isDayDone))
    }

    /// Plan the task on every day from `start` to `end` except `skipped`
    /// (start-of-day dates). Skipping every day falls back to the whole span.
    mutating func setPlan(from start: Date, until end: Date, skipping skipped: Set<Date> = []) {
        let cal = Calendar.current
        let span = Self.days(in: cal.startOfDay(for: min(start, end))...cal.startOfDay(for: max(start, end)))
        let picked = span.filter { !skipped.contains($0) }
        let kept = picked.isEmpty ? span : picked
        guard let first = kept.first, let last = kept.last else { return }
        isPlanned = true
        plannedFor = first
        plannedUntil = first == last ? nil : last  // single-day stays compact in storage
        // Only store explicit days when there are gaps; a full span is implied.
        plannedDays = kept.count == Self.days(in: first...last).count ? [] : kept
        completedDays = completedDays.filter { day in kept.contains { cal.isDate($0, inSameDayAs: day) } }
    }

    mutating func setDayDone(_ done: Bool, on day: Date) {
        let d = Calendar.current.startOfDay(for: day)
        completedDays.removeAll { Calendar.current.isDate($0, inSameDayAs: d) }
        if done { completedDays.append(d) }
    }

    mutating func clearPlan() {
        isPlanned = false
        plannedFor = nil
        plannedUntil = nil
        plannedDays = []
        completedDays = []
    }

    /// Inclusive list of start-of-day dates in `range`.
    static func days(in range: ClosedRange<Date>) -> [Date] {
        let cal = Calendar.current
        var days: [Date] = []
        var day = cal.startOfDay(for: range.lowerBound)
        while day <= range.upperBound {
            days.append(day)
            guard let next = cal.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return days
    }

    /// True while the planned window has not ended yet (today is on or before
    /// the last planned day). Those tasks are still ahead, not missed.
    func planWindowIsStillOpen(asOf date: Date = Date()) -> Bool {
        guard let end = plannedDayRange?.upperBound else { return false }
        let cal = Calendar.current
        return cal.startOfDay(for: end) >= cal.startOfDay(for: date)
    }

    /// Focus time this task is expected to take: estimate × its timer's focus
    /// length (or the currently active focus length when no preset is set).
    func plannedFocusMinutes(defaultFocusMinutes: Int) -> Int {
        Self.plannedFocusMinutes(estimate: estimatedPomodoros, preset: timerPreset, defaultFocusMinutes: defaultFocusMinutes)
    }

    /// Same math for a task that's still being drafted.
    static func plannedFocusMinutes(estimate: Int, preset: TimerPreset?, defaultFocusMinutes: Int) -> Int {
        estimate * (preset?.focusMinutes ?? defaultFocusMinutes)
    }

    /// Human-readable log used by Reports and PDF export.
    var notesLog: String {
        let entries = orderedNoteEntries
        if entries.isEmpty { return notes }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return entries.map { "[\(formatter.string(from: $0.createdAt))] \($0.text)" }
            .joined(separator: "\n")
    }

    var orderedNoteEntries: [TaskNoteEntry] {
        noteEntries.sorted { $0.createdAt < $1.createdAt }
    }

    /// Append a new dated note. Never replaces earlier entries.
    mutating func appendNote(_ text: String, at date: Date = Date()) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        noteEntries.append(TaskNoteEntry(text: trimmed, createdAt: date))
        notes = notesLog
    }

    /// If we only have the legacy `notes` string, seed a single entry once so
    /// history is preserved going forward.
    mutating func migrateLegacyNotesIfNeeded() {
        guard noteEntries.isEmpty else { return }
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        noteEntries = [TaskNoteEntry(text: trimmed, createdAt: createdAt)]
    }
}

extension PomoTask {
    private enum CodingKeys: String, CodingKey {
        case id, title, category, area, estimatedPomodoros, completedPomodoros
        case notes, noteEntries, isCompleted, isArchived, createdAt
        case plannedFor, plannedUntil, isPlanned, ref, timerPreset
        case plannedDays, completedDays
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        category = try c.decode(String.self, forKey: .category)
        area = try c.decodeIfPresent(LifeArea.self, forKey: .area) ?? LifeArea.inferred(from: category)
        estimatedPomodoros = try c.decodeIfPresent(Int.self, forKey: .estimatedPomodoros) ?? 1
        completedPomodoros = try c.decodeIfPresent(Int.self, forKey: .completedPomodoros) ?? 0
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        noteEntries = try c.decodeIfPresent([TaskNoteEntry].self, forKey: .noteEntries) ?? []
        isCompleted = try c.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false
        isArchived = try c.decodeIfPresent(Bool.self, forKey: .isArchived) ?? false
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        plannedFor = try c.decodeIfPresent(Date.self, forKey: .plannedFor)
        plannedUntil = try c.decodeIfPresent(Date.self, forKey: .plannedUntil)
        isPlanned = try c.decodeIfPresent(Bool.self, forKey: .isPlanned) ?? false
        ref = try c.decodeIfPresent(String.self, forKey: .ref)
        timerPreset = try c.decodeIfPresent(String.self, forKey: .timerPreset).flatMap(TimerPreset.init(rawValue:))
        plannedDays = try c.decodeIfPresent([Date].self, forKey: .plannedDays) ?? []
        completedDays = try c.decodeIfPresent([Date].self, forKey: .completedDays) ?? []
        migrateLegacyNotesIfNeeded()
    }
}

// MARK: - Session record

struct PomoSession: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var taskId: UUID?
    var taskTitle: String
    var category: String
    var area: LifeArea = .work
    var phase: Phase
    var startedAt: Date
    var endedAt: Date
    /// True when this entry was typed in by hand (e.g. logging work from
    /// earlier in the day or week) rather than produced by a live timer run.
    var isManual: Bool = false

    var durationSeconds: Int {
        max(0, Int(endedAt.timeIntervalSince(startedAt)))
    }

    var durationMinutes: Double {
        Double(durationSeconds) / 60.0
    }

    /// Convenience constructor for manually-logged work: pick a date and a
    /// duration in minutes rather than start/end timestamps.
    static func manual(title: String, category: String, date: Date, minutes: Int, area: LifeArea? = nil) -> PomoSession {
        PomoSession(
            taskId: nil,
            taskTitle: title,
            category: category,
            area: area ?? LifeArea.inferred(from: category),
            phase: .focus,
            startedAt: date,
            endedAt: date.addingTimeInterval(TimeInterval(minutes * 60)),
            isManual: true
        )
    }
}

extension PomoSession {
    private enum CodingKeys: String, CodingKey {
        case id, taskId, taskTitle, category, area, phase, startedAt, endedAt, isManual
    }

    /// Store files written before `isManual` existed don't contain the key.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        taskId = try c.decodeIfPresent(UUID.self, forKey: .taskId)
        taskTitle = try c.decode(String.self, forKey: .taskTitle)
        category = try c.decode(String.self, forKey: .category)
        area = try c.decodeIfPresent(LifeArea.self, forKey: .area) ?? LifeArea.inferred(from: category)
        phase = try c.decode(Phase.self, forKey: .phase)
        startedAt = try c.decode(Date.self, forKey: .startedAt)
        endedAt = try c.decode(Date.self, forKey: .endedAt)
        isManual = try c.decodeIfPresent(Bool.self, forKey: .isManual) ?? false
    }
}

// MARK: - Timer presets

/// Named focus/break duration combos users can switch between with one tap.
enum TimerPreset: String, CaseIterable, Identifiable, Codable {
    case micro       // 5 / 1
    case sprint      // 10 / 2
    case short       // 15 / 3
    case focus       // 20 / 5
    case classic     // 25 / 5
    case halfHour    // 30 / 5
    case power       // 40 / 8
    case threeQuarter // 45 / 10
    case extended    // 50 / 10
    case hour        // 60 / 10
    case long        // 75 / 15
    case deepWork    // 90 / 20
    case marathon    // 120 / 25

    var id: String { rawValue }

    var title: String {
        switch self {
        case .micro: return "Micro"
        case .sprint: return "Sprint"
        case .short: return "Short"
        case .focus: return "Focus"
        case .classic: return "Classic"
        case .halfHour: return "Half Hour"
        case .power: return "Power"
        case .threeQuarter: return "¾ Hour"
        case .extended: return "Extended"
        case .hour: return "Hour"
        case .long: return "Long"
        case .deepWork: return "Deep Work"
        case .marathon: return "Marathon"
        }
    }

    var subtitle: String {
        "\(focusMinutes)/\(shortBreakMinutes)"
    }

    var symbol: String {
        switch self {
        case .micro: return "flame.fill"
        case .sprint: return "bolt.fill"
        case .short: return "hare.fill"
        case .focus: return "eye.fill"
        case .classic: return "timer"
        case .halfHour: return "clock.fill"
        case .power: return "bolt.circle.fill"
        case .threeQuarter: return "gauge.with.dots.needle.67percent"
        case .extended: return "hourglass"
        case .hour: return "clock.badge.checkmark"
        case .long: return "figure.walk"
        case .deepWork: return "brain.head.profile"
        case .marathon: return "tortoise.fill"
        }
    }

    var focusMinutes: Int {
        switch self {
        case .micro: return 5
        case .sprint: return 10
        case .short: return 15
        case .focus: return 20
        case .classic: return 25
        case .halfHour: return 30
        case .power: return 40
        case .threeQuarter: return 45
        case .extended: return 50
        case .hour: return 60
        case .long: return 75
        case .deepWork: return 90
        case .marathon: return 120
        }
    }

    var shortBreakMinutes: Int {
        switch self {
        case .micro: return 1
        case .sprint: return 2
        case .short: return 3
        case .focus: return 5
        case .classic: return 5
        case .halfHour: return 5
        case .power: return 8
        case .threeQuarter: return 10
        case .extended: return 10
        case .hour: return 10
        case .long: return 15
        case .deepWork: return 20
        case .marathon: return 25
        }
    }

    var longBreakMinutes: Int {
        switch self {
        case .micro: return 5
        case .sprint: return 10
        case .short: return 10
        case .focus: return 15
        case .classic: return 15
        case .halfHour: return 15
        case .power: return 20
        case .threeQuarter: return 20
        case .extended: return 20
        case .hour: return 20
        case .long: return 25
        case .deepWork: return 30
        case .marathon: return 40
        }
    }
}

// MARK: - Settings

struct AppSettings: Equatable {
    var focusMinutes: Int = 25
    var shortBreakMinutes: Int = 5
    var longBreakMinutes: Int = 15
    var longBreakEvery: Int = 4
    var autoStartBreaks: Bool = true
    var autoStartPomodoros: Bool = false
    var playSound: Bool = true
    var soundName: String = "Glass"
    var workCategories: [String] = ["Work", "Study", "Side Project"]
    var personalCategories: [String] = ["Personal", "Reading", "Health"]
    /// Which lane the app is showing. Tasks, plans, focus lists, and reports follow this.
    var activeArea: LifeArea = .work
    /// Weekly focus target per area, in minutes. 0 means no target.
    var workWeeklyTargetMinutes: Int = 0
    var personalWeeklyTargetMinutes: Int = 0

    func weeklyTargetMinutes(for area: LifeArea) -> Int {
        area == .work ? workWeeklyTargetMinutes : personalWeeklyTargetMinutes
    }

    mutating func setWeeklyTargetMinutes(_ minutes: Int, for area: LifeArea) {
        let clamped = max(0, minutes)
        switch area {
        case .work: workWeeklyTargetMinutes = clamped
        case .personal: personalWeeklyTargetMinutes = clamped
        }
    }

    /// Sum of the area targets, but only when every area has one: otherwise the
    /// total would be compared against planned time it doesn't cover.
    var totalWeeklyTargetMinutes: Int? {
        let targets = LifeArea.allCases.map(weeklyTargetMinutes(for:))
        return targets.contains(0) ? nil : targets.reduce(0, +)
    }

    func categories(for area: LifeArea) -> [String] {
        let list = area == .work ? workCategories : personalCategories
        return list.isEmpty ? [area.label] : list
    }

    mutating func addCategory(_ raw: String, to area: LifeArea) {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        switch area {
        case .work:
            if !workCategories.contains(name) { workCategories.append(name) }
            personalCategories.removeAll { $0 == name }
        case .personal:
            if !personalCategories.contains(name) { personalCategories.append(name) }
            workCategories.removeAll { $0 == name }
        }
    }

    mutating func removeCategory(_ name: String, from area: LifeArea) {
        switch area {
        case .work: workCategories.removeAll { $0 == name }
        case .personal: personalCategories.removeAll { $0 == name }
        }
    }

    func minutes(for phase: Phase) -> Int {
        switch phase {
        case .focus: return focusMinutes
        case .shortBreak: return shortBreakMinutes
        case .longBreak: return longBreakMinutes
        }
    }

    /// The preset matching the current durations, if any (used to highlight
    /// the active choice in the UI). `nil` means the user has custom values.
    var activePreset: TimerPreset? {
        TimerPreset.allCases.first {
            $0.focusMinutes == focusMinutes &&
            $0.shortBreakMinutes == shortBreakMinutes &&
            $0.longBreakMinutes == longBreakMinutes
        }
    }

    mutating func apply(_ preset: TimerPreset) {
        focusMinutes = preset.focusMinutes
        shortBreakMinutes = preset.shortBreakMinutes
        longBreakMinutes = preset.longBreakMinutes
    }
}

extension AppSettings: Codable {
    private enum CodingKeys: String, CodingKey {
        case focusMinutes, shortBreakMinutes, longBreakMinutes, longBreakEvery
        case autoStartBreaks, autoStartPomodoros, playSound, soundName
        case categories, workCategories, personalCategories, activeArea
        case workWeeklyTargetMinutes, personalWeeklyTargetMinutes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        focusMinutes = try c.decodeIfPresent(Int.self, forKey: .focusMinutes) ?? 25
        shortBreakMinutes = try c.decodeIfPresent(Int.self, forKey: .shortBreakMinutes) ?? 5
        longBreakMinutes = try c.decodeIfPresent(Int.self, forKey: .longBreakMinutes) ?? 15
        longBreakEvery = try c.decodeIfPresent(Int.self, forKey: .longBreakEvery) ?? 4
        autoStartBreaks = try c.decodeIfPresent(Bool.self, forKey: .autoStartBreaks) ?? true
        autoStartPomodoros = try c.decodeIfPresent(Bool.self, forKey: .autoStartPomodoros) ?? false
        playSound = try c.decodeIfPresent(Bool.self, forKey: .playSound) ?? true
        soundName = try c.decodeIfPresent(String.self, forKey: .soundName) ?? "Glass"
        activeArea = try c.decodeIfPresent(LifeArea.self, forKey: .activeArea) ?? .work
        workWeeklyTargetMinutes = max(0, try c.decodeIfPresent(Int.self, forKey: .workWeeklyTargetMinutes) ?? 0)
        personalWeeklyTargetMinutes = max(0, try c.decodeIfPresent(Int.self, forKey: .personalWeeklyTargetMinutes) ?? 0)

        let storedWork = try c.decodeIfPresent([String].self, forKey: .workCategories)
        let storedPersonal = try c.decodeIfPresent([String].self, forKey: .personalCategories)
        if storedWork == nil && storedPersonal == nil {
            let legacy = try c.decodeIfPresent([String].self, forKey: .categories)
                ?? ["Work", "Study", "Personal", "Reading", "Side Project"]
            workCategories = legacy.filter { LifeArea.inferred(from: $0) == .work }
            personalCategories = legacy.filter { LifeArea.inferred(from: $0) == .personal }
            if workCategories.isEmpty { workCategories = ["Work"] }
            if personalCategories.isEmpty { personalCategories = ["Personal"] }
        } else {
            workCategories = storedWork ?? ["Work", "Study", "Side Project"]
            personalCategories = storedPersonal ?? ["Personal", "Reading", "Health"]
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(focusMinutes, forKey: .focusMinutes)
        try c.encode(shortBreakMinutes, forKey: .shortBreakMinutes)
        try c.encode(longBreakMinutes, forKey: .longBreakMinutes)
        try c.encode(longBreakEvery, forKey: .longBreakEvery)
        try c.encode(autoStartBreaks, forKey: .autoStartBreaks)
        try c.encode(autoStartPomodoros, forKey: .autoStartPomodoros)
        try c.encode(playSound, forKey: .playSound)
        try c.encode(soundName, forKey: .soundName)
        try c.encode(workCategories, forKey: .workCategories)
        try c.encode(personalCategories, forKey: .personalCategories)
        try c.encode(activeArea, forKey: .activeArea)
        try c.encode(workWeeklyTargetMinutes, forKey: .workWeeklyTargetMinutes)
        try c.encode(personalWeeklyTargetMinutes, forKey: .personalWeeklyTargetMinutes)
    }
}

// MARK: - Persistence container

struct StoreData: Codable {
    var tasks: [PomoTask] = []
    var sessions: [PomoSession] = []
    var settings: AppSettings = AppSettings()
}
