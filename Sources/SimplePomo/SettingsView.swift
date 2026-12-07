import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: DataStore
    @EnvironmentObject var timer: PomodoroTimer

    var body: some View {
        TabView {
            timerSettings.tabItem { Label("Timer", systemImage: "timer") }
            categorySettings.tabItem { Label("Categories", systemImage: "tag") }
            dataSettings.tabItem { Label("Data", systemImage: "externaldrive") }
            aboutTab.tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(minWidth: 460, minHeight: 360)
    }

    private var presetBinding: Binding<TimerPreset?> {
        Binding(
            get: { store.settings.activePreset },
            set: { newValue in
                guard let preset = newValue else { return }
                var settings = store.settings
                settings.apply(preset)
                store.updateSettings(settings)
                timer.refreshForSettingsChange()
            }
        )
    }

    private var settingsBinding: Binding<AppSettings> {
        Binding(
            get: { store.settings },
            set: { newValue in
                store.updateSettings(newValue)
                timer.refreshForSettingsChange()
            }
        )
    }

    /// Whole hours in the UI; stored as minutes like every other duration.
    private func targetHoursBinding(_ area: LifeArea) -> Binding<Int> {
        Binding(
            get: { store.settings.weeklyTargetMinutes(for: area) / 60 },
            set: { hours in
                var settings = store.settings
                settings.setWeeklyTargetMinutes(hours * 60, for: area)
                store.updateSettings(settings)
            }
        )
    }

    // MARK: - Timer

    private var timerSettings: some View {
        Form {
            Section("Quick presets") {
                Picker("Preset", selection: presetBinding) {
                    ForEach(TimerPreset.allCases) { preset in
                        Text("\(preset.title) — \(preset.subtitle)").tag(Optional(preset))
                    }
                    Text("Custom").tag(TimerPreset?.none)
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            Section("Durations (minutes)") {
                Stepper("Pomodoro: \(store.settings.focusMinutes)",
                        value: settingsBinding.focusMinutes, in: 1...180)
                Stepper("Short break: \(store.settings.shortBreakMinutes)",
                        value: settingsBinding.shortBreakMinutes, in: 1...30)
                Stepper("Long break: \(store.settings.longBreakMinutes)",
                        value: settingsBinding.longBreakMinutes, in: 1...60)
                Stepper("Long break every: \(store.settings.longBreakEvery) pomodoros",
                        value: settingsBinding.longBreakEvery, in: 2...10)
            }
            Section {
                ForEach(LifeArea.allCases) { area in
                    let hours = store.settings.weeklyTargetMinutes(for: area) / 60
                    Stepper("\(area.label): \(hours == 0 ? "off" : "\(hours)h")",
                            value: targetHoursBinding(area), in: 0...80)
                }
            } header: {
                Text("Weekly focus targets")
            } footer: {
                Text("The Plan screen shows how much planned time still fits. The Work + Personal total needs a target for every area.")
                    .foregroundStyle(.secondary)
            }
            Section("Auto-start") {
                Toggle("Auto-start breaks", isOn: settingsBinding.autoStartBreaks)
                Toggle("Auto-start pomodoros", isOn: settingsBinding.autoStartPomodoros)
            }
            Section("Sound") {
                Toggle("Play sound on phase end", isOn: settingsBinding.playSound)
                Picker("Sound", selection: settingsBinding.soundName) {
                    ForEach(["Glass", "Ping", "Tink", "Pop", "Hero", "Funk", "Submarine"], id: \.self) { Text($0).tag($0) }
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Categories

    @State private var newCategory: String = ""
    @State private var newCategoryArea: LifeArea = .work

    private var categorySettings: some View {
        Form {
            ForEach(LifeArea.allCases) { area in
                Section("\(area.label) categories") {
                    let names = store.settings.categories(for: area)
                    if names.isEmpty {
                        Text("No \(area.label.lowercased()) categories yet.").foregroundStyle(.secondary)
                    }
                    ForEach(names, id: \.self) { cat in
                        HStack {
                            CategoryBadge(name: cat)
                            Text(cat)
                            Spacer()
                            Button(role: .destructive) {
                                var s = store.settings
                                s.removeCategory(cat, from: area)
                                store.updateSettings(s)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.red)
                        }
                    }
                }
            }
            Section("Add category") {
                Picker("Area", selection: $newCategoryArea) {
                    ForEach(LifeArea.allCases) { Text($0.label).tag($0) }
                }
                HStack {
                    TextField("Name", text: $newCategory)
                    Button("Add") {
                        let trimmed = newCategory.trimmingCharacters(in: .whitespaces)
                        guard !trimmed.isEmpty else { return }
                        var s = store.settings
                        s.addCategory(trimmed, to: newCategoryArea)
                        store.updateSettings(s)
                        newCategory = ""
                    }
                    .disabled(newCategory.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Data

    private var dataSettings: some View {
        Form {
            Section("Storage") {
                LabeledContent("Tasks", value: "\(store.tasks.count)")
                LabeledContent("Sessions", value: "\(store.sessions.count)")
                Button("Reveal data file in Finder") {
                    if let url = storeURL() {
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    }
                }
            }
            Section("Reset") {
                Button("Clear all sessions", role: .destructive) {
                    store.sessions.removeAll()
                    store.saveNow()
                }
                Button("Clear all tasks", role: .destructive) {
                    store.tasks.removeAll()
                    store.activeTaskId = nil
                    store.saveNow()
                }
            }
        }
        .formStyle(.grouped)
    }

    private func storeURL() -> URL? {
        guard let dir = try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: false
        ) else { return nil }
        return dir.appendingPathComponent("SimplePomo/store.json")
    }

    // MARK: - About

    private var aboutTab: some View {
        VStack(spacing: 14) {
            Image(systemName: "leaf.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)
            Text("Simple Pomo")
                .font(.title.weight(.bold))
            Text("A native macOS pomodoro timer with tasks, categories, and reports.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Text("Built with SwiftUI + Swift Charts")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }
}
