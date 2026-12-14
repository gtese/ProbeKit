import SwiftUI

@MainActor
@main
struct NetProbeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("NetProbe", id: "main") {
            RootPlaceholderView()
                .frame(minWidth: 1120, minHeight: 760)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
    }
}
