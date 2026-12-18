import Foundation

public struct UDPProbeProfile: Equatable, Sendable {
    public let port: UInt16
    public let name: String
    public let payload: [UInt8]

    public init(port: UInt16, name: String, payload: [UInt8]) {
        self.port = port
        self.name = name
        self.payload = payload
    }
}

public enum UDPProbeCatalog {
    public static func profile(for port: UInt16) -> UDPProbeProfile? {
        switch port {
        case 53:
            return UDPProbeProfile(
                port: port,
                name: "DNS",
                payload: dnsQuery(name: "example.com", type: 1)
            )
        case 69:
            return UDPProbeProfile(
                port: port,
                name: "TFTP",
                payload: [0x00, 0x01]
                    + Array("macnetworktool-read".utf8)
                    + [0x00]
                    + Array("octet".utf8)
                    + [0x00]
            )
        case 123:
            var payload = [UInt8](repeating: 0, count: 48)
            payload[0] = 0x1B
            return UDPProbeProfile(port: port, name: "NTP", payload: payload)
        case 137:
            return UDPProbeProfile(
                port: port,
                name: "NetBIOS",
                payload: [
                    0x4E, 0x50, 0x00, 0x00,
                    0x00, 0x01, 0x00, 0x00,
                    0x00, 0x00, 0x00, 0x00,
                    0x01, 0x2A, 0x00,
                    0x00, 0x21, 0x00, 0x01
                ]
            )
        case 161:
            return UDPProbeProfile(
                port: port,
                name: "SNMP",
                payload: [
                    0x30, 0x26,
                    0x02, 0x01, 0x01,
                    0x04, 0x06, 0x70, 0x75, 0x62, 0x6C, 0x69, 0x63,
                    0xA0, 0x19,
                    0x02, 0x01, 0x01,
                    0x02, 0x01, 0x00,
                    0x02, 0x01, 0x00,
                    0x30, 0x0E,
                    0x30, 0x0C,
                    0x06, 0x08, 0x2B, 0x06, 0x01, 0x02, 0x01, 0x01, 0x01, 0x00,
                    0x05, 0x00
                ]
            )
        case 3478:
            return UDPProbeProfile(
                port: port,
                name: "STUN",
                payload: [
                    0x00, 0x01, 0x00, 0x00,
                    0x21, 0x12, 0xA4, 0x42
                ] + Array("MNTStunProbe".utf8)
            )
        case 5353:
            return UDPProbeProfile(
                port: port,
                name: "mDNS",
                payload: dnsQuery(
                    name: "_services._dns-sd._udp.local",
                    type: 12
                )
            )
        case 5355:
            return UDPProbeProfile(
                port: port,
                name: "LLMNR",
                payload: dnsQuery(name: "macnetworktool", type: 1)
            )
        case 5683:
            return UDPProbeProfile(
                port: port,
                name: "CoAP",
                payload: [0x40, 0x01, 0x4E, 0x50, 0xBB]
                    + Array(".well-known".utf8)
                    + [0x04]
                    + Array("core".utf8)
            )
        case 11211:
            return UDPProbeProfile(
                port: port,
                name: "Memcached",
                payload: [0x4E, 0x50, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00]
                    + Array("stats\r\n".utf8)
            )
        default:
            return nil
        }
    }

    private static func dnsQuery(
        name: String,
        type: UInt16
    ) -> [UInt8] {
        var bytes: [UInt8] = [
            0x4E, 0x50,
            0x01, 0x00,
            0x00, 0x01,
            0x00, 0x00,
            0x00, 0x00,
            0x00, 0x00
        ]
        for label in name.split(separator: ".") {
            bytes.append(UInt8(label.utf8.count))
            bytes.append(contentsOf: label.utf8)
        }
        bytes.append(0x00)
        bytes.append(UInt8(type >> 8))
        bytes.append(UInt8(type & 0xFF))
        bytes.append(contentsOf: [0x00, 0x01])
        return bytes
    }
}
