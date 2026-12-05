import AppKit
import SwiftUI

final class DS4BarAppDelegate: NSObject, NSApplicationDelegate {
    var onTerminate: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Run as a menu bar accessory (no Dock icon) even when launched via `swift run`
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    func applicationWillTerminate(_ notification: Notification) {
        onTerminate?()
    }
}

@main
struct DS4BarApp: App {
    @NSApplicationDelegateAdaptor(DS4BarAppDelegate.self) private var appDelegate
    @StateObject private var store = DS4ControllerStore()

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(store: store)
                .onAppear {
                    let controllerStore = store
                    appDelegate.onTerminate = { [weak controllerStore] in
                        Task { @MainActor in
                            controllerStore?.shutdown()
                        }
                    }
                    store.refreshPermissions(prompt: false)
                }
        } label: {
            Image(systemName: menuBarIconName)
        }
        .menuBarExtraStyle(.window)

        Window("DS4Bar Settings", id: "controls") {
            ControlsWindowView(store: store)
        }
        .defaultSize(width: 740, height: 540)
    }

    private var menuBarIconName: String {
        if store.connectedDevice != nil && store.isMappingEnabled {
            return "gamecontroller.fill"
        }
        return "gamecontroller"
    }
}
