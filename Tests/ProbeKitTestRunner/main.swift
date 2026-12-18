import Darwin
import Foundation
import ProbeKitCore

L10n.language = .chinese

var passedTests = 0
var failedTests: [String] = []

if CommandLine.arguments.contains("--online-smoke") {
    do {
        let publicIP = try await PublicIPService().fetch()
        print("PASS  Online public IP: \(publicIP.family.rawValue) via \(publicIP.provider)")

        let recursive = try await DNSLookupService().lookup(
            domain: "example.com",
            mode: .normal
        )
        guard !recursive.records.isEmpty else {
            throw ProbeError.message("recursive DNS returned no records")
        }
        print("PASS  Online recursive DNS: \(recursive.records.count) records")

        let authoritative = try await DNSLookupService().lookup(
            domain: "example.com",
            mode: .authoritative
        )
        guard !authoritative.records.isEmpty, !authoritative.servers.isEmpty else {
            throw ProbeError.message("authoritative DNS returned no records")
        }
        print("PASS  Online authoritative DNS: \(authoritative.records.count) records via \(authoritative.servers.count) servers")

        let geo = try await GeoIPService().lookup(ip: "example.com")
        guard IPAddressClassifier.isValid(geo.ip),
              !geo.country.isEmpty,
              !geo.provider.isEmpty else {
            throw ProbeError.message("geolocation returned empty result")
        }
        print("PASS  Online geolocation (domain resolved): \(geo.countryCode) via \(geo.provider)")
        exit(0)
    } catch {
        print("FAIL  Online smoke: \(error.localizedDescription)")
        exit(1)
    }
}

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

func openLoopbackListener() -> (descriptor: Int32, port: UInt16)? {
    let descriptor = Darwin.socket(AF_INET, SOCK_STREAM, 0)
    guard descriptor >= 0 else {
        return nil
    }

    var reuse: Int32 = 1
    setsockopt(
        descriptor,
        SOL_SOCKET,
        SO_REUSEADDR,
        &reuse,
        socklen_t(MemoryLayout<Int32>.size)
    )

    var address = sockaddr_in()
    address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
    address.sin_family = sa_family_t(AF_INET)
    address.sin_port = 0
    inet_pton(AF_INET, "127.0.0.1", &address.sin_addr)

    let bindResult = withUnsafePointer(to: &address) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
            Darwin.bind(descriptor, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
        }
    }
    guard bindResult == 0, Darwin.listen(descriptor, 4) == 0 else {
        close(descriptor)
        return nil
    }

    var boundAddress = sockaddr_in()
    var boundLength = socklen_t(MemoryLayout<sockaddr_in>.size)
    let nameResult = withUnsafeMutablePointer(to: &boundAddress) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
            getsockname(descriptor, $0, &boundLength)
        }
    }
    guard nameResult == 0 else {
        close(descriptor)
        return nil
    }

    let port = UInt16(bigEndian: boundAddress.sin_port)
    DispatchQueue.global().async {
        let client = Darwin.accept(descriptor, nil, nil)
        if client >= 0 {
            close(client)
        }
        close(descriptor)
    }
    return (descriptor, port)
}

func openMockServer(
    _ handler: @escaping @Sendable (Int32) -> Void
) -> UInt16? {
    let descriptor = Darwin.socket(AF_INET, SOCK_STREAM, 0)
    guard descriptor >= 0 else {
        return nil
    }

    var reuse: Int32 = 1
    setsockopt(
        descriptor,
        SOL_SOCKET,
        SO_REUSEADDR,
        &reuse,
        socklen_t(MemoryLayout<Int32>.size)
    )

    var address = sockaddr_in()
    address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
    address.sin_family = sa_family_t(AF_INET)
    address.sin_port = 0
    inet_pton(AF_INET, "127.0.0.1", &address.sin_addr)

    let bindResult = withUnsafePointer(to: &address) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
            Darwin.bind(descriptor, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
        }
    }
    guard bindResult == 0, Darwin.listen(descriptor, 4) == 0 else {
        close(descriptor)
        return nil
    }

    var boundAddress = sockaddr_in()
    var boundLength = socklen_t(MemoryLayout<sockaddr_in>.size)
    let nameResult = withUnsafeMutablePointer(to: &boundAddress) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
            getsockname(descriptor, $0, &boundLength)
        }
    }
    guard nameResult == 0 else {
        close(descriptor)
        return nil
    }

    let port = UInt16(bigEndian: boundAddress.sin_port)
    DispatchQueue.global().async {
        let client = Darwin.accept(descriptor, nil, nil)
        if client >= 0 {
            handler(client)
            close(client)
        }
        close(descriptor)
    }
    return port
}

func mockWrite(_ descriptor: Int32, _ text: String) {
    mockWrite(descriptor, Array(text.utf8))
}

func mockWrite(_ descriptor: Int32, _ bytes: [UInt8]) {
    var bytes = bytes
    bytes.withUnsafeMutableBytes { buffer in
        var offset = 0
        while offset < buffer.count {
            let written = Darwin.write(
                descriptor,
                buffer.baseAddress?.advanced(by: offset),
                buffer.count - offset
            )
            guard written > 0 else {
                return
            }
            offset += written
        }
    }
}

func mockReadLine(_ descriptor: Int32) -> String {
    var bytes: [UInt8] = []
    while bytes.count < 65_536 {
        var byte: UInt8 = 0
        let count = Darwin.read(descriptor, &byte, 1)
        guard count == 1 else {
            break
        }
        if byte == 10 {
            break
        }
        if byte != 13 {
            bytes.append(byte)
        }
    }
    return String(decoding: bytes, as: UTF8.self)
}

func mockSMTP(
    descriptor: Int32,
    rejectsCredentials: Bool
) {
    mockWrite(descriptor, "220 localhost ProbeKit test SMTP\r\n")
    while true {
        let line = mockReadLine(descriptor)
        guard !line.isEmpty else {
            return
        }
        let command = line.uppercased()
        if command.hasPrefix("EHLO") || command.hasPrefix("HELO") {
            mockWrite(
                descriptor,
                "250-localhost\r\n250-AUTH PLAIN LOGIN\r\n250 OK\r\n"
            )
        } else if command.hasPrefix("AUTH LOGIN") {
            if command == "AUTH LOGIN" {
                mockWrite(descriptor, "334 VXNlcm5hbWU6\r\n")
                _ = mockReadLine(descriptor)
            }
            mockWrite(descriptor, "334 UGFzc3dvcmQ6\r\n")
            _ = mockReadLine(descriptor)
            if rejectsCredentials {
                mockWrite(descriptor, "535 5.7.8 Authentication credentials invalid\r\n")
            } else {
                mockWrite(descriptor, "235 2.7.0 Authentication successful\r\n")
            }
        } else if command.hasPrefix("AUTH PLAIN") {
            if command == "AUTH PLAIN" {
                mockWrite(descriptor, "334 \r\n")
                _ = mockReadLine(descriptor)
            }
            if rejectsCredentials {
                mockWrite(descriptor, "535 5.7.8 Authentication credentials invalid\r\n")
            } else {
                mockWrite(descriptor, "235 2.7.0 Authentication successful\r\n")
            }
        } else if command.hasPrefix("NOOP") {
            mockWrite(descriptor, "250 2.0.0 OK\r\n")
        } else if command.hasPrefix("QUIT") {
            mockWrite(descriptor, "221 2.0.0 Bye\r\n")
            return
        } else {
            mockWrite(descriptor, "250 2.0.0 OK\r\n")
        }
    }
}

func mockFTP(
    descriptor: Int32,
    rejectsCredentials: Bool
) {
    mockWrite(descriptor, "220 localhost ProbeKit test FTP\r\n")
    while true {
        let line = mockReadLine(descriptor)
        guard !line.isEmpty else {
            return
        }
        let command = line.uppercased()
        if command.hasPrefix("USER ") {
            mockWrite(descriptor, "331 Password required\r\n")
        } else if command.hasPrefix("PASS ") {
            if rejectsCredentials {
                mockWrite(descriptor, "530 Login incorrect\r\n")
            } else {
                mockWrite(descriptor, "230 Login successful\r\n")
            }
        } else if command.hasPrefix("PWD") {
            mockWrite(descriptor, "257 \"/\" is current directory\r\n")
        } else if command.hasPrefix("QUIT") {
            mockWrite(descriptor, "221 Bye\r\n")
            return
        } else {
            mockWrite(descriptor, "200 OK\r\n")
        }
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

run("Ping parser: incremental line and timeout parsing") {
    let sample = PingParser.parseSample(
        "64 bytes from 1.1.1.1: icmp_seq=42 ttl=57 time=12.345 ms"
    )
    expect(sample?.sequence == 42, "sample sequence")
    expect(sample?.milliseconds == 12.345, "sample latency")
    expect(
        PingParser.parseSequence("Request timeout for icmp_seq 17") == 17,
        "timeout sequence"
    )
}

run("Ping targets: multiline, deduplication, validation, and batch limit") {
    let parsed = try? PingTargetParser.parse(
        "1.1.1.1, example.com\n127.0.0.1; 1.1.1.1"
    ).get()
    expect(parsed == ["1.1.1.1", "example.com", "127.0.0.1"], "target order and deduplication")
    expect((try? PingTargetParser.parse("   ").get()) == nil, "empty target rejected")
    expect((try? PingTargetParser.parse("-bad-target").get()) == nil, "option-like target rejected")
    expect(
        (try? PingTargetParser.parse(
            "1,2,3,4,5,6,7,8,9"
        ).get()) == nil,
        "more than eight targets rejected"
    )

    let model = ProbeKitModel()
    expect(model.pingCount == 100, "100 packets is the default")
    expect(model.pingLimitEnabled == false, "unlimited ping is the default")
    expect(model.targetHost == "example.com", "default shared target is example.com")
    expect(model.pingTargetsInput == "example.com", "default Ping target is example.com")
    expect(model.portMode == .common && model.transport == .tcp, "port scan defaults")
    expect(model.serviceAuthService == .smtp && model.serviceAuthPort == 587, "login defaults")
    expect(model.whoisServer.isEmpty, "WHOIS auto server default")
    expect(model.subnetInput == "192.168.1.0/24", "subnet default")
    expect(model.dnsMode == .normal && !model.dnsWatchEnabled, "DNS defaults")
    expect(
        model.bandwidthMode == .server
            && model.bandwidthPort == 5_201
            && model.bandwidthStreams == 4,
        "bandwidth defaults"
    )
    expect(
        model.networkCalculatorIP == "192.168.1.10"
            && model.networkCalculatorMask == "255.255.255.0"
            && model.networkCalculatorDesiredHosts == 254,
        "mask calculator defaults"
    )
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

run("WHOIS query classifier: domain, IP, and ASN") {
    expect(WhoisQueryClassifier.classify("example.com") == .domain, "domain")
    expect(WhoisQueryClassifier.classify("1.1.1.1") == .ipv4, "IPv4")
    expect(WhoisQueryClassifier.classify("2606:4700:4700::1111") == .ipv6, "IPv6")
    expect(WhoisQueryClassifier.classify("AS13335") == .asn, "ASN")
    expect(WhoisQueryClassifier.classify("13335") == .unknown, "number only")
}

run("WHOIS parser: domain registration fields") {
    let output = """
       Domain Name: EXAMPLE.COM
       Registrar WHOIS Server: whois.example-registrar.com
       Updated Date: 2026-01-02T03:04:05Z
       Creation Date: 1995-08-14T04:00:00Z
       Registry Expiry Date: 2027-08-13T04:00:00Z
       Registrar: Example Registrar, Inc.
       Registrar Abuse Contact Email: abuse@example-registrar.com
       Domain Status: clientTransferProhibited https://icann.org/epp#clientTransferProhibited
       Domain Status: clientDeleteProhibited
       Name Server: NS1.EXAMPLE.COM.
       Name Server: ns2.example.com
       Registrant Organization: Example Organization
       Registrant Country: US
       Source: IANA
    """
    let record = WhoisParser.parse(query: "example.com", output: output)

    expect(record.kind == .domain, "record kind")
    expect(record.registrar == "Example Registrar, Inc.", "registrar")
    expect(record.organization == "Example Organization", "organization")
    expect(record.abuseEmail == "abuse@example-registrar.com", "abuse email")
    expect(record.createdAt == "1995-08-14T04:00:00Z", "created date")
    expect(record.expiresAt == "2027-08-13T04:00:00Z", "expiry date")
    expect(record.country == "US", "country")
    expect(record.nameServers == ["NS1.EXAMPLE.COM", "ns2.example.com"], "name servers")
    expect(
        record.statuses == ["clientTransferProhibited", "clientDeleteProhibited"],
        "statuses"
    )
    expect(record.referralServer == "whois.example-registrar.com", "referral server")
}

run("WHOIS parser: IP network ownership and abuse contact") {
    let output = """
    inetnum:        1.0.0.0 - 1.255.255.255
    source:         IANA
    # whois.apnic.net
    inetnum:        1.1.1.0 - 1.1.1.255
    netname:        APNIC-LABS
    country:        AU
    org-name:       APNIC Research and Development
    abuse-mailbox:  helpdesk@example.net
    last-modified:  2023-04-26T22:57:58Z
    route:          1.1.1.0/24
    origin:         AS13335
    source:         APNIC
    """
    let record = WhoisParser.parse(query: "1.1.1.1", output: output)

    expect(record.kind == .ipv4, "IPv4 record")
    expect(record.queriedServer == "whois.apnic.net", "detected server")
    expect(record.networkRange == "1.1.1.0 - 1.1.1.255", "network range")
    expect(record.networkName == "APNIC-LABS", "network name")
    expect(record.organization == "APNIC Research and Development", "organization")
    expect(record.country == "AU", "country")
    expect(record.abuseEmail == "helpdesk@example.net", "abuse mailbox")
    expect(record.asn == "AS13335", "origin ASN")
    expect(record.updatedAt == "2023-04-26T22:57:58Z", "last modified")
}

run("Subnet parser: CIDR, ranges, host limits, and broadcast exclusion") {
    let slash30 = try? SubnetTargetParser.parse("192.168.1.0/30").get()
    expect(slash30 == ["192.168.1.1", "192.168.1.2"], "/30 excludes network and broadcast")
    let slash31 = try? SubnetTargetParser.parse("192.168.1.0/31").get()
    expect(slash31 == ["192.168.1.0", "192.168.1.1"], "/31 includes both addresses")
    let range = try? SubnetTargetParser.parse("10.0.0.10-10.0.0.12").get()
    expect(range == ["10.0.0.10", "10.0.0.11", "10.0.0.12"], "address range")
    expect((try? SubnetTargetParser.parse("10.0.0.1").get()) == ["10.0.0.1"], "single address")
    expect((try? SubnetTargetParser.parse("192.168.1.2/30").get()) == slash30, "CIDR uses network base")
    expect((try? SubnetTargetParser.parse("10.0.0.20-10.0.0.10").get()) == nil, "reversed range")
    expect((try? SubnetTargetParser.parse("10.0.0.0/21").get()) == nil, "range over 1024 hosts")
    expect((try? SubnetTargetParser.parse("0.0.0.0/0").get()) == nil, "whole IPv4 space rejected")
    expect((try? SubnetTargetParser.parse("300.1.1.1").get()) == nil, "invalid IPv4")
}

run("IPv4 subnet calculator: mask, network, broadcast, and usable IPs") {
    let result = try? IPv4SubnetCalculator.calculate(
        ip: "192.168.1.10",
        mask: "/24"
    ).get()
    expect(result?.prefix == 24, "/24 prefix")
    expect(result?.subnetMask == "255.255.255.0", "/24 mask")
    expect(result?.wildcardMask == "0.0.0.255", "/24 wildcard")
    expect(result?.networkAddress == "192.168.1.0", "/24 network")
    expect(result?.broadcastAddress == "192.168.1.255", "/24 broadcast")
    expect(result?.firstUsableAddress == "192.168.1.1", "first usable")
    expect(result?.lastUsableAddress == "192.168.1.254", "last usable")
    expect(result?.totalAddresses == 256 && result?.usableAddresses == 254, "address counts")
    expect(result?.addressClass == "C" && result?.scope == "私有地址", "class and scope")
    expect(
        result?.binaryMask == "11111111.11111111.11111111.00000000",
        "binary mask"
    )

    let dotted = try? IPv4SubnetCalculator.calculate(
        ip: "10.0.0.5",
        mask: "255.255.255.252"
    ).get()
    expect(dotted?.prefix == 30 && dotted?.usableAddresses == 2, "dotted /30 mask")
    let slash31 = try? IPv4SubnetCalculator.calculate(
        ip: "192.0.2.0",
        mask: "/31"
    ).get()
    expect(slash31?.usableAddresses == 2, "/31 point-to-point")
    let slash32 = try? IPv4SubnetCalculator.calculate(
        ip: "192.0.2.7",
        mask: "/32"
    ).get()
    expect(slash32?.usableAddresses == 1, "/32 single host")
    expect(
        (try? IPv4SubnetCalculator.calculate(ip: "192.168.1.1", mask: "255.0.255.0").get()) == nil,
        "non-contiguous mask rejected"
    )
}

run("IPv4 mask designer: recommend prefix from desired hosts") {
    let design500 = try? IPv4SubnetCalculator.design(
        ip: "192.168.1.10",
        desiredHosts: 500
    ).get()
    expect(design500?.calculation.prefix == 23, "500 hosts needs /23")
    expect(design500?.calculation.usableAddresses == 510, "/23 usable hosts")
    expect(design500?.calculation.networkAddress == "192.168.0.0", "design network")
    expect(design500?.calculation.broadcastAddress == "192.168.1.255", "design broadcast")
    expect(IPv4SubnetCalculator.prefix(forHosts: 254) == 24, "254 hosts uses /24")
    expect(IPv4SubnetCalculator.prefix(forHosts: 2) == 30, "2 hosts uses traditional /30")
    expect(IPv4SubnetCalculator.prefix(forHosts: 1) == 32, "1 host uses /32")
    expect(IPv4SubnetCalculator.prefix(forHosts: 0) == nil, "zero hosts invalid")
}

run("Localization: Chinese and English switch") {
    let original = L10n.language
    L10n.language = .english
    expect(DiagnosticTool.dns.title == "DNS Lookup", "English DNS title")
    expect(DiagnosticTool.geoIP.title == "IP Geolocation", "English geolocation title")
    expect(DiagnosticTool.subnet.title == "Subnet Scan", "English subnet title")
    expect(L10n.t("中文", "English") == "English", "English helper")
    L10n.language = .chinese
    expect(DiagnosticTool.dns.title == "域名解析", "Chinese DNS title")
    expect(DiagnosticTool.geoIP.title == "IP 归属地", "Chinese geolocation title")
    expect(L10n.t("中文", "English") == "中文", "Chinese helper")
    L10n.language = original
}

run("Public IP: JSON and plain text parsing with family classification") {
    let json = Data(#"{"ip":"203.0.113.7"}"#.utf8)
    expect(PublicIPService.parseIPResponse(json) == "203.0.113.7", "JSON IP")
    expect(PublicIPService.parseIPResponse(Data("2606:4700:4700::1111\n".utf8)) == "2606:4700:4700::1111", "plain IP")
    expect(IPAddressClassifier.classify("203.0.113.7") == .ipv4, "IPv4 family")
    expect(IPAddressClassifier.classify("2606:4700:4700::1111") == .ipv6, "IPv6 family")
    expect(IPAddressClassifier.classify("not-an-ip") == .unknown, "invalid IP")
}

run("GeoIP: ipwho.is and ipapi.co fixture parsing") {
    let ipwho = Data("""
    {
      "success": true,
      "ip": "1.1.1.1",
      "country": "Australia",
      "country_code": "AU",
      "region": "Queensland",
      "city": "Brisbane",
      "latitude": -27.4766,
      "longitude": 153.0166,
      "timezone": {"id": "Australia/Brisbane"},
      "connection": {"asn": 13335, "org": "APNIC Research", "isp": "Cloudflare"}
    }
    """.utf8)
    let first = GeoIPService.parseIPWho(ipwho)
    expect(first?.ip == "1.1.1.1", "ipwho IP")
    expect(first?.countryCode == "AU" && first?.city == "Brisbane", "ipwho location")
    expect(first?.asn == "AS13335", "ipwho ASN")
    expect(first?.provider == "ipwho.is", "ipwho provider")

    let ipapi = Data("""
    {
      "ip": "8.8.8.8",
      "country_name": "United States",
      "country_code": "US",
      "region": "California",
      "city": "Mountain View",
      "org": "Google LLC",
      "asn": "AS15169",
      "latitude": 37.4,
      "longitude": -122.07,
      "timezone": "America/Los_Angeles"
    }
    """.utf8)
    let fallback = GeoIPService.parseIPAPI(ipapi)
    expect(fallback?.ip == "8.8.8.8", "ipapi IP")
    expect(fallback?.asn == "AS15169", "ipapi ASN")
    expect(fallback?.provider == "ipapi.co", "ipapi provider")
}

run("DNS: dig answer parsing and 0x20 query casing") {
    let output = """
    example.com.        300 IN A     93.184.216.34
    example.com.        300 IN AAAA  2606:2800:220:1:248:1893:25c8:1946
    example.com.        300 IN MX    10 mail.example.com.
    example.com.        300 IN TXT   "v=spf1 -all"
    www.example.com.    300 IN CNAME example.com.
    example.com.        300 IN NS    a.iana-servers.net.
    """
    let records = DigOutputParser.parse(output)
    expect(records.count == 6, "six DNS records")
    expect(records.contains { $0.type == .a && $0.value == "93.184.216.34" && $0.ttl == 300 }, "A record")
    expect(records.contains { $0.type == .aaaa && $0.value.hasPrefix("2606:") }, "AAAA record")
    expect(records.contains { $0.type == .mx && $0.value == "10 mail.example.com" }, "MX record")
    expect(records.contains { $0.type == .txt && $0.value == "v=spf1 -all" }, "TXT record")
    expect(records.contains { $0.type == .cname && $0.value == "example.com" }, "CNAME record")
    expect(records.contains { $0.type == .ns && $0.value == "a.iana-servers.net" }, "NS record")

    let mixed = DNSLookupService.mixedCaseName("www.example.com", seed: 42)
    expect(mixed.lowercased() == "www.example.com", "mixed case preserves name")
    expect(mixed != mixed.lowercased(), "mixed case is applied")
    L10n.language = .chinese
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

run("Port presets: common, service, well-known, and exhaustive ranges") {
    let commonTCP = PortCatalog.ports(for: .common, transport: .tcp)
    let commonUDP = PortCatalog.ports(for: .common, transport: .udp)
    let servicesTCP = PortCatalog.ports(for: .services, transport: .tcp)
    let wellKnown = PortCatalog.ports(for: .wellKnown, transport: .tcp)
    let all = PortCatalog.ports(for: .all, transport: .tcp)

    expect(commonTCP.contains(22) && commonTCP.contains(80) && commonTCP.contains(443), "common TCP ports")
    expect(commonUDP.contains(53) && commonUDP.contains(123), "common UDP ports")
    expect(servicesTCP.count > commonTCP.count, "service catalog extends common ports")
    expect(servicesTCP.contains(3306) && servicesTCP.contains(5432) && servicesTCP.contains(6379), "service ports")
    expect(wellKnown.count == 1024 && wellKnown.first == 1 && wellKnown.last == 1024, "1–1024")
    expect(all.count == 65535 && all.first == 1 && all.last == 65535, "all ports")

    let allPlan = try? PortCatalog.plan(for: .all, customSpec: "", transport: .tcp).get()
    let commonPlan = try? PortCatalog.plan(for: .common, customSpec: "", transport: .tcp).get()
    expect(allPlan?.onlyDetected == true, "full scan keeps detected ports only")
    expect(allPlan?.maxConcurrency == 128, "full scan concurrency")
    expect(commonPlan?.onlyDetected == false, "preset scans keep complete results")
}

run("UDP outcomes distinguish response, unreachable, and silence") {
    expect(UDPProbeOutcome.response.title == "收到响应", "response title")
    expect(UDPProbeOutcome.unreachable.title == "端口不可达", "unreachable title")
    expect(UDPProbeOutcome.noResponse.title == "无响应 / 无法确认", "silent title")
    expect(UDPProbeOutcome.noResponse.isConclusive == false, "silence is inconclusive")
    expect(UDPProbeOutcome.response.isConclusive, "response is conclusive")
}

run("UDP protocol probes: protocol-specific payloads for responsive services") {
    let dns = UDPProbeCatalog.profile(for: 53)
    expect(dns?.name == "DNS", "DNS profile")
    expect(dns?.payload.count == 29, "example.com DNS query size")
    expect(dns?.payload.last == 1, "DNS A IN query")

    let ntp = UDPProbeCatalog.profile(for: 123)
    expect(ntp?.payload.count == 48 && ntp?.payload.first == 0x1B, "NTP client request")

    let snmp = UDPProbeCatalog.profile(for: 161)
    expect(snmp?.payload.starts(with: [0x30, 0x26]) == true, "SNMP sequence")
    expect(String(decoding: snmp?.payload.dropFirst(7).prefix(6) ?? [], as: UTF8.self) == "public", "SNMP public community")

    let stun = UDPProbeCatalog.profile(for: 3478)
    expect(stun?.payload.count == 20, "STUN binding request")
    expect(Array(stun?.payload.dropFirst(4).prefix(4) ?? []) == [0x21, 0x12, 0xA4, 0x42], "STUN magic cookie")

    expect(UDPProbeCatalog.profile(for: 69)?.payload.starts(with: [0x00, 0x01]) == true, "TFTP read request")
    expect(UDPProbeCatalog.profile(for: 137)?.payload.count == 19, "NetBIOS name query")
    expect(UDPProbeCatalog.profile(for: 5353)?.name == "mDNS", "mDNS profile")
    expect(UDPProbeCatalog.profile(for: 5355)?.name == "LLMNR", "LLMNR profile")
    expect(UDPProbeCatalog.profile(for: 5683)?.name == "CoAP", "CoAP profile")
    expect(UDPProbeCatalog.profile(for: 11211)?.name == "Memcached", "Memcached UDP profile")
    expect(UDPProbeCatalog.profile(for: 9999) == nil, "unknown UDP port uses generic payload")
}

run("Service authentication: protocol-specific optional parameters") {
    let options = ServiceAuthOptions(
        ftpAccount: "billing",
        smtpAuthIdentity: "sender@example.com",
        loginMechanism: .cramMD5,
        ldapBaseDN: "dc=example,dc=com",
        ldapSearchScope: .sub,
        ldapFilter: "(uid=alice)",
        imapMailbox: "INBOX"
    )
    let request = ServiceAuthRequest(
        host: "example.com",
        port: 587,
        service: .smtp,
        security: .startTLS,
        username: "alice",
        password: "fixture",
        options: options
    )

    expect(request.options == options, "options carried by request")
    expect(options.loginMechanism.curlLoginOption == "AUTH=CRAM-MD5", "SMTP auth mechanism")
    expect(LDAPSearchScope.sub.rawValue == "sub", "LDAP scope")
    expect(ServiceAuthMechanism.automatic.curlLoginOption == nil, "automatic auth negotiation")
}

run("Service authentication: TLS policy and exit classification") {
    expect(
        ServiceSecurityPolicy.automatic
            .resolved(service: .smtp, port: 465) == .implicitTLS,
        "SMTP 465 uses implicit TLS"
    )
    expect(
        ServiceSecurityPolicy.automatic
            .resolved(service: .smtp, port: 587) == .startTLS,
        "SMTP 587 requires STARTTLS"
    )
    expect(
        ServiceSecurityPolicy.none
            .resolved(service: .ldap, port: 389) == .none,
        "explicit plaintext policy retained"
    )
    expect(
        ServiceSecurityPolicy.automatic
            .resolved(service: .ldap, port: 389) == .none,
        "LDAP 389 defaults to plain bind"
    )
    expect(
        ServiceSecurityPolicy.automatic
            .resolved(service: .ldap, port: 636) == .implicitTLS,
        "LDAP 636 defaults to LDAPS"
    )
    expect(ServiceAuthProbeService.outcome(forExitStatus: 0) == .authenticated, "success")
    expect(ServiceAuthProbeService.outcome(forExitStatus: 67) == .rejected, "login denied")
    expect(ServiceAuthProbeService.outcome(forExitStatus: 38) == .rejected, "LDAP bind denied")
    expect(ServiceAuthProbeService.outcome(forExitStatus: 90) == .tlsFailure, "TLS pin mismatch")
    expect(ServiceAuthProbeService.outcome(forExitStatus: 28) == .timeout, "timeout")
    expect(ServiceAuthProbeService.outcome(forExitStatus: 60) == .tlsFailure, "certificate")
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
    let model = ProbeKitModel(client: fake)
    model.pingTargetsInput = "127.0.0.1"
    model.pingCount = 4
    model.pingLimitEnabled = true

    await model.runSelected()

    expect(model.pingResult?.summary?.received == 1, "ping result")
    expect(model.pingRuns.count == 1, "single target run")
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
    let model = ProbeKitModel(client: fake)
    model.selectedTool = .route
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
    let model = ProbeKitModel(client: fake)
    model.selectedTool = .ports
    model.portMode = .custom
    model.portSpec = "80-70"

    await model.runSelected()

    expect(model.interactionError?.contains("起点大于终点") == true, "range error")
    expect(model.isRunning == false, "not running")
}

await runAsync("Model: exhaustive scan lists only detected ports") {
    let fake = DiagnosticsClient(
        ping: { _, _, _ in PingResult(samples: [], summary: nil) },
        ports: { _, _, _, _ in [] },
        route: { _ in RouteSnapshot(hops: [], defaultRoute: nil) },
        interfaces: { [] },
        portStream: { _, _, _, _, _ in
            AsyncThrowingStream { continuation in
                continuation.yield(
                    PortProbeResult(
                        port: 80,
                        transport: .tcp,
                        outcome: TCPProbeOutcome.open.title,
                        latencyMilliseconds: 0.4,
                        detail: "open"
                    )
                )
                continuation.yield(
                    PortProbeResult(
                        port: 81,
                        transport: .tcp,
                        outcome: TCPProbeOutcome.refused.title,
                        latencyMilliseconds: 0.2,
                        detail: "refused"
                    )
                )
                continuation.finish()
            }
        }
    )
    let model = ProbeKitModel(client: fake)
    model.selectedTool = .ports
    model.portMode = .all

    await model.runSelected()

    expect(model.portResults.map(\.port) == [80], "only detected port retained")
    expect(model.portProgress == 2, "progress counts every completed probe")
    expect(model.lastPortMode == .all, "mode recorded for result presentation")
}

await runAsync("Model: service authentication result and password clearing") {
    let fake = DiagnosticsClient(
        ping: { _, _, _ in PingResult(samples: [], summary: nil) },
        ports: { _, _, _, _ in [] },
        route: { _ in RouteSnapshot(hops: [], defaultRoute: nil) },
        interfaces: { [] },
        serviceAuth: { request in
            ServiceAuthResult(
                service: request.service,
                host: request.host,
                port: request.port,
                security: .startTLS,
                outcome: .authenticated,
                detail: "accepted",
                durationMilliseconds: 1
            )
        }
    )
    let model = ProbeKitModel(client: fake)
    model.selectedTool = .serviceAuth
    model.targetHost = "127.0.0.1"
    model.serviceAuthService = .smtp
    model.serviceAuthPort = 587
    model.serviceAuthUsername = "demo@example.com"
    model.serviceAuthPassword = "temporary-password"
    model.serviceAuthOptions.smtpAuthIdentity = "sender@example.com"
    model.serviceAuthOptions.loginMechanism = .plain
    model.serviceAuthClearsPassword = true

    await model.runSelected()

    expect(model.serviceAuthResult?.outcome == .authenticated, "authenticated result")
    expect(model.serviceAuthPassword.isEmpty, "password cleared after test")
    expect(model.serviceAuthResult?.detail.contains("temporary-password") == false, "password not retained")
    expect(DiagnosticTool.serviceAuth.title == "登录检测", "service login is a separate tool")
}

await runAsync("Model: multiple ping targets update independently") {
    let fake = DiagnosticsClient(
        ping: { _, _, _ in throw ProbeError.message("legacy action must not run") },
        ports: { _, _, _, _ in [] },
        route: { _ in RouteSnapshot(hops: [], defaultRoute: nil) },
        interfaces: { [] },
        pingStream: { _, count, _ in
            AsyncThrowingStream { continuation in
                let transmitted = count ?? 1
                let sampleCount = min(transmitted, 3)
                let samples = (0..<sampleCount).map {
                    PingSample(
                        sequence: $0,
                        bytes: 64,
                        ttl: 64,
                        milliseconds: 0.1 + Double($0)
                    )
                }
                for sample in samples {
                    continuation.yield(.sample(sample))
                }
                continuation.yield(
                    .completed(
                        PingResult(
                            samples: samples,
                            summary: PingSummary(
                                transmitted: transmitted,
                                received: samples.count,
                                lossPercent: Double(transmitted - samples.count) / Double(transmitted) * 100,
                                minimum: 0.1,
                                average: 1.1,
                                maximum: 2.1,
                                standardDeviation: 0.8
                            )
                        )
                    )
                )
                continuation.finish()
            }
        }
    )
    let model = ProbeKitModel(client: fake)
    model.pingTargetsInput = "one.example, two.example\none.example"
    model.pingLimitEnabled = true
    model.pingCount = 4
    model.pingInterval = 0.2

    await model.runSelected()

    expect(model.pingRuns.map(\.host) == ["one.example", "two.example"], "deduplicated target runs")
    expect(model.pingRuns.allSatisfy { $0.status == .completed }, "all targets completed")
    expect(model.pingRuns.allSatisfy { $0.samples.count == 3 }, "each target has live samples")
    expect(model.selectedPingTarget == "one.example", "first target selected")
    expect(model.pingResult?.summary?.transmitted == 4, "single-result compatibility view")
}

await runAsync("Model: WHOIS query uses optional server and stores record") {
    let fake = DiagnosticsClient(
        ping: { _, _, _ in PingResult(samples: [], summary: nil) },
        ports: { _, _, _, _ in [] },
        route: { _ in RouteSnapshot(hops: [], defaultRoute: nil) },
        interfaces: { [] },
        whois: { query, server in
            WhoisRecord(
                query: query,
                kind: .domain,
                queriedServer: server.isEmpty ? "whois.example" : server,
                referralServer: nil,
                registrar: "Example Registrar",
                organization: nil,
                networkName: nil,
                networkRange: nil,
                asn: nil,
                country: "US",
                abuseEmail: nil,
                createdAt: nil,
                updatedAt: nil,
                expiresAt: nil,
                nameServers: [],
                statuses: [],
                source: "TEST",
                rawText: "Domain Name: example.com"
            )
        }
    )
    let model = ProbeKitModel(client: fake)
    model.selectedTool = .whois
    model.targetHost = "example.com"
    model.whoisServer = "whois.test"

    await model.runSelected()

    expect(model.whoisRecord?.query == "example.com", "WHOIS query")
    expect(model.whoisRecord?.queriedServer == "whois.test", "custom WHOIS server")
    expect(model.whoisRecord?.registrar == "Example Registrar", "registrar")
    expect(model.whoisError == nil, "no WHOIS error")
    expect(model.isRunning == false, "WHOIS finished")
}

await runAsync("Model: subnet scan updates detected and not-detected targets") {
    let fake = DiagnosticsClient(
        ping: { _, _, _ in PingResult(samples: [], summary: nil) },
        ports: { _, _, _, _ in [] },
        route: { _ in RouteSnapshot(hops: [], defaultRoute: nil) },
        interfaces: { [] },
        subnetScan: { request in
            AsyncThrowingStream { continuation in
                for target in request.targets {
                    let detected = target.hasSuffix(".1")
                    continuation.yield(
                        SubnetScanResult(
                            address: target,
                            detected: detected,
                            openPorts: detected ? request.ports : [],
                            latencyMilliseconds: detected ? 0.2 : nil,
                            detail: detected ? "开放端口 80" : "未检测到开放端口"
                        )
                    )
                }
                continuation.finish()
            }
        }
    )
    let model = ProbeKitModel(client: fake)
    model.selectedTool = .subnet
    model.subnetInput = "192.168.0.0/30"
    model.subnetMode = .ports
    model.subnetPortSpec = "80"

    await model.runSelected()

    expect(model.subnetTargets.map(\.address) == ["192.168.0.1", "192.168.0.2"], "subnet targets")
    expect(model.subnetTargets[0].status == .detected, "open port target is detected")
    expect(model.subnetTargets[1].status == .notDetected, "closed port target is not detected")
    expect(model.subnetTargets[0].openPorts == [80], "open port stored")
    expect(model.subnetProgress == 2, "subnet progress")
    expect(model.lastSubnetMode == .ports, "last subnet mode")
    expect(model.lastSubnetPorts == [80], "last subnet ports")
}

await runAsync("Model: local network loads public IP alongside interfaces") {
    let fake = DiagnosticsClient(
        ping: { _, _, _ in PingResult(samples: [], summary: nil) },
        ports: { _, _, _, _ in [] },
        route: { _ in RouteSnapshot(hops: [], defaultRoute: nil) },
        interfaces: {
            [
                NetworkInterfaceInfo(
                    name: "en0",
                    address: "192.0.2.10",
                    family: "IPv4",
                    isUp: true,
                    isLoopback: false
                )
            ]
        },
        publicIP: {
            PublicIPResult(
                address: "203.0.113.7",
                family: .ipv4,
                provider: "fixture.ip"
            )
        }
    )
    let model = ProbeKitModel(client: fake)
    model.selectedTool = .interfaces

    await model.runSelected()

    expect(model.interfaces.count == 1, "interfaces loaded")
    expect(model.publicIPResult?.address == "203.0.113.7", "public IP loaded")
    expect(model.publicIPError == nil, "no public IP error")
}

await runAsync("Model: DNS normal lookup and long observation change detection") {
    let normalRecords = [
        DNSRecord(name: "example.com", type: .a, ttl: 300, value: "93.184.216.34")
    ]
    let changedRecords = [
        DNSRecord(name: "example.com", type: .a, ttl: 60, value: "93.184.216.35")
    ]
    let fake = DiagnosticsClient(
        ping: { _, _, _ in PingResult(samples: [], summary: nil) },
        ports: { _, _, _, _ in [] },
        route: { _ in RouteSnapshot(hops: [], defaultRoute: nil) },
        interfaces: { [] },
        dnsLookup: { domain, mode in
            DNSLookupResult(
                domain: domain,
                mode: mode,
                records: normalRecords,
                servers: [],
                durationMilliseconds: 3
            )
        },
        dnsObserve: { domain, mode, duration, interval in
            AsyncThrowingStream { continuation in
                continuation.yield(
                    DNSWatchSample(
                        iteration: 1,
                        result: DNSLookupResult(
                            domain: domain,
                            mode: mode,
                            records: normalRecords,
                            servers: ["192.0.2.53"],
                            durationMilliseconds: duration + interval
                        )
                    )
                )
                continuation.yield(
                    DNSWatchSample(
                        iteration: 2,
                        result: DNSLookupResult(
                            domain: domain,
                            mode: mode,
                            records: changedRecords,
                            servers: ["192.0.2.53"],
                            durationMilliseconds: 4
                        )
                    )
                )
                continuation.finish()
            }
        }
    )
    let model = ProbeKitModel(client: fake)
    model.selectedTool = .dns
    model.targetHost = "example.com"
    await model.runSelected()

    expect(model.dnsResult?.domain == "example.com", "normal DNS domain")
    expect(model.dnsObservations.count == 1, "normal lookup observation")
    expect(model.dnsResult?.records.first?.value == "93.184.216.34", "normal A record")

    model.dnsWatchEnabled = true
    model.dnsWatchDuration = .minutes5
    await model.runSelected()

    expect(model.dnsObservations.count == 2, "two observation samples")
    expect(model.dnsObservations[0].changed == false, "first sample baseline")
    expect(model.dnsObservations[1].changed == true, "record change detected")
    expect(model.dnsResult?.mode == .authoritative, "long observation uses authoritative mode")
    expect(model.dnsResult?.records.first?.value == "93.184.216.35", "latest DNS record retained")
}

await runAsync("Model: geolocation lookup stores free engine result") {
    let fake = DiagnosticsClient(
        ping: { _, _, _ in PingResult(samples: [], summary: nil) },
        ports: { _, _, _, _ in [] },
        route: { _ in RouteSnapshot(hops: [], defaultRoute: nil) },
        interfaces: { [] },
        geoIP: { ip in
            GeoIPResult(
                ip: ip,
                country: "Australia",
                countryCode: "AU",
                region: "Queensland",
                city: "Brisbane",
                isp: "Cloudflare",
                organization: "APNIC Research",
                asn: "AS13335",
                latitude: -27.4766,
                longitude: 153.0166,
                timezone: "Australia/Brisbane",
                provider: "ipwho.is"
            )
        }
    )
    let model = ProbeKitModel(client: fake)
    model.selectedTool = .geoIP
    model.targetHost = "1.1.1.1"

    await model.runSelected()

    expect(model.geoIPResult?.ip == "1.1.1.1", "geo IP")
    expect(model.geoIPResult?.countryCode == "AU", "geo country")
    expect(model.geoIPResult?.provider == "ipwho.is", "geo provider")
    expect(model.geoIPError == nil, "no geo error")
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
    let model = ProbeKitModel(client: fake)
    model.selectedTool = .route
    await model.runSelected()

    model.selectedTool = .ports

    expect(model.routeHops.count == 1, "route result retained")
}

await runAsync("Live integration: loopback ping") {
    let service = PingService(runner: CommandRunner())
    let result = try? await service.run(
        host: "127.0.0.1",
        count: 2,
        interval: 1
    )

    expect(result?.summary?.transmitted == 2, "two packets transmitted")
    expect(result?.summary?.received == 2, "two packets received")
    expect(result?.samples.count == 2, "two ping samples")
}

await runAsync("Live integration: streaming ping emits packets while running") {
    let service = PingStreamService()
    var samples: [PingSample] = []
    var arrivalTimes: [Date] = []
    var summary: PingSummary?

    do {
        for try await event in service.stream(
            host: "127.0.0.1",
            count: 3,
            interval: 0.5
        ) {
            switch event {
            case let .sample(sample):
                samples.append(sample)
                arrivalTimes.append(Date())
            case let .completed(result):
                summary = result.summary
            case .timeout, .failed:
                break
            }
        }
    } catch {
        expect(false, "stream failed: \(error.localizedDescription)")
    }

    expect(samples.count == 3, "three live samples")
    expect(summary?.received == 3, "completed summary")
    if let first = arrivalTimes.first, let last = arrivalTimes.last {
        expect(
            last.timeIntervalSince(first) >= 0.7,
            "samples arrive over time instead of only after completion"
        )
    } else {
        expect(false, "missing arrival timestamps")
    }
}

await runAsync("Live integration: unlimited ping stops only when consumer cancels") {
    let service = PingStreamService()
    let stream = service.stream(
        host: "127.0.0.1",
        count: nil,
        interval: 0.3
    )
    var samples = 0
    var completed = false

    do {
        for try await event in stream {
            switch event {
            case .sample:
                samples += 1
                if samples == 2 {
                    break
                }
            case .completed:
                completed = true
            case .timeout, .failed:
                break
            }
            if samples == 2 {
                break
            }
        }
    } catch {
        expect(false, "unlimited stream failed: \(error.localizedDescription)")
    }

    expect(samples == 2, "infinite stream emitted until consumer stopped")
    expect(completed == false, "infinite ping has no automatic completion")
}

await runAsync("Live integration: bandwidth client and server upload/download") {
    let service = BandwidthService()

    func runTransfer(_ direction: BandwidthDirection) async -> BandwidthResult? {
        let serverStream = service.stream(
            request: BandwidthRequest(
                mode: .server,
                direction: direction,
                host: "",
                port: 0,
                durationSeconds: 0,
                streams: 1
            )
        )
        let task = Task { () -> BandwidthResult? in
            do {
                for try await event in serverStream {
                    guard case let .listening(port) = event else {
                        continue
                    }
                    var clientResult: BandwidthResult?
                    let clientStream = service.stream(
                        request: BandwidthRequest(
                            mode: .client,
                            direction: direction,
                            host: "127.0.0.1",
                            port: port,
                            durationSeconds: 0.35,
                            streams: 2
                        )
                    )
                    for try await clientEvent in clientStream {
                        if case let .completed(result) = clientEvent {
                            clientResult = result
                        }
                    }
                    return clientResult
                }
            } catch {
                return nil
            }
            return nil
        }
        return await task.value
    }

    let upload = await runTransfer(.upload)
    let download = await runTransfer(.download)
    expect(upload?.mode == .client, "upload result mode")
    expect((upload?.totalBytes ?? 0) > 0, "upload transferred bytes")
    expect((upload?.megabitsPerSecond ?? 0) > 0, "upload throughput")
    expect(download?.direction == .download, "download result direction")
    expect((download?.totalBytes ?? 0) > 0, "download transferred bytes")
    expect((download?.megabitsPerSecond ?? 0) > 0, "download throughput")
}

await runAsync("Live integration: subnet ICMP discovers loopback") {
    let service = SubnetScanService()
    var results: [SubnetScanResult] = []
    do {
        for try await result in service.stream(
            request: SubnetScanRequest(
                targets: ["127.0.0.1"],
                mode: .alive,
                timeoutSeconds: 1
            )
        ) {
            results.append(result)
        }
    } catch {
        expect(false, "subnet alive scan failed: \(error.localizedDescription)")
    }

    expect(results.first?.detected == true, "loopback is alive")
}

await runAsync("Live integration: subnet port scan detects open TCP listener") {
    guard let listener = openLoopbackListener() else {
        expect(false, "could not start loopback listener")
        return
    }
    let service = SubnetScanService()
    var results: [SubnetScanResult] = []
    do {
        for try await result in service.stream(
            request: SubnetScanRequest(
                targets: ["127.0.0.1"],
                mode: .ports,
                ports: [1, listener.port],
                timeoutSeconds: 0.6
            )
        ) {
            results.append(result)
        }
    } catch {
        expect(false, "subnet port scan failed: \(error.localizedDescription)")
    }

    expect(results.first?.detected == true, "listener port detected")
    expect(results.first?.openPorts == [listener.port], "only open port listed")
}

await runAsync("Live integration: TCP refusal on closed loopback port") {
    let service = SocketProbeService(timeoutSeconds: 0.6)
    let results = await service.probe(
        host: "127.0.0.1",
        ports: [1],
        transport: .tcp
    )

    expect(results.first?.outcome == TCPProbeOutcome.refused.title, "closed TCP port refused")
}

await runAsync("Live integration: TCP open loopback port") {
    guard let listener = openLoopbackListener() else {
        expect(false, "could not start loopback listener")
        return
    }
    let service = SocketProbeService(timeoutSeconds: 1)
    let results = await service.probe(
        host: "127.0.0.1",
        ports: [listener.port],
        transport: .tcp
    )

    expect(results.first?.outcome == TCPProbeOutcome.open.title, "open TCP port detected")
}

await runAsync("Live integration: UDP closed-port classification") {
    let service = SocketProbeService(timeoutSeconds: 0.6)
    let results = await service.probe(
        host: "127.0.0.1",
        ports: [1],
        transport: .udp
    )
    let outcome = results.first?.outcome

    expect(
        outcome == UDPProbeOutcome.unreachable.title
            || outcome == UDPProbeOutcome.noResponse.title,
        "UDP result must stay semantically honest"
    )
}

await runAsync("Live integration: SMTP login accepted") {
    guard let port = openMockServer({
        mockSMTP(descriptor: $0, rejectsCredentials: false)
    }) else {
        expect(false, "could not start mock SMTP server")
        return
    }
    let service = ServiceAuthProbeService()
    let result = try? await service.probe(
        ServiceAuthRequest(
            host: "127.0.0.1",
            port: port,
            service: .smtp,
            security: .none,
            username: "demo@example.com",
            password: "fixture-password",
            options: ServiceAuthOptions(
                smtpAuthIdentity: "sender@example.com",
                loginMechanism: .login
            )
        )
    )

    expect(
        result?.outcome == .authenticated,
        "SMTP authentication accepted: \(result?.detail ?? "no result")"
    )
    expect(result?.detail.contains("fixture-password") == false, "password omitted from result")
}

await runAsync("Live integration: FTP login rejected") {
    guard let port = openMockServer({
        mockFTP(descriptor: $0, rejectsCredentials: true)
    }) else {
        expect(false, "could not start mock FTP server")
        return
    }
    let service = ServiceAuthProbeService()
    let result = try? await service.probe(
        ServiceAuthRequest(
            host: "127.0.0.1",
            port: port,
            service: .ftp,
            security: .none,
            username: "demo",
            password: "wrong-fixture-password"
        )
    )

    expect(result?.outcome == .rejected, "FTP rejection classified")
    expect(result?.detail.contains("wrong-fixture-password") == false, "password omitted from rejection")
}

await runAsync("Live integration: default route and interfaces") {
    let route = try? await DefaultRouteService(runner: CommandRunner()).current()
    let interfaces = InterfaceService.snapshot()

    expect(route != nil, "default route available")
    expect(interfaces.contains(where: { $0.isLoopback }), "loopback interface visible")
}

if !failedTests.isEmpty {
    for failure in failedTests {
        print("  \(failure)")
    }
    print("\n\(passedTests) passed, \(failedTests.count) assertions failed")
    exit(1)
}

print("\n\(passedTests) tests passed")
