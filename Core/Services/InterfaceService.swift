import Darwin
import Foundation

public enum InterfaceService {
    public static func snapshot() -> [NetworkInterfaceInfo] {
        var firstAddress: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&firstAddress) == 0, let firstAddress else {
            return []
        }
        defer { freeifaddrs(firstAddress) }

        var results: [NetworkInterfaceInfo] = []
        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddress
        while let interface = cursor {
            defer { cursor = interface.pointee.ifa_next }
            guard let address = interface.pointee.ifa_addr else {
                continue
            }

            let family = Int32(address.pointee.sa_family)
            guard family == AF_INET || family == AF_INET6 else {
                continue
            }

            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let length = socklen_t(address.pointee.sa_len)
            guard getnameinfo(
                address,
                length,
                &host,
                socklen_t(host.count),
                nil,
                0,
                NI_NUMERICHOST
            ) == 0 else {
                continue
            }

            let flags = Int32(interface.pointee.ifa_flags)
            let addressText = host.withUnsafeBufferPointer { buffer in
                let bytes = buffer
                    .prefix { $0 != 0 }
                    .map { UInt8(bitPattern: $0) }
                return String(decoding: bytes, as: UTF8.self)
            }
            results.append(
                NetworkInterfaceInfo(
                    name: String(cString: interface.pointee.ifa_name),
                    address: addressText,
                    family: family == AF_INET6 ? "IPv6" : "IPv4",
                    isUp: (flags & IFF_UP) != 0,
                    isLoopback: (flags & IFF_LOOPBACK) != 0
                )
            )
        }

        return results.sorted {
            if $0.isLoopback != $1.isLoopback {
                return !$0.isLoopback
            }
            if $0.name != $1.name {
                return $0.name < $1.name
            }
            return $0.address < $1.address
        }
    }
}
