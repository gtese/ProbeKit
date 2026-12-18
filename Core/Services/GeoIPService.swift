import Foundation

public struct GeoIPService: Sendable {
    public init() {}

    public func lookup(ip input: String) async throws -> GeoIPResult {
        let ip = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard ip.isEmpty || IPAddressClassifier.isValid(ip) else {
            throw ProbeError.message(
                L10n.t("请输入有效的 IPv4 或 IPv6 地址，留空可查询当前公网 IP。", "Enter a valid IPv4 or IPv6 address, or leave empty for your public IP.")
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
        request.setValue("MacNetworkTool/1.0", forHTTPHeaderField: "User-Agent")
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
