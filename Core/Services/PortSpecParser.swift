import Foundation

public enum PortSpecError: Error, Equatable, CustomStringConvertible, Sendable {
    case empty
    case malformed(String)
    case invalidPort(String)
    case reversedRange(String)
    case tooManyPorts(Int)

    public var description: String {
        switch self {
        case .empty:
            L10n.t("请输入至少一个端口。", "Enter at least one port.")
        case let .malformed(value):
            L10n.t("无法识别端口项“\(value)”。", "Cannot parse port item “\(value)”.")
        case let .invalidPort(value):
            L10n.t("端口“\(value)”超出 1–65535。", "Port “\(value)” is outside 1–65535.")
        case let .reversedRange(value):
            L10n.t("端口范围“\(value)”起点大于终点。", "Port range “\(value)” starts after its end.")
        case let .tooManyPorts(count):
            L10n.t("展开后共有 \(count) 个端口，单次最多支持 256 个。", "Expanded to \(count) ports; at most 256 are supported per run.")
        }
    }
}

public enum PortSpecParser {
    public static func parse(_ input: String) -> Result<[UInt16], PortSpecError> {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .failure(.empty)
        }

        var ports = Set<Int>()
        for rawPart in trimmed.split(separator: ",", omittingEmptySubsequences: false) {
            let part = rawPart.trimmingCharacters(in: .whitespaces)
            guard !part.isEmpty else {
                return .failure(.malformed(String(rawPart)))
            }

            let bounds = part.split(separator: "-", omittingEmptySubsequences: false)
            if bounds.count == 1 {
                guard let port = parsePort(bounds[0]) else {
                    return .failure(portError(bounds[0]))
                }
                ports.insert(port)
            } else if bounds.count == 2 {
                guard
                    let start = parsePort(bounds[0]),
                    let end = parsePort(bounds[1])
                else {
                    return .failure(portError(bounds[0].isEmpty ? bounds[1] : bounds[0]))
                }
                guard start <= end else {
                    return .failure(.reversedRange(part))
                }
                if ports.count + (end - start + 1) > 256 {
                    return .failure(.tooManyPorts(ports.count + (end - start + 1)))
                }
                ports.formUnion(start...end)
            } else {
                return .failure(.malformed(part))
            }
            if ports.count > 256 {
                return .failure(.tooManyPorts(ports.count))
            }
        }

        return .success(ports.sorted().compactMap(UInt16.init))
    }

    private static func parsePort<S: StringProtocol>(
        _ value: S
    ) -> Int? {
        guard
            !value.isEmpty,
            value.allSatisfy(\.isNumber),
            let port = Int(value),
            (1...65535).contains(port)
        else {
            return nil
        }
        return port
    }

    private static func portError<S: StringProtocol>(_ value: S) -> PortSpecError {
        let text = String(value)
        if text.allSatisfy(\.isNumber), let port = Int(text), !(1...65535).contains(port) {
            return .invalidPort(text)
        }
        return .malformed(text)
    }
}
