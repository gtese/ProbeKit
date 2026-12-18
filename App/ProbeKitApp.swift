import ProbeKitCore
import SwiftUI

@MainActor
@main
struct ProbeKitApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let model: ProbeKitModel

    init() {
        model = AppServices.model
    }

    var body: some Scene {
        WindowGroup("ProbeKit", id: "main") {
            MainWindowView(model: model)
                .frame(minWidth: 1120, minHeight: 780)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
    }
}
