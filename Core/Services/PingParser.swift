import Foundation

public enum PingParser {
    public static func parse(_ output: String) -> PingResult {
        let samples = captures(
            #"(\d+) bytes from .*icmp_seq=(\d+).*ttl=(\d+).*time=([0-9.]+) ms"#,
            in: output
        ).compactMap { groups -> PingSample? in
            guard
                groups.count == 4,
                let bytes = Int(groups[0]),
                let sequence = Int(groups[1]),
                let ttl = Int(groups[2]),
                let milliseconds = Double(groups[3])
            else {
                return nil
            }
            return PingSample(
                sequence: sequence,
                bytes: bytes,
                ttl: ttl,
                milliseconds: milliseconds
            )
        }

        return PingResult(
            samples: samples,
            summary: parseSummary(output)
        )
    }

    public static func parseSample(_ line: String) -> PingSample? {
        guard let groups = captures(
            #"(\d+) bytes from .*icmp_seq=(\d+).*ttl=(\d+).*time=([0-9.]+) ms"#,
            in: line
        ).first,
        groups.count == 4,
        let bytes = Int(groups[0]),
        let sequence = Int(groups[1]),
        let ttl = Int(groups[2]),
        let milliseconds = Double(groups[3]) else {
            return nil
        }
        return PingSample(
            sequence: sequence,
            bytes: bytes,
            ttl: ttl,
            milliseconds: milliseconds
        )
    }

    public static func parseSequence(_ line: String) -> Int? {
        guard let groups = captures(#"icmp_seq[= ](\d+)"#, in: line).first,
        let sequence = groups.first else {
            return nil
        }
        return Int(sequence)
    }

    public static func parseSummary(_ output: String) -> PingSummary? {
        guard let counts = captures(
            #"(\d+) packets transmitted, (\d+) packets received, ([0-9.]+)% packet loss"#,
            in: output
        ).first,
        counts.count == 3,
        let transmitted = Int(counts[0]),
        let received = Int(counts[1]),
        let loss = Double(counts[2]) else {
            return nil
        }

        let rtt = captures(
            #"round-trip min/avg/max/stddev = ([0-9.]+)/([0-9.]+)/([0-9.]+)/([0-9.]+) ms"#,
            in: output
        ).first

        return PingSummary(
            transmitted: transmitted,
            received: received,
            lossPercent: loss,
            minimum: rtt.flatMap { $0.count == 4 ? Double($0[0]) : nil },
            average: rtt.flatMap { $0.count == 4 ? Double($0[1]) : nil },
            maximum: rtt.flatMap { $0.count == 4 ? Double($0[2]) : nil },
            standardDeviation: rtt.flatMap { $0.count == 4 ? Double($0[3]) : nil }
        )
    }

    private static func captures(
        _ pattern: String,
        in text: String
    ) -> [[String]] {
        guard let expression = try? NSRegularExpression(pattern: pattern) else {
            return []
        }
        let fullRange = NSRange(text.startIndex..., in: text)
        return expression.matches(in: text, range: fullRange).compactMap { match in
            guard match.numberOfRanges > 1 else {
                return nil
            }
            return (1..<match.numberOfRanges).compactMap { index in
                guard
                    let range = Range(match.range(at: index), in: text)
                else {
                    return nil
                }
                return String(text[range])
            }
        }
    }
}
