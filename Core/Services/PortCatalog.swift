import Foundation

public struct PortDefinition: Identifiable, Equatable, Sendable {
    public let port: UInt16
    public let name: String

    public var id: UInt16 { port }

    public init(port: UInt16, name: String) {
        self.port = port
        self.name = name
    }
}

public enum PortCatalog {
    public static func definitions(
        for mode: PortScanMode,
        transport: TransportProtocol
    ) -> [PortDefinition] {
        switch mode {
        case .common:
            commonDefinitions(for: transport)
        case .services:
            serviceDefinitions(for: transport)
        default:
            []
        }
    }

    public static func ports(
        for mode: PortScanMode,
        transport: TransportProtocol
    ) -> [UInt16] {
        switch mode {
        case .common:
            commonDefinitions(for: transport).map(\.port)
        case .services:
            serviceDefinitions(for: transport).map(\.port)
        case .wellKnown:
            Array(1...1024).compactMap(UInt16.init)
        case .all:
            Array(1...65535).compactMap(UInt16.init)
        case .custom:
            []
        }
    }

    public static func plan(
        for mode: PortScanMode,
        customSpec: String,
        transport: TransportProtocol
    ) -> Result<PortScanPlan, PortSpecError> {
        if mode == .custom {
            switch PortSpecParser.parse(customSpec) {
            case let .success(ports):
                return .success(
                    PortScanPlan(
                        mode: mode,
                        ports: ports,
                        onlyDetected: false,
                        maxConcurrency: 32,
                        timeoutSeconds: 1.5
                    )
                )
            case let .failure(error):
                return .failure(error)
            }
        }

        let isExhaustive = mode == .all
        let isWellKnown = mode == .wellKnown
        return .success(
            PortScanPlan(
                mode: mode,
                ports: ports(for: mode, transport: transport),
                onlyDetected: isExhaustive,
                maxConcurrency: isExhaustive ? 128 : (isWellKnown ? 64 : 32),
                timeoutSeconds: isExhaustive ? 0.75 : (isWellKnown ? 1.0 : 1.5)
            )
        )
    }

    public static func serviceName(
        for port: UInt16,
        transport: TransportProtocol
    ) -> String? {
        let definitions = commonDefinitions(for: transport) + serviceDefinitions(for: transport)
        return definitions.first(where: { $0.port == port })?.name
    }

    private static func commonDefinitions(
        for transport: TransportProtocol
    ) -> [PortDefinition] {
        switch transport {
        case .tcp:
            [
                .init(port: 20, name: "FTP 数据"),
                .init(port: 21, name: "FTP"),
                .init(port: 22, name: "SSH"),
                .init(port: 23, name: "Telnet"),
                .init(port: 25, name: "SMTP"),
                .init(port: 53, name: "DNS"),
                .init(port: 80, name: "HTTP"),
                .init(port: 110, name: "POP3"),
                .init(port: 135, name: "RPC"),
                .init(port: 139, name: "NetBIOS"),
                .init(port: 143, name: "IMAP"),
                .init(port: 443, name: "HTTPS"),
                .init(port: 445, name: "SMB"),
                .init(port: 1433, name: "SQL Server"),
                .init(port: 1521, name: "Oracle"),
                .init(port: 2049, name: "NFS"),
                .init(port: 3306, name: "MySQL"),
                .init(port: 3389, name: "远程桌面"),
                .init(port: 5432, name: "PostgreSQL"),
                .init(port: 5900, name: "VNC"),
                .init(port: 6379, name: "Redis"),
                .init(port: 8080, name: "HTTP 备用"),
                .init(port: 8443, name: "HTTPS 备用"),
                .init(port: 9200, name: "Elasticsearch"),
                .init(port: 11211, name: "Memcached"),
                .init(port: 27017, name: "MongoDB")
            ]
        case .udp:
            [
                .init(port: 53, name: "DNS"),
                .init(port: 67, name: "DHCP 服务"),
                .init(port: 68, name: "DHCP 客户端"),
                .init(port: 69, name: "TFTP"),
                .init(port: 123, name: "NTP"),
                .init(port: 137, name: "NetBIOS 名称"),
                .init(port: 138, name: "NetBIOS 数据报"),
                .init(port: 161, name: "SNMP"),
                .init(port: 162, name: "SNMP Trap"),
                .init(port: 389, name: "LDAP"),
                .init(port: 500, name: "IKE"),
                .init(port: 514, name: "Syslog"),
                .init(port: 520, name: "RIP"),
                .init(port: 1194, name: "OpenVPN"),
                .init(port: 1701, name: "L2TP"),
                .init(port: 1900, name: "SSDP"),
                .init(port: 4500, name: "IPsec NAT-T"),
                .init(port: 5353, name: "mDNS"),
                .init(port: 51820, name: "WireGuard")
            ]
        }
    }

    private static func serviceDefinitions(
        for transport: TransportProtocol
    ) -> [PortDefinition] {
        let common = commonDefinitions(for: transport)
        let additional: [PortDefinition]
        switch transport {
        case .tcp:
            additional = [
                .init(port: 37, name: "Time"),
                .init(port: 43, name: "WHOIS"),
                .init(port: 49, name: "TACACS+"),
                .init(port: 70, name: "Gopher"),
                .init(port: 79, name: "Finger"),
                .init(port: 88, name: "Kerberos"),
                .init(port: 111, name: "rpcbind"),
                .init(port: 113, name: "Ident"),
                .init(port: 119, name: "NNTP"),
                .init(port: 179, name: "BGP"),
                .init(port: 389, name: "LDAP"),
                .init(port: 427, name: "SLP"),
                .init(port: 465, name: "SMTPS"),
                .init(port: 500, name: "ISAKMP"),
                .init(port: 515, name: "LPD"),
                .init(port: 548, name: "AFP"),
                .init(port: 554, name: "RTSP"),
                .init(port: 587, name: "SMTP 提交"),
                .init(port: 631, name: "IPP"),
                .init(port: 636, name: "LDAPS"),
                .init(port: 873, name: "rsync"),
                .init(port: 902, name: "VMware"),
                .init(port: 989, name: "FTPS 数据"),
                .init(port: 990, name: "FTPS"),
                .init(port: 993, name: "IMAPS"),
                .init(port: 995, name: "POP3S"),
                .init(port: 1080, name: "SOCKS"),
                .init(port: 1194, name: "OpenVPN"),
                .init(port: 1723, name: "PPTP"),
                .init(port: 1883, name: "MQTT"),
                .init(port: 2181, name: "ZooKeeper"),
                .init(port: 2375, name: "Docker"),
                .init(port: 2376, name: "Docker TLS"),
                .init(port: 3000, name: "开发服务"),
                .init(port: 3128, name: "Squid"),
                .init(port: 3260, name: "iSCSI"),
                .init(port: 3690, name: "Subversion"),
                .init(port: 4369, name: "Erlang EPMD"),
                .init(port: 5000, name: "开发 / UPnP"),
                .init(port: 5672, name: "AMQP"),
                .init(port: 5984, name: "CouchDB"),
                .init(port: 6443, name: "Kubernetes API"),
                .init(port: 7001, name: "WebLogic"),
                .init(port: 8000, name: "HTTP 备用"),
                .init(port: 8008, name: "HTTP 备用"),
                .init(port: 8081, name: "HTTP 备用"),
                .init(port: 8500, name: "Consul"),
                .init(port: 8888, name: "HTTP 备用"),
                .init(port: 9000, name: "应用服务"),
                .init(port: 9090, name: "Prometheus"),
                .init(port: 9092, name: "Kafka"),
                .init(port: 9300, name: "Elasticsearch 集群"),
                .init(port: 9418, name: "Git"),
                .init(port: 10000, name: "Webmin"),
                .init(port: 15672, name: "RabbitMQ 管理"),
                .init(port: 50000, name: "IBM Db2"),
                .init(port: 50051, name: "gRPC")
            ]
        case .udp:
            additional = [
                .init(port: 88, name: "Kerberos"),
                .init(port: 111, name: "rpcbind"),
                .init(port: 427, name: "SLP"),
                .init(port: 443, name: "QUIC"),
                .init(port: 554, name: "RTSP"),
                .init(port: 631, name: "IPP"),
                .init(port: 3478, name: "STUN / TURN"),
                .init(port: 5060, name: "SIP"),
                .init(port: 5355, name: "LLMNR"),
                .init(port: 5683, name: "CoAP")
            ]
        }

        return Dictionary(
            (common + additional).map { ($0.port, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        .values
        .sorted { $0.port < $1.port }
    }
}
