import SwiftUI
import AppKit

@main
struct SimplePomoApp: App {
    @StateObject private var store: DataStore
    @StateObject private var timer: PomodoroTimer
    @StateObject private var windows = WindowController()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    init() {
        let store = DataStore()
        _store = StateObject(wrappedValue: store)
        let timer = PomodoroTimer(store: store)
        _timer = StateObject(wrappedValue: timer)
        HandOff.store = store
        HandOff.timer = timer
    }

    var body: some Scene {
        WindowGroup("Simple Pomo", id: WindowID.main) {
            ContentView()
                .environmentObject(store)
                .environmentObject(timer)
                .environmentObject(windows)
                .frame(minWidth: 960, minHeight: 720)
        }
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Timer") {
                Button(timer.isRunning ? "Pause" : "Start") {
                    timer.toggle()
                }
                .keyboardShortcut(.space, modifiers: [])
                Button("Reset") { timer.reset() }
                    .keyboardShortcut("r", modifiers: .command)
                Button("Skip") { timer.skip() }
                    .keyboardShortcut("k", modifiers: .command)
                Divider()
                ForEach(Phase.allCases) { phase in
                    Button(phase.title) { timer.switchPhase(phase) }
                }
            }
            CommandGroup(after: .windowArrangement) {
                MiniModeToggle()
                    .environmentObject(windows)
            }
        }

        Window("Mini Timer", id: WindowID.mini) {
            MiniTimerView()
                .environmentObject(store)
                .environmentObject(timer)
                .environmentObject(windows)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultPosition(.bottomLeading)
        .defaultSize(width: 140, height: 40)

        Settings {
            SettingsView()
                .environmentObject(store)
                .environmentObject(timer)
                .frame(width: 480)
                .padding()
        }
    }
}

/// Menu-item bridge that has access to `@Environment(\.openWindow)` /
/// `dismissWindow`, which are not available on `Scene` directly.
private struct MiniModeToggle: View {
    @EnvironmentObject var windows: WindowController
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        Button(windows.isMini ? "Exit Mini Timer" : "Show Mini Timer") {
            windows.toggle(open: openWindow, dismiss: dismissWindow)
        }
        .keyboardShortcut("m", modifiers: [.command, .shift])
    }
}

/// Ensures the app appears in Dock and is brought to the foreground even when
/// launched via `swift run` from a terminal.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        Task { @MainActor in urls.forEach(HandOff.take) }
    }
}

/// `simplepomo://focus?task=Title&ref=coach:step&category=Roadmap&area=personal&est=22&start=1`
/// makes that task active and, with `start=1`, starts a focus session.
@MainActor
enum HandOff {
    static weak var store: DataStore?
    static weak var timer: PomodoroTimer?

    static func take(_ url: URL) {
        guard url.scheme == "simplepomo", let store,
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return }
        func q(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard let title = q("task"),
              store.handOff(title: title, ref: q("ref"), category: q("category"),
                            area: q("area") == "personal" ? .personal : .work,
                            estimate: q("est").flatMap(Int.init)) != nil else { return }
        NSApp.activate(ignoringOtherApps: true)
        if q("start") == "1", let timer, !timer.isRunning {
            if timer.phase != .focus { timer.switchPhase(.focus) }
            timer.start()
        }
    }
}
