import NetProbeCore
import SwiftUI

struct MainWindowView: View {
    let model: NetProbeModel

    var body: some View {
        NavigationSplitView {
            SidebarView(model: model)
                .navigationSplitViewColumnWidth(min: 194, ideal: 214, max: 238)
        } detail: {
            VStack(spacing: 0) {
                HeaderView(model: model)
                Divider()
                detailContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(.thinMaterial)
        }
        .navigationSplitViewStyle(.balanced)
    }

    @ViewBuilder
    private var detailContent: some View {
        switch model.selectedTool {
        case .ping:
            PingView(model: model)
        case .ports:
            PortsView(model: model)
        case .serviceAuth:
            ServiceAuthView(model: model)
        case .whois:
            WhoisView(model: model)
        case .subnet:
            SubnetScanView(model: model)
        case .route:
            RouteView(model: model)
        case .interfaces:
            InterfacesView(model: model)
        }
    }
}
