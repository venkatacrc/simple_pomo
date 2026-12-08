import SwiftUI

/// Toggle chips for every day from `start` to `end`. Tapping a chip skips or
/// re-adds that day. At least one day always stays picked.
/// Tracks *skipped* days so the default (every day) needs no syncing when the
/// range changes. Uses semantic colors: force `.colorScheme(.dark)` on dark cards.
struct PlanDayPicker: View {
    let start: Date
    let end: Date
    @Binding var skipped: Set<Date>

    private var days: [Date] {
        let cal = Calendar.current
        return PomoTask.days(in: cal.startOfDay(for: min(start, end))...cal.startOfDay(for: max(start, end)))
    }

    var body: some View {
        let days = days
        let pickedCount = days.filter { !skipped.contains($0) }.count
        VStack(alignment: .leading, spacing: 4) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 38, maximum: 44), spacing: 6)], alignment: .leading, spacing: 6) {
                ForEach(days, id: \.self) { day in
                    chip(day, isPicked: !skipped.contains(day), isLastPicked: pickedCount == 1)
                }
            }
            Text("\(pickedCount) of \(days.count) days · tap a day to skip it")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func chip(_ day: Date, isPicked: Bool, isLastPicked: Bool) -> some View {
        Button {
            if isPicked { skipped.insert(day) } else { skipped.remove(day) }
        } label: {
            VStack(spacing: 1) {
                Text(day.formatted(.dateTime.weekday(.narrow)))
                    .font(.caption2)
                Text(day.formatted(.dateTime.day()))
                    .font(.callout.weight(.semibold).monospacedDigit())
            }
            .frame(width: 38, height: 36)
            .foregroundStyle(isPicked ? Color.white : Color.primary)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isPicked ? Color.accentColor.opacity(0.85) : Color.primary.opacity(0.08))
            )
        }
        .buttonStyle(.plain)
        .disabled(isPicked && isLastPicked)
        .help(isPicked && isLastPicked ? "At least one day stays planned" : (isPicked ? "Skip this day" : "Plan this day"))
        .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
        .accessibilityValue(isPicked ? "Planned" : "Skipped")
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}
