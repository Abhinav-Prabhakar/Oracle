import SwiftUI
import AppKit
import KeyboardShortcuts
import AVFoundation
import os.log

private let logger = Logger(subsystem: "com.abhinav.oracle", category: "AppDelegate")

@main
struct OracleApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    private var currentModelTitle: String {
        guard let state = appDelegate.appState,
              let model = state.settings.selectedModel,
              let provider = state.settings.selectedProvider else {
            return "No model selected"
        }
        return "\(model.displayName) · \(provider.name)"
    }

    var body: some Scene {
        MenuBarExtra("Oracle", systemImage: "waveform.circle.fill") {
            Text(currentModelTitle)
                .disabled(true)

            Button("Activate Oracle") {
                appDelegate.togglePanel()
            }
            .keyboardShortcut(.return, modifiers: [])

            Button("New conversation") {
                appDelegate.appState?.newConversation()
            }

            Divider()

            Button("Settings...") {
                appDelegate.showSettings()
            }
            .keyboardShortcut(.init(","), modifiers: .command)

            Divider()

            Button("Quit Oracle") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut(.init("q"), modifiers: .command)
        }
    }
}

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    var appState: AppState?
    var windowController: AssistantWindowController?
    var settingsWindowController: NSWindowController?
    var hotkeyManager: HotkeyManager?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let state = AppState()
        appState = state
        hotkeyManager = HotkeyManager()

        setupHotkey()
        setupWindow()
        requestPermissions()
    }

    private func requestPermissions() {
        // Pre-warm microphone permission so the prompt happens once at launch,
        // not mid-conversation. If the app is not code-signed, macOS will still
        // ask every run — sign the app with a consistent identity to fix that.
        Task {
            let granted = await AudioRecorder.checkPermission()
            if granted {
                logger.info("Microphone permission granted")
            } else {
                logger.warning("Microphone permission denied")
            }
        }

        // Check Accessibility (required for global hotkeys via KeyboardShortcuts).
        // There is no API to request this — user must enable it in System Settings.
        let options: [String: Bool] = ["AXTrustedCheckOptionPrompt": false]
        let accessibilityEnabled = AXIsProcessTrustedWithOptions(options as CFDictionary)
        if accessibilityEnabled == false {
            logger.warning("Accessibility permission not granted — global hotkey will not work")
        }
    }
    
    func setupHotkey() {
        hotkeyManager?.register { [weak self] in
            self?.togglePanel()
        }
    }
    
    func setupWindow() {
        guard let state = appState else { return }
        windowController = AssistantWindowController(appState: state)
        state.onPanelDismissed = { [weak self] in
            self?.windowController?.hidePanel()
        }
        state.onOpenSettings = { [weak self] in
            self?.showSettings()
        }
    }
    
    func togglePanel() {
        guard let state = appState else { return }
        state.togglePanel()
        if state.isPanelVisible {
            windowController?.showPanel()
            Task {
                try? await Task.sleep(nanoseconds: 150_000_000)
                await state.startListening()
            }
        } else {
            windowController?.hidePanel()
        }
    }
    
    func showSettings() {
        guard let state = appState else { return }
        
        if settingsWindowController == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 860, height: 620),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.title = "Oracle Settings"
            window.minSize = NSSize(width: 720, height: 560)
            window.center()
            window.contentView = NSHostingView(rootView: SettingsView().environment(state))
            settingsWindowController = NSWindowController(window: window)
        }
        settingsWindowController?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

// MARK: - Assistant Window Controller

@MainActor
class AssistantWindowController: NSWindowController, NSTouchBarDelegate {
    let appState: AppState
    
    init(appState: AppState) {
        self.appState = appState
        
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 700),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isOpaque = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovable = false
        
        let hostingView = NSHostingView(rootView: AssistantPanel().environment(appState))
        panel.contentView = hostingView
        
        super.init(window: panel)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    func showPanel() {
        guard let window = window else { return }
        
        if let screen = NSScreen.main {
            let screenRect = screen.visibleFrame
            let windowSize = window.frame.size
            let padding: CGFloat = 20
            let x = screenRect.maxX - windowSize.width - padding
            let y = screenRect.maxY - windowSize.height - padding
            window.setFrameOrigin(NSPoint(x: x, y: y))
        }
        
        window.alphaValue = 0
        window.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
        
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().alphaValue = 1
        }
    }
    
    func hidePanel() {
        guard let window = window else { return }
        
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            window.animator().alphaValue = 0
        } completionHandler: {
            MainActor.assumeIsolated {
                window.orderOut(nil)
            }
        }
    }
    
    // MARK: - Touch Bar
    
    override func makeTouchBar() -> NSTouchBar? {
        let touchBar = NSTouchBar()
        touchBar.delegate = self
        touchBar.defaultItemIdentifiers = [.oracleButton]
        return touchBar
    }
    
    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard identifier == .oracleButton else { return nil }
        
        let item = NSCustomTouchBarItem(identifier: identifier)
        let button = NSButton()
        button.image = NSImage(systemSymbolName: "waveform.circle.fill", accessibilityDescription: "Oracle")
        button.bezelStyle = .texturedRounded
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(touchBarTapped)
        item.view = button
        return item
    }
    
    @objc func touchBarTapped() {
        appState.togglePanel()
        if appState.isPanelVisible {
            showPanel()
            Task {
                try? await Task.sleep(nanoseconds: 150_000_000)
                await appState.startListening()
            }
        } else {
            hidePanel()
        }
    }
}

extension NSTouchBarItem.Identifier {
    static let oracleButton = NSTouchBarItem.Identifier("com.abhinav.oracle.touchbar")
}
