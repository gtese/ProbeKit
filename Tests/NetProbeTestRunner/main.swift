import Foundation
import NetProbeCore

var passedTests = 0
var failedTests: [String] = []

@MainActor
func expect(
    _ condition: Bool,
    _ message: String,
    file: StaticString = #file,
    line: UInt = #line
) {
    guard !condition else {
        return
    }
    failedTests.append("\(file):\(line) — \(message)")
}

@MainActor
func run(_ name: String, _ body: () -> Void) {
    let before = failedTests.count
    body()
    if failedTests.count == before {
        passedTests += 1
        print("PASS  \(name)")
    } else {
        print("FAIL  \(name)")
    }
}

run("Ping parser: samples, timeout, and statistics") {
    let output = """
    PING 1.1.1.1 (1.1.1.1): 56 data bytes
    64 bytes from 1.1.1.1: icmp_seq=0 ttl=57 time=12.345 ms
    Request timeout for icmp_seq 1
    64 bytes from 1.1.1.1: icmp_seq=2 ttl=57 time=14.250 ms

    --- 1.1.1.1 ping statistics ---
    3 packets transmitted, 2 packets received, 33.3% packet loss
    round-trip min/avg/max/stddev = 12.345/13.298/14.250/0.953 ms
    """
    let result = PingParser.parse(output)

    expect(result.samples == [
        PingSample(sequence: 0, bytes: 64, ttl: 57, milliseconds: 12.345),
        PingSample(sequence: 2, bytes: 64, ttl: 57, milliseconds: 14.25)
    ], "samples mismatch")
    expect(result.summary?.transmitted == 3, "transmitted count")
    expect(result.summary?.received == 2, "received count")
    expect(result.summary?.lossPercent == 33.3, "loss percent")
    expect(result.summary?.minimum == 12.345, "minimum")
    expect(result.summary?.average == 13.298, "average")
    expect(result.summary?.maximum == 14.25, "maximum")
    expect(result.summary?.standardDeviation == 0.953, "stddev")
}

run("Ping parser: total packet loss") {
    let output = """
    --- 192.0.2.1 ping statistics ---
    2 packets transmitted, 0 packets received, 100.0% packet loss
    """
    let summary = PingParser.parse(output).summary

    expect(summary?.transmitted == 2, "transmitted")
    expect(summary?.received == 0, "received")
    expect(summary?.lossPercent == 100, "loss")
    expect(summary?.average == nil, "average must be nil")
}

if !failedTests.isEmpty {
    for failure in failedTests {
        print("  \(failure)")
    }
    print("\n\(passedTests) passed, \(failedTests.count) assertions failed")
    exit(1)
}

print("\n\(passedTests) tests passed")
