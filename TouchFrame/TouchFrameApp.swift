import AppKit
import Combine
import ServiceManagement
import SwiftUI

@main
@MainActor
struct TouchFrameApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusMenuController: StatusMenuController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        statusMenuController = StatusMenuController(runtime: AppRuntime.shared)
    }

}

@MainActor
private final class AppRuntime {
    static let shared = AppRuntime()

    let gestureMonitor = GestureMonitor()
    let loginItemController = LoginItemController()

    private var settingsWindow: NSWindow?
    private let settingsWindowDelegate = SettingsWindowDelegate()

    private init() {
        gestureMonitor.start()
    }

    func showSettingsWindow() {
        let window = settingsWindow ?? makeSettingsWindow()
        settingsWindow = window

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func makeSettingsWindow() -> NSWindow {
        let contentView = ContentView(
            gestureMonitor: gestureMonitor,
            loginItemController: loginItemController
        )

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "TouchFrame"
        window.contentViewController = NSHostingController(rootView: contentView)
        window.isReleasedWhenClosed = false
        window.delegate = settingsWindowDelegate
        window.center()
        return window
    }
}

private final class SettingsWindowDelegate: NSObject, NSWindowDelegate {
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }
}

@MainActor
private final class StatusMenuController: NSObject, NSMenuDelegate {
    private let runtime: AppRuntime
    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private let gestureItem = NSMenuItem(title: "Gesture Control", action: #selector(toggleGestureControl(_:)), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Open at Login", action: #selector(toggleOpenAtLogin(_:)), keyEquivalent: "")
    private let errorItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    init(runtime: AppRuntime) {
        self.runtime = runtime
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        configureStatusItem()
        configureMenu()
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }

        button.image = NSImage(systemSymbolName: "rectangle.on.rectangle.angled", accessibilityDescription: "TouchFrame")
        button.image?.isTemplate = true
        button.toolTip = "TouchFrame"
    }

    private func configureMenu() {
        menu.delegate = self

        let openItem = NSMenuItem(title: "Open Settings", action: #selector(openSettings(_:)), keyEquivalent: ",")
        openItem.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        openItem.target = self
        menu.addItem(openItem)

        menu.addItem(.separator())

        gestureItem.image = NSImage(systemSymbolName: "hand.draw", accessibilityDescription: nil)
        gestureItem.target = self
        menu.addItem(gestureItem)

        loginItem.image = NSImage(systemSymbolName: "power", accessibilityDescription: nil)
        loginItem.target = self
        menu.addItem(loginItem)

        errorItem.isEnabled = false
        errorItem.isHidden = true
        menu.addItem(errorItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit TouchFrame", action: #selector(quit(_:)), keyEquivalent: "q")
        quitItem.image = NSImage(systemSymbolName: "power.circle", accessibilityDescription: nil)
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        refreshMenuItems()
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshMenuItems()
    }

    private func refreshMenuItems() {
        gestureItem.state = runtime.gestureMonitor.isEnabled ? .on : .off
        gestureItem.title = runtime.gestureMonitor.isEnabled ? "Gesture Control On" : "Gesture Control Off"

        loginItem.state = runtime.loginItemController.isEnabled ? .on : .off

        if let errorMessage = runtime.loginItemController.errorMessage {
            errorItem.title = errorMessage
            errorItem.isHidden = false
        } else {
            errorItem.isHidden = true
        }
    }

    @objc private func openSettings(_ sender: NSMenuItem) {
        runtime.showSettingsWindow()
    }

    @objc private func toggleGestureControl(_ sender: NSMenuItem) {
        runtime.gestureMonitor.isEnabled.toggle()
        refreshMenuItems()
    }

    @objc private func toggleOpenAtLogin(_ sender: NSMenuItem) {
        runtime.loginItemController.isEnabled.toggle()
        refreshMenuItems()
    }

    @objc private func quit(_ sender: NSMenuItem) {
        NSApp.terminate(nil)
    }
}

@MainActor
final class LoginItemController: ObservableObject {
    @Published var isEnabled: Bool {
        didSet {
            guard !isSyncing else { return }
            guard isEnabled != oldValue else { return }
            updateLoginItem()
        }
    }
    @Published private(set) var errorMessage: String?
    private var isSyncing = false

    init() {
        isEnabled = Self.currentStatus
    }

    private static var currentStatus: Bool {
        SMAppService.mainApp.status == .enabled
    }

    private func updateLoginItem() {
        do {
            if isEnabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            }

            errorMessage = nil
            syncStatus()
        } catch {
            errorMessage = "Could not update Login Items."
            syncStatus()
        }
    }

    private func syncStatus() {
        isSyncing = true
        isEnabled = Self.currentStatus
        isSyncing = false
    }
}
