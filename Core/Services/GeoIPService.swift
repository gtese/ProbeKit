import Darwin
import Foundation

public struct GeoIPService: Sendable {
    public init() {}

    public func lookup(ip input: String) async throws -> GeoIPResult {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let ip: String
        if value.isEmpty || IPAddressClassifier.isValid(value) {
            ip = value
        } else if let resolved = Self.resolveDomain(value) {
            ip = resolved
        } else {
            throw ProbeError.message(
                L10n.t("请输入有效的 IPv4、IPv6 或域名，留空可查询当前公网 IP。", "Enter a valid IPv4, IPv6 or domain, or leave empty for your public IP.")
            )
        }

        var lastError: Error?
        do {
            let result = try await queryIPWho(ip: ip)
            return result
        } catch {
            lastError = error
        }
        do {
            let result = try await queryIPAPI(ip: ip)
            return result
        } catch {
            lastError = error
        }
        throw lastError ?? ProbeError.message(
            L10n.t("归属地查询失败。", "Geolocation lookup failed.")
        )
    }

    public static func parseIPWho(_ data: Data) -> GeoIPResult? {
        guard
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            object["success"] as? Bool != false
        else {
            return nil
        }
        let connection = object["connection"] as? [String: Any] ?? [:]
        let timezone = object["timezone"] as? [String: Any] ?? [:]
        let asnNumber = connection["asn"].map { "\($0)" } ?? ""
        return GeoIPResult(
            ip: string(object["ip"]),
            country: string(object["country"]),
            countryCode: string(object["country_code"]),
            region: string(object["region"]),
            city: string(object["city"]),
            isp: string(connection["isp"]),
            organization: string(connection["org"]),
            asn: asnNumber.isEmpty ? "" : "AS\(asnNumber)",
            latitude: double(object["latitude"]),
            longitude: double(object["longitude"]),
            timezone: string(timezone["id"]),
            provider: "ipwho.is"
        )
    }

    public static func parseIPAPI(_ data: Data) -> GeoIPResult? {
        guard
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            object["error"] as? Bool != true,
            string(object["ip"]) != ""
        else {
            return nil
        }
        return GeoIPResult(
            ip: string(object["ip"]),
            country: string(object["country_name"]),
            countryCode: string(object["country_code"]),
            region: string(object["region"]),
            city: string(object["city"]),
            isp: string(object["org"]),
            organization: string(object["org"]),
            asn: string(object["asn"]),
            latitude: double(object["latitude"]),
            longitude: double(object["longitude"]),
            timezone: string(object["timezone"]),
            provider: "ipapi.co"
        )
    }

    public static func resolveDomain(_ input: String) -> String? {
        let domain = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            domain.contains("."),
            !domain.hasPrefix("-"),
            !domain.contains(where: \.isWhitespace),
            !domain.contains(where: { "/?#@\"\\".contains($0) })
        else {
            return nil
        }
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        var result: UnsafeMutablePointer<addrinfo>?
        guard domain.withCString({
            getaddrinfo($0, "80", &hints, &result)
        }) == 0, let first = result else {
            return nil
        }
        defer { freeaddrinfo(first) }

        var cursor: UnsafeMutablePointer<addrinfo>? = first
        while let info = cursor {
            var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let status = getnameinfo(
                info.pointee.ai_addr,
                info.pointee.ai_addrlen,
                &buffer,
                socklen_t(buffer.count),
                nil,
                0,
                NI_NUMERICHOST
            )
            if status == 0 {
                let bytes = buffer.prefix(while: { $0 != 0 }).map {
                    UInt8(bitPattern: $0)
                }
                let address = String(decoding: bytes, as: UTF8.self)
                if IPAddressClassifier.isValid(address) {
                    return address
                }
            }
            cursor = info.pointee.ai_next
        }
        return nil
    }

    private func queryIPWho(ip: String) async throws -> GeoIPResult {
        let endpoint = ip.isEmpty ? "https://ipwho.is/" : "https://ipwho.is/\(ip)"
        let data = try await Self.fetch(endpoint)
        guard let result = Self.parseIPWho(data) else {
            throw ProbeError.message(
                L10n.t("ipwho.is 未返回有效结果。", "ipwho.is returned no valid result.")
            )
        }
        return result
    }

    private func queryIPAPI(ip: String) async throws -> GeoIPResult {
        let endpoint = ip.isEmpty ? "https://ipapi.co/json/" : "https://ipapi.co/\(ip)/json/"
        let data = try await Self.fetch(endpoint)
        guard let result = Self.parseIPAPI(data) else {
            throw ProbeError.message(
                L10n.t("ipapi.co 未返回有效结果。", "ipapi.co returned no valid result.")
            )
        }
        return result
    }

    private static func fetch(_ urlString: String) async throws -> Data {
        guard let url = URL(string: urlString) else {
            throw ProbeError.message("Invalid URL")
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        request.setValue("ProbeKit/1.2", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            throw ProbeError.message(
                L10n.t("在线归属地服务暂时不可用。", "The online geolocation service is unavailable.")
            )
        }
        return data
    }

    private static func string(_ value: Any?) -> String {
        if let value = value as? String {
            return value
        }
        if let value, !(value is NSNull) {
            return "\(value)"
        }
        return ""
    }

    private static func double(_ value: Any?) -> Double? {
        if let value = value as? Double {
            return value
        }
        if let value = value as? NSNumber {
            return value.doubleValue
        }
        if let value = value as? String {
            return Double(value)
        }
        return nil
    }
}
