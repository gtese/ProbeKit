import NetProbeCore
import SwiftUI

@MainActor
@main
struct NetProbeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let model: NetProbeModel

    init() {
        model = AppServices.model
    }

    var body: some Scene {
        WindowGroup("NetProbe", id: "main") {
            MainWindowView(model: model)
                .frame(minWidth: 1120, minHeight: 780)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
    }
}
