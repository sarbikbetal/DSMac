import AppKit
import SwiftUI

final class DSMacAppDelegate: NSObject, NSApplicationDelegate {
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
struct DSMacApp: App {
    @NSApplicationDelegateAdaptor(DSMacAppDelegate.self) private var appDelegate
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

        Window("DSMac Settings", id: "controls") {
            ControlsWindowView(store: store)
        }
        .windowToolbarStyle(.unified(showsTitle: false))
        .defaultSize(width: 760, height: 560)
    }

    private var menuBarIconName: String {
        if store.connectedDevice != nil && store.isMappingEnabled {
            return "gamecontroller.fill"
        }
        return "gamecontroller"
    }
}
