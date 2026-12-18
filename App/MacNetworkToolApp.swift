import MacNetworkToolCore
import SwiftUI

@MainActor
@main
struct MacNetworkToolApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let model: MacNetworkToolModel

    init() {
        model = AppServices.model
    }

    var body: some Scene {
        WindowGroup("Mac Network Tool", id: "main") {
            MainWindowView(model: model)
                .frame(minWidth: 1120, minHeight: 780)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
    }
}
