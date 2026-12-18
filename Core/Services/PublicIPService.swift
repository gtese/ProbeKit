import Foundation

public struct PublicIPService: Sendable {
    public init() {}

    public func fetch() async throws -> PublicIPResult {
        let endpoints = [
            ("https://api.ipify.org?format=json", "api.ipify.org"),
            ("https://api64.ipify.org?format=json", "api64.ipify.org")
        ]
        var lastError: Error?

        for (urlString, provider) in endpoints {
            do {
                guard let url = URL(string: urlString) else {
                    continue
                }
                var request = URLRequest(url: url)
                request.timeoutInterval = 8
                request.setValue("MacNetworkTool/1.0", forHTTPHeaderField: "User-Agent")
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse,
                      (200..<300).contains(http.statusCode) else {
                    throw ProbeError.message(
                        L10n.t("公网 IP 服务返回异常响应。", "Public IP service returned an invalid response.")
                    )
                }
                guard let address = Self.parseIPResponse(data),
                      IPAddressClassifier.isValid(address) else {
                    throw ProbeError.message(
                        L10n.t("无法解析公网 IP 响应。", "Could not parse the public IP response.")
                    )
                }
                return PublicIPResult(
                    address: address,
                    family: IPAddressClassifier.classify(address),
                    provider: provider
                )
            } catch {
                lastError = error
            }
        }

        throw lastError ?? ProbeError.message(
            L10n.t("无法获取公网 IP，请检查网络连接。", "Unable to get public IP. Check your network connection.")
        )
    }

    public static func parseIPResponse(_ data: Data) -> String? {
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let ip = object["ip"] as? String {
            return ip.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let text = String(data: data, encoding: .utf8) {
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        }
        return nil
    }
}
