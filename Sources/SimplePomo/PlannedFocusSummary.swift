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

/// One-line "how full is this week?" readout for the Plan screen. Pass
/// `adding` to preview the effect of a task that's being drafted.
/// Uses semantic colors: force `.colorScheme(.dark)` on dark glass cards.
struct PlannedFocusSummary: View {
    let title: String
    let focus: PlannedFocus
    var adding: Double = 0

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "gauge.with.dots.needle.50percent")
                .foregroundStyle(.secondary)
            Text(title)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            stat(FocusDuration.short(focus.plannedMinutes), "planned")
            dot
            stat("\(focus.pomodoros)", focus.pomodoros == 1 ? "pomo" : "pomos")
            dot
            stat(FocusDuration.short(focus.loggedMinutes), "logged")
            dot
            stat(FocusDuration.short(focus.remainingMinutes), "left")
            if adding > 0 {
                Text("+\(FocusDuration.short(adding)) → \(FocusDuration.short(focus.plannedMinutes + adding))")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.primary.opacity(0.15)))
                    .help("Planned focus for this week once you add this task")
            }
        }
        .font(.caption.monospacedDigit())
        .accessibilityElement(children: .combine)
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
