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

@MainActor
func runAsync(
    _ name: String,
    _ body: @escaping @MainActor () async -> Void
) async {
    let before = failedTests.count
    await body()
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

run("Traceroute parser: hops, latency, and timeouts") {
    let output = """
    traceroute to 1.1.1.1 (1.1.1.1), 20 hops max, 52 byte packets
     1  192.168.9.1  1.234 ms
     2  * * *
     3  10.10.0.1  2.345 ms
    """
    let hops = TracerouteParser.parse(output)

    expect(hops.count == 3, "hop count")
    expect(hops[0] == RouteHop(number: 1, addresses: ["192.168.9.1"], rtts: [1.234], isTimeout: false), "first hop")
    expect(hops[1].isTimeout, "second hop timeout")
    expect(hops[2].rtts == [2.345], "third hop RTT")
}

run("Default route parser: gateway, interface, and MTU") {
    let output = """
       route to: default
    destination: default
           mask: default
        gateway: 192.168.9.1
      interface: en0
          flags: <UP,GATEWAY,DONE,STATIC,PRCLONING,GLOBAL>
     recvpipe  sendpipe  ssthresh  rtt,msec    rttvar  hopcount      mtu     expire
           0         0         0         0         0         0      1500         0
    """
    let route = DefaultRouteParser.parse(output)

    expect(route?.gateway == "192.168.9.1", "gateway")
    expect(route?.interface == "en0", "interface")
    expect(route?.mtu == 1500, "mtu")
}

run("Port specification: ranges, deduplication, and validation") {
    let parsed = try? PortSpecParser.parse("443,22,80,8000-8002,80").get()
    expect(parsed == [22, 80, 443, 8000, 8001, 8002], "range result")
    expect((try? PortSpecParser.parse("0").get()) == nil, "port zero rejected")
    expect((try? PortSpecParser.parse("65536").get()) == nil, "65536 rejected")
    expect((try? PortSpecParser.parse("80-70").get()) == nil, "reversed range rejected")
    expect((try? PortSpecParser.parse("abc").get()) == nil, "text rejected")
    expect((try? PortSpecParser.parse("1-257").get()) == nil, "more than 256 rejected")
}

run("UDP outcomes distinguish response, unreachable, and silence") {
    expect(UDPProbeOutcome.response.title == "收到响应", "response title")
    expect(UDPProbeOutcome.unreachable.title == "端口不可达", "unreachable title")
    expect(UDPProbeOutcome.noResponse.title == "无响应 / 无法确认", "silent title")
    expect(UDPProbeOutcome.noResponse.isConclusive == false, "silence is inconclusive")
    expect(UDPProbeOutcome.response.isConclusive, "response is conclusive")
}

await runAsync("Model: ping result updates after a successful run") {
    let fake = DiagnosticsClient(
        ping: { host, count, _ in
            PingResult(
                samples: [
                    PingSample(sequence: 0, bytes: 64, ttl: 64, milliseconds: 0.1)
                ],
                summary: PingSummary(
                    transmitted: count,
                    received: 1,
                    lossPercent: 0,
                    minimum: 0.1,
                    average: 0.1,
                    maximum: 0.1,
                    standardDeviation: 0
                )
            )
        },
        ports: { _, _, _, _ in [] },
        route: { _ in RouteSnapshot(hops: [], defaultRoute: nil) },
        interfaces: { [] }
    )
    let model = NetProbeModel(client: fake)
    model.targetHost = "127.0.0.1"

    await model.runSelected()

    expect(model.pingResult?.summary?.received == 1, "ping result")
    expect(model.isRunning == false, "run finished")
    expect(model.interactionError == nil, "no interaction error")
}

await runAsync("Model: invalid host is rejected before starting") {
    let fake = DiagnosticsClient(
        ping: { _, _, _ in throw ProbeError.message("must not run") },
        ports: { _, _, _, _ in [] },
        route: { _ in throw ProbeError.message("must not run") },
        interfaces: { [] }
    )
    let model = NetProbeModel(client: fake)
    model.targetHost = "   "

    await model.runSelected()

    expect(model.interactionError != nil, "validation error")
    expect(model.isRunning == false, "not running")
}

await runAsync("Model: invalid port expression stops before probing") {
    let fake = DiagnosticsClient(
        ping: { _, _, _ in throw ProbeError.message("must not run") },
        ports: { _, _, _, _ in throw ProbeError.message("must not run") },
        route: { _ in throw ProbeError.message("must not run") },
        interfaces: { [] }
    )
    let model = NetProbeModel(client: fake)
    model.selectedTool = .ports
    model.portSpec = "80-70"

    await model.runSelected()

    expect(model.interactionError?.contains("起点大于终点") == true, "range error")
    expect(model.isRunning == false, "not running")
}

await runAsync("Model: switching tools retains completed results") {
    let route = RouteSnapshot(
        hops: [RouteHop(number: 1, addresses: ["127.0.0.1"], rtts: [0.1], isTimeout: false)],
        defaultRoute: nil
    )
    let fake = DiagnosticsClient(
        ping: { _, _, _ in PingResult(samples: [], summary: nil) },
        ports: { _, _, _, _ in [] },
        route: { _ in route },
        interfaces: { [] }
    )
    let model = NetProbeModel(client: fake)
    model.selectedTool = .route
    await model.runSelected()

    model.selectedTool = .ports

    expect(model.routeHops.count == 1, "route result retained")
}

if !failedTests.isEmpty {
    for failure in failedTests {
        print("  \(failure)")
    }
    print("\n\(passedTests) passed, \(failedTests.count) assertions failed")
    exit(1)
}

print("\n\(passedTests) tests passed")
