import AppKit
import SwiftUI
import Combine

private final class KeyableBorderlessWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
@main
final class YetiDeckApp: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem?
    private var window: NSWindow?
    private var state: YetiState!
    private var cancellables = Set<AnyCancellable>()

    static func main() {
        let app = NSApplication.shared
        let delegate = YetiDeckApp()
        app.delegate = delegate
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

        state = YetiState()
        setupStatusBar()
        setupMainWindow()
        observeMuteForStatusBar()
        showWindow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        state.shutdown()
    }

    // MARK: - Window (Frameless 1980s Hi-Fi Rack Unit)

    private func setupMainWindow() {
        let contentView = DeckFaceplateView(
            state: state,
            onHideToMenuBar: { [weak self] in self?.hideWindow() },
            onQuit: { NSApp.terminate(nil) }
        )

        let hosting = NSHostingView(rootView: contentView)
        let win = KeyableBorderlessWindow(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 456),
            styleMask: [.borderless, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        win.isOpaque = false
        win.backgroundColor = .clear
        win.hasShadow = true
        win.isMovableByWindowBackground = true
        win.contentView = hosting
        win.center()
        win.delegate = self
        win.title = "YetiDeck"
        self.window = win
    }

    private func showWindow() {
        guard let win = window else { return }
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        state.setWindowVisible(true)
    }

    private func hideWindow() {
        window?.orderOut(nil)
        state.setWindowVisible(false)
    }

    private func toggleWindow() {
        if window?.isVisible == true {
            hideWindow()
        } else {
            showWindow()
        }
    }

    func windowWillClose(_ notification: Notification) {
        state.setWindowVisible(false)
    }

    // MARK: - Menu Bar Status Item

    private func setupStatusBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusItem = item
        updateStatusIcon(muted: state.micMuted)

        if let btn = item.button {
            btn.target = self
            btn.action = #selector(statusBarClicked(_:))
            btn.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    private func observeMuteForStatusBar() {
        state.$micMuted
            .receive(on: RunLoop.main)
            .sink { [weak self] muted in
                self?.updateStatusIcon(muted: muted)
            }
            .store(in: &cancellables)
    }

    private func updateStatusIcon(muted: Bool) {
        guard let btn = statusItem?.button else { return }
        let symbolName = muted ? "mic.slash.fill" : "mic.fill"
        let cfg = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: "YetiDeck")?.withSymbolConfiguration(cfg)
        img?.isTemplate = !muted
        btn.image = img
        btn.contentTintColor = muted ? .systemRed : nil
    }

    @objc private func statusBarClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(NSMenuItem(title: window?.isVisible == true ? "Hide YetiDeck" : "Show YetiDeck", action: #selector(menuToggleWindow), keyEquivalent: ""))
            menu.addItem(NSMenuItem(title: state.micMuted ? "Unmute Mic" : "Mute Mic", action: #selector(menuToggleMute), keyEquivalent: "m"))
            menu.addItem(.separator())
            menu.addItem(NSMenuItem(title: "Quit YetiDeck", action: #selector(menuQuit), keyEquivalent: "q"))
            statusItem?.menu = menu
            statusItem?.button?.performClick(nil)
            statusItem?.menu = nil
        } else {
            toggleWindow()
        }
    }

    @objc private func menuToggleWindow() { toggleWindow() }
    @objc private func menuToggleMute() { state.toggleMicMute() }
    @objc private func menuQuit() { NSApp.terminate(nil) }
}
