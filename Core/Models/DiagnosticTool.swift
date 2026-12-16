import Foundation

public enum DiagnosticTool: String, CaseIterable, Identifiable, Sendable {
    case ping
    case ports
    case serviceAuth
    case whois
    case subnet
    case route
    case interfaces

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .ping: "Ping"
        case .ports: "端口与协议"
        case .serviceAuth: "登录检测"
        case .whois: "WHOIS"
        case .subnet: "网段扫描"
        case .route: "路由"
        case .interfaces: "本机网络"
        }
    }

    public var subtitle: String {
        switch self {
        case .ping: "ICMP 延迟与丢包"
        case .ports: "TCP / UDP 服务探测"
        case .serviceAuth: "FTP / SMTP / LDAP 等凭据验证"
        case .whois: "域名、IP 与 ASN 注册信息"
        case .subnet: "IP 存活与端口开放"
        case .route: "网关与 Traceroute"
        case .interfaces: "接口地址与链路"
        }
    }

    public var systemImage: String {
        switch self {
        case .ping: "waveform.path.ecg"
        case .ports: "network"
        case .serviceAuth: "person.badge.key.fill"
        case .whois: "doc.text.magnifyingglass"
        case .subnet: "square.grid.3x3.fill"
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
