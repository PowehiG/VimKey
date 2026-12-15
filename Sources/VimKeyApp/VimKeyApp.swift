import AppKit
import SwiftUI

@main
@MainActor
final class VimKeyApplicationDelegate: NSObject, NSApplicationDelegate {
    private static var sharedDelegate: VimKeyApplicationDelegate?
    private let controller = AppController()

    static func main() {
        let app = NSApplication.shared
        let delegate = VimKeyApplicationDelegate()
        sharedDelegate = delegate
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) {
            app.run()
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = ProcessInfo.processInfo.arguments
        let forcePreview = args.contains("--preview")
        let rootView = MainCompanionView(controller: controller)
        controller.start(rootView: rootView, forcePreviewOnLaunch: forcePreview)
        let topo = controller.displayTopology
        fputs("[VimKey] Launched | screens=\(topo.totalScreenCount) | hasBuiltIn=\(topo.hasBuiltInDisplay) | external=\(topo.externalDisplayNames) | visible=\(controller.isWindowVisible) | preview=\(forcePreview)\n", stderr)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        controller.handleAppReopen()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
