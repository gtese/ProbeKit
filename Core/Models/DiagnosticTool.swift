import Foundation

public enum DiagnosticTool: String, CaseIterable, Identifiable, Sendable {
    case ping
    case ports
    case serviceAuth
    case whois
    case dns
    case geoIP
    case bandwidth
    case subnet
    case networkCalculator
    case route
    case interfaces

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .ping: "Ping"
        case .ports: L10n.t("端口与协议", "Ports & Protocols")
        case .serviceAuth: L10n.t("登录检测", "Service Login")
        case .whois: "WHOIS"
        case .dns: L10n.t("域名解析", "DNS Lookup")
        case .geoIP: L10n.t("IP 归属地", "IP Geolocation")
        case .bandwidth: L10n.t("带宽测试", "Bandwidth Test")
        case .subnet: L10n.t("网段扫描", "Subnet Scan")
        case .networkCalculator: L10n.t("掩码计算器", "Subnet Calculator")
        case .route: L10n.t("路由", "Route")
        case .interfaces: L10n.t("本机网络", "Local Network")
        }
    }

    public var subtitle: String {
        switch self {
        case .ping: L10n.t("ICMP 延迟与丢包", "ICMP latency & loss")
        case .ports: L10n.t("TCP / UDP 服务探测", "TCP / UDP service probes")
        case .serviceAuth: L10n.t("FTP / SMTP / LDAP 等凭据验证", "FTP / SMTP / LDAP login checks")
        case .whois: L10n.t("域名、IP 与 ASN 注册信息", "Domain, IP & ASN registry data")
        case .dns: L10n.t("DNS 记录与权威服务器观测", "DNS records & authoritative observation")
        case .geoIP: L10n.t("免费在线 IP 位置与运营商", "Free online IP location & ISP")
        case .bandwidth: L10n.t("TCP 吞吐测试 · 客户端 / 服务端", "TCP throughput · client / server")
        case .subnet: L10n.t("IP 存活与端口开放", "Host alive & open ports")
        case .networkCalculator: L10n.t("网络位、掩码与有效 IP 设计", "Network bits, masks & usable IPs")
        case .route: L10n.t("网关与 Traceroute", "Gateway & Traceroute")
        case .interfaces: L10n.t("接口地址、公网 IP 与链路", "Interfaces, public IP & link state")
        }
    }

    public var systemImage: String {
        switch self {
        case .ping: "waveform.path.ecg"
        case .ports: "network"
        case .serviceAuth: "person.badge.key.fill"
        case .whois: "doc.text.magnifyingglass"
        case .dns: "text.magnifyingglass"
        case .geoIP: "mappin.and.ellipse"
        case .bandwidth: "arrow.up.arrow.down.circle.fill"
        case .subnet: "square.grid.3x3.fill"
        case .networkCalculator: "number.square.fill"
        case .route: "point.topleft.down.to.point.bottomright.curvepath"
        case .interfaces: "laptopcomputer"
        }
    }
}

public struct NetworkInterfaceInfo: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let address: String
    public let family: String
    public let isUp: Bool
    public let isLoopback: Bool

    public init(
        name: String,
        address: String,
        family: String,
        isUp: Bool,
        isLoopback: Bool
    ) {
        id = "\(name)-\(address)"
        self.name = name
        self.address = address
        self.family = family
        self.isUp = isUp
        self.isLoopback = isLoopback
    }
}

public struct RouteSnapshot: Equatable, Sendable {
    public let hops: [RouteHop]
    public let defaultRoute: DefaultRoute?

    public init(hops: [RouteHop], defaultRoute: DefaultRoute?) {
        self.hops = hops
        self.defaultRoute = defaultRoute
    }
}

public enum ProbeError: Error, LocalizedError, Equatable, Sendable {
    case message(String)

    public var errorDescription: String? {
        switch self {
        case let .message(message): message
        }
    }
}
