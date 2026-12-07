import SwiftUI

/// "This week" effort per category for the area being shown, so you can see at a
/// glance where the week's focus time is going without opening Reports.
struct WeeklyEffortCard: View {
    @EnvironmentObject var store: DataStore

    private struct Row: Identifiable {
        let name: String
        let minutes: Double
        let sessions: Int
        var id: String { name }
    }

    private var week: ClosedRange<Date> {
        Calendar.current.weekRange(containing: Date())
    }

    private func minutes(in area: LifeArea) -> Double {
        let r = week
        return store.sessions
            .filter { $0.phase == .focus && $0.area == area && r.contains($0.startedAt) }
            .reduce(0) { $0 + $1.durationMinutes }
    }

    private func rows(for area: LifeArea) -> [Row] {
        let r = week
        let mine = store.sessions.filter { $0.phase == .focus && $0.area == area && r.contains($0.startedAt) }
        var byCategory: [String: (Double, Int)] = [:]
        for s in mine {
            let key = s.category.isEmpty ? "Uncategorized" : s.category
            let cur = byCategory[key] ?? (0, 0)
            byCategory[key] = (cur.0 + s.durationMinutes, cur.1 + 1)
        }
        // Defined categories always appear (even at zero) so gaps in the week are visible.
        var names = store.settings.categories(for: area)
        for extra in byCategory.keys where !names.contains(extra) { names.append(extra) }
        return names
            .map { Row(name: $0, minutes: byCategory[$0]?.0 ?? 0, sessions: byCategory[$0]?.1 ?? 0) }
            .sorted { ($0.minutes, $1.name) > ($1.minutes, $0.name) }
    }

    var body: some View {
        let area = store.settings.activeArea
        let other: LifeArea = area == .work ? .personal : .work
        let list = rows(for: area)
        let total = list.reduce(0) { $0 + $1.minutes }
        let count = list.reduce(0) { $0 + $1.sessions }
        let maxMinutes = max(1, list.map(\.minutes).max() ?? 1)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("This week · \(area.label)")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(FocusDuration.weekLabel(week))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
                Text("\(FocusDuration.short(total)) · \(count) 🍅")
                    .font(.callout.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white)
            }

            VStack(spacing: 7) {
                ForEach(list) { row in
                    HStack(spacing: 10) {
                        CategoryBadge(name: row.name)
                            .frame(width: 120, alignment: .leading)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white.opacity(0.08))
                                Capsule()
                                    .fill(Color.white.opacity(row.minutes > 0 ? 0.65 : 0))
                                    .frame(width: max(row.minutes > 0 ? 6 : 0, geo.size.width * row.minutes / maxMinutes))
                            }
                        }
                        .frame(height: 8)
                        Text(row.minutes > 0 ? FocusDuration.short(row.minutes) : "—")
                            .font(.callout.monospacedDigit())
                            .foregroundStyle(.white.opacity(row.minutes > 0 ? 0.95 : 0.4))
                            .frame(width: 62, alignment: .trailing)
                        Text(row.sessions > 0 ? "\(row.sessions) 🍅" : "")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.65))
                            .frame(width: 44, alignment: .trailing)
                    }
                }
            }

            Text("\(other.label) this week: \(FocusDuration.short(minutes(in: other)))")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.5))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.07))
        )
    }
}

/// "Move to Personal ▸ <category>" (or Work) for use inside a Menu or context menu.
struct MoveTaskMenu: View {
    @EnvironmentObject var store: DataStore
    let task: PomoTask

    var body: some View {
        let dest: LifeArea = task.area == .work ? .personal : .work
        Menu("Move to \(dest.label)") {
            ForEach(store.settings.categories(for: dest), id: \.self) { cat in
                Button(cat) { store.moveTask(task, to: dest, category: cat) }
            }
        }
    }
}
