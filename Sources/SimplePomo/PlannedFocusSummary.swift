import SwiftUI

/// Planned focus load for a set of planned tasks (usually one week, one area).
struct PlannedFocus: Equatable {
    var pomodoros = 0
    /// Sum of estimate × focus length for every planned task.
    var plannedMinutes: Double = 0
    /// Focus time already logged against those tasks.
    var loggedMinutes: Double = 0
    /// Planned time still to do (completed tasks count as zero).
    var remainingMinutes: Double = 0
}

extension Calendar {
    /// The whole calendar week (first weekday through the last second of day 7) containing `date`.
    func weekRange(containing date: Date) -> ClosedRange<Date> {
        let start = dateInterval(of: .weekOfYear, for: date)?.start ?? startOfDay(for: date)
        let end = self.date(byAdding: .day, value: 7, to: start)!.addingTimeInterval(-1)
        return start...end
    }
}

enum FocusDuration {
    /// Compact duration like `45m`, `2h`, `3h20m`.
    static func short(_ minutes: Double) -> String {
        let total = Int(minutes.rounded())
        if total < 60 { return "\(total)m" }
        let h = total / 60, m = total % 60
        return m == 0 ? "\(h)h" : "\(h)h\(m)m"
    }

    /// `Dec 7 – Dec 13` for a week range.
    static func weekLabel(_ week: ClosedRange<Date>) -> String {
        let fmt = Date.FormatStyle().month(.abbreviated).day()
        return "\(week.lowerBound.formatted(fmt)) – \(week.upperBound.formatted(fmt))"
    }
}

extension LifeArea {
    /// "Work + Personal", derived so a new area shows up automatically.
    static var allAreasLabel: String { allCases.map(\.label).joined(separator: " + ") }
}

/// "How full is this week?" readout for the Plan screen: one row per scope
/// (e.g. the active area, then all areas). Pass `adding` to preview the effect
/// of a task that's being drafted; it applies to every row. Rows with a weekly
/// target also show how much planned time still fits.
/// Uses semantic colors: force `.colorScheme(.dark)` on dark glass cards.
struct PlannedFocusSummary: View {
    struct Row: Identifiable {
        let label: String
        let focus: PlannedFocus
        /// Weekly focus target in minutes, when one is set.
        var target: Double? = nil
        var id: String { label }
    }

    let title: String
    let rows: [Row]
    var adding: Double = 0

    /// True when there's anything to say: planned work, or a target to fill.
    var hasPlansOrTargets: Bool { rows.contains { $0.focus.pomodoros > 0 || $0.target != nil } }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: "gauge.with.dots.needle.50percent")
                Text(title)
            }
            .foregroundStyle(.secondary)
            ForEach(rows) { row in
                rowView(row)
            }
            if let first = rows.first, first.target == nil {
                HStack(spacing: 4) {
                    Text("No weekly target for \(first.label).")
                        .foregroundStyle(.secondary)
                    SettingsLink { Text("Set one…") }
                        .buttonStyle(.link)
                }
            }
        }
        .font(.caption.monospacedDigit())
        .accessibilityElement(children: .combine)
    }

    private func rowView(_ row: Row) -> some View {
        let focus = row.focus
        let isOverAfterAdding = row.target.map { focus.plannedMinutes + adding > $0 } ?? false
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Text(row.label)
                    .fontWeight(.medium)
                    .foregroundStyle(.secondary)
                    .frame(width: 110, alignment: .leading)
                stat(FocusDuration.short(focus.plannedMinutes), "planned")
                dot
                stat("\(focus.pomodoros)", focus.pomodoros == 1 ? "pomo" : "pomos")
                dot
                stat(FocusDuration.short(focus.loggedMinutes), "logged")
                dot
                stat(FocusDuration.short(focus.remainingMinutes), "left")
                Spacer(minLength: 8)
                if adding > 0 {
                    Text("+\(FocusDuration.short(adding)) → \(FocusDuration.short(focus.plannedMinutes + adding))")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(isOverAfterAdding ? Color.orange : Color.primary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill((isOverAfterAdding ? Color.orange : Color.primary).opacity(0.15)))
                        .help(isOverAfterAdding
                              ? "Adding this task puts \(row.label) over its weekly target"
                              : "\(row.label) planned focus for this week once you add this task")
                }
            }
            if let target = row.target {
                capacity(planned: focus.plannedMinutes, target: target)
                    .padding(.leading, 118)
            }
        }
    }

    /// Thin planned-vs-target bar with "of 20h · 6h free" (or "2h over").
    private func capacity(planned: Double, target: Double) -> some View {
        let free = target - planned
        let isOver = free < 0
        return HStack(spacing: 8) {
            ProgressView(value: min(planned, target), total: target)
                .tint(isOver ? .orange : .green)
                .frame(maxWidth: 160)
            Text("of \(FocusDuration.short(target)) · \(FocusDuration.short(abs(free))) \(isOver ? "over" : "free")")
                .foregroundStyle(isOver ? Color.orange : Color.secondary)
        }
    }

    private var dot: some View {
        Text("·").foregroundStyle(.tertiary)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        HStack(spacing: 3) {
            Text(value).fontWeight(.semibold).foregroundStyle(.primary)
            Text(label).foregroundStyle(.secondary)
        }
    }
}
