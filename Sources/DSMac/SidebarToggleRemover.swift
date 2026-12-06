import AppKit
import SwiftUI

/// Attaches to the hosting NSWindow + NSSplitViewController to remove the native
/// sidebar-toggle toolbar item and prevent the sidebar from being collapsed.
struct SidebarToggleRemover: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = WindowObserverView()
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        (nsView as? WindowObserverView)?.stripSidebarToggle()
    }

    private final class WindowObserverView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stripSidebarToggle()
            // Run again on the next runloop turn after SwiftUI finishes populating NSToolbar
            DispatchQueue.main.async { [weak self] in
                self?.stripSidebarToggle()
            }
        }

        func stripSidebarToggle() {
            guard let window = self.window else { return }

            // 1. Lock NSSplitViewItem so the sidebar cannot collapse via gesture or shortcut
            if let splitVC = findSplitViewController(from: window.contentViewController) {
                if let sidebarItem = splitVC.splitViewItems.first {
                    sidebarItem.canCollapse = false
                }
            }

            // 2. Remove any sidebar-toggle NSToolbarItem (covers both AppKit & SwiftUI identifiers)
            if let toolbar = window.toolbar {
                for index in toolbar.items.indices.reversed() {
                    let rawID = toolbar.items[index].itemIdentifier.rawValue.lowercased()
                    if rawID.contains("sidebartoggle") ||
                        rawID.contains("togglesidebar") ||
                        toolbar.items[index].itemIdentifier == .toggleSidebar {
                        toolbar.removeItem(at: index)
                    }
                }
            }
        }

        private func findSplitViewController(from root: NSViewController?) -> NSSplitViewController? {
            guard let root else { return nil }
            if let split = root as? NSSplitViewController {
                return split
            }
            for child in root.children {
                if let found = findSplitViewController(from: child) {
                    return found
                }
            }
            return nil
        }
    }
}
