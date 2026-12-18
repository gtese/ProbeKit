import Foundation

public enum PingTargetError: Error, Equatable, LocalizedError, Sendable {
    case empty
    case invalid(String)
    case tooMany(Int)

    public var errorDescription: String? {
        switch self {
        case .empty:
            L10n.t("请输入至少一个 Ping 目标地址。", "Enter at least one Ping target.")
        case let .invalid(value):
            L10n.t("无法识别目标地址“\(value)”。", "Invalid target “\(value)”.")
        case let .tooMany(count):
            L10n.t("当前输入了 \(count) 个地址，单次最多支持 \(PingTargetParser.maximumTargets) 个。", "\(count) addresses entered; at most \(PingTargetParser.maximumTargets) are supported.")
        }
    }
}

public enum PingTargetParser {
    public static let maximumTargets = 8

    public static func parse(_ input: String) -> Result<[String], PingTargetError> {
        let separators = CharacterSet.whitespacesAndNewlines.union(
            CharacterSet(charactersIn: ",;，；")
        )
        let candidates = input
            .components(separatedBy: separators)
            .filter { !$0.isEmpty }

        guard !candidates.isEmpty else {
            return .failure(.empty)
        }

        var targets: [String] = []
        var seen = Set<String>()
        for candidate in candidates {
            guard
                !candidate.hasPrefix("-"),
                candidate.count <= 253,
                !candidate.contains(where: { "/?#@\"\\".contains($0) })
            else {
                return .failure(.invalid(candidate))
            }
            let key = candidate.lowercased()
            guard seen.insert(key).inserted else {
                continue
            }
            targets.append(candidate)
            if targets.count > maximumTargets {
                return .failure(.tooMany(targets.count))
            }
        }
        return .success(targets)
    }
}
