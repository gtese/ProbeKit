import MacNetworkToolCore
import SwiftUI

struct MainWindowView: View {
    let model: MacNetworkToolModel

    var body: some View {
        let _ = model.language
        NavigationSplitView {
            SidebarView(model: model)
                .navigationSplitViewColumnWidth(min: 194, ideal: 214, max: 238)
        } detail: {
            VStack(spacing: 0) {
                HeaderView(model: model)
                Divider()
                detailContent
                    .id(model.language)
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
        case .dns:
            DNSLookupView(model: model)
        case .geoIP:
            GeoIPView(model: model)
        case .bandwidth:
            BandwidthView(model: model)
        case .subnet:
            SubnetScanView(model: model)
        case .networkCalculator:
            NetworkCalculatorView(model: model)
        case .route:
            RouteView(model: model)
        case .interfaces:
            InterfacesView(model: model)
        }
    }
}
