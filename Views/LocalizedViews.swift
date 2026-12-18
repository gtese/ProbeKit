import MacNetworkToolCore
import SwiftUI

struct Text: View {
    private let content: String

    init(_ content: String) {
        self.content = L10n.translate(content)
    }

    init(verbatim content: String) {
        self.content = content
    }

    var body: some View {
        SwiftUI.Text(verbatim: content)
    }
}

struct Label: View {
    private let title: String
    private let systemImage: String

    init(_ title: String, systemImage: String) {
        self.title = L10n.translate(title)
        self.systemImage = systemImage
    }

    var body: some View {
        SwiftUI.Label(title, systemImage: systemImage)
    }
}

extension L10n {
    public static func translate(_ text: String) -> String {
        guard language == .english, !text.isEmpty else {
            return text
        }
        if let exact = english[text] {
            return exact
        }
        for (prefix, replacement) in prefixes.sorted(by: { $0.key.count > $1.key.count }) {
            if text.hasPrefix(prefix) {
                return replacement + text.dropFirst(prefix.count)
            }
        }
        if let dynamic = dynamicEnglish(text) {
            return dynamic
        }
        return text
    }

    private static func dynamicEnglish(_ text: String) -> String? {
        let rules: [(String, String)] = [
            (#"^(\d+) 包 · 无限$"#, "$1 packets · Unlimited"),
            (#"^(\d+) 包 · 已停止$"#, "$1 packets · Stopped"),
            (#"^(\d+) / (\d+) 已结束$"#, "$1 / $2 finished"),
            (#"^(\d+) 个响应 · 毫秒 / 序号$"#, "$1 replies · ms / sequence"),
            (#"^显示最近 (\d+) 个 / 已发送 (\d+)$"#, "Showing latest $1 / sent $2"),
            (#"^(\d+) 个数据包$"#, "$1 packets"),
            (#"^(\d+) 个样本$"#, "$1 samples"),
            (#"^(\d+) / (\d+) 个响应$"#, "$1 / $2 replies"),
            (#"^(\d+) 条记录$"#, "$1 records"),
            (#"^(\d+) 个响应$"#, "$1 replies"),
            (#"^(\d+) 字符$"#, "$1 characters"),
            (#"^(\d+) 跳$"#, "$1 hops"),
            (#"^(\d+) 个应答?$"#, "$1 replies")
        ]
        for (pattern, template) in rules {
            guard let expression = try? NSRegularExpression(pattern: pattern) else {
                continue
            }
            let range = NSRange(text.startIndex..., in: text)
            if expression.firstMatch(in: text, range: range) != nil {
                return expression.stringByReplacingMatches(
                    in: text,
                    range: range,
                    withTemplate: template
                )
            }
        }
        return nil
    }

    private static let prefixes: [String: String] = [
        "正在探测 ": "Probing ",
        "正在解析 ": "Resolving ",
        "正在查询 ": "Looking up ",
        "正在追踪到 ": "Tracing route to ",
        "正在等待首个": "Waiting for first",
        "显示最近 ": "Showing latest ",
        "已查询 ": "Queries: ",
        "已发送 ": "Sent ",
        "已发现 ": "Found ",
        "数据源 ": "Source ",
        "权威服务器 ": "Authoritative ",
        "开放端口 ": "Open ports ",
        "丢包 ": "Loss ",
        "共 ": "Total ",
        "第 ": "Visit "
    ]

    private static let english: [String: String] = [
        // Navigation and shell
        "网络诊断工作台": "Network Diagnostics",
        "多目标实时 Ping": "Multi-target live Ping",
        "IPv4 网段探测": "IPv4 subnet probe",
        "权威直连可排除递归缓存": "Authoritative mode bypasses recursive cache",
        "免费在线引擎": "Free online engines",
        "取消": "Cancel",
        "开始探测": "Start",
        "开始查询": "Run Query",
        "开始扫描": "Start Scan",
        "开始解析": "Resolve",
        "查询归属地": "Locate IP",
        "域名、IP 或 ASN": "Domain, IP or ASN",
        "域名，例如 example.com": "Domain, e.g. example.com",
        "域名或 IP": "Domain or IP",
        "正在读取网络接口…": "Loading network interfaces…",
        "正在读取本机网络与公网 IP…": "Loading local network and public IP…",

        // Ping
        "正在准备 Ping": "Preparing Ping",
        "每个目标都会独立显示实时进度、延迟和丢包情况。": "Each target shows independent live progress, latency and packet loss.",
        "批量实时 Ping": "Multi-target live Ping",
        "每行输入一个域名或 IP，也可以使用逗号分隔。默认无限发送直到手动停止，也可开启限制次数。": "Enter one domain or IP per line, or separate with commas. Runs until stopped; an optional packet limit is available.",
        "限制次数": "Limit packets",
        "无限运行，直到手动停止": "Unlimited until stopped",
        "间隔 1 秒": "1 second interval",
        "目标地址（每行一个）": "Targets (one per line)",
        "支持换行、逗号或分号": "Newlines, commas or semicolons",
        "重复地址会自动去除，多个目标并行测速；默认无限发送，完整记录每个包的响应或超时。": "Duplicates are removed and targets run in parallel. Unlimited by default, recording every reply or timeout.",
        "目标概览": "Target Overview",
        "已结束": "finished",
        "实时 Ping · 每个地址独立并行": "Live Ping · targets run in parallel",
        "正在等待首个 ICMP 响应…": "Waiting for the first ICMP reply…",
        "平均延迟": "Average Latency",
        "丢包率": "Packet Loss",
        "等待首个数据包": "Waiting for first packet",
        "已发送数据包均已返回": "All sent packets returned",
        "存在未响应的数据包": "Some packets received no reply",
        "延迟范围": "Latency Range",
        "最小值 → 最大值": "Minimum → Maximum",
        "抖动": "Jitter",
        "标准差": "Standard deviation",
        "延迟曲线": "Latency Chart",
        "毫秒 / 数据包序号": "ms / sequence",
        "响应": "replies",
        "最近逐包结果": "Recent Packets",
        "逐包结果": "Packet Results",
        "个数据包": "packets",
        "请求超时": "Request timed out",
        "无响应": "No response",
        "等待中": "Queued",
        "进行中": "Running",
        "已完成": "Completed",
        "失败": "Failed",
        "已取消": "Cancelled",
        "已停止": "Stopped",
        "无限": "Unlimited",
        "包": "packets",
        "个样本": "samples",
        "个响应": "replies",
        "存活": "Alive",
        "未检测到": "Not detected",

        // Ports
        "检查端口可达性": "Check Port Reachability",
        "选择探测范围后开始。全端口扫描会实时显示进度，只列出检测到的端口。": "Choose a range to begin. Full scans show live progress and only keep detected ports.",
        "协议": "Protocol",
        "端口范围": "Port Range",
        "端口或范围": "Ports or ranges",
        "端口列表或范围": "Ports or ranges",
        "最多 256 个": "Up to 256",
        "常见": "Common",
        "服务": "Services",
        "全端口": "All Ports",
        "自定义": "Custom",
        "常用网络服务的一键组合，无需手动输入端口。": "A one-click set of common network services.",
        "覆盖数据库、远程桌面、容器与常见基础设施服务。": "Covers databases, remote desktop, containers and common infrastructure.",
        "探测 1–1024 的全部端口，并保留每个端口的探测结果。": "Probes all ports 1–1024 and keeps every result.",
        "扫描 1–65535；UDP 只列出收到响应的端口，静默端口无法确认。": "Scans 1–65535. UDP only lists ports that respond; silent ports remain inconclusive.",
        "扫描 1–65535；只列出 TCP 握手成功、确认开放的端口。": "Scans 1–65535 and lists only ports with a successful TCP handshake.",
        "TCP 握手成功表示端口正在监听；连接拒绝表示端口未开放；超时可能由防火墙过滤造成。": "TCP handshake means listening; refusal means closed; timeout may be firewall filtering.",
        "UDP 会按端口发送 DNS、NTP、SNMP、STUN、TFTP、NetBIOS、mDNS、LLMNR、CoAP 协议级探测包。收到有效响应即可确认服务；其他静默协议超时仍无法区分开放与过滤。": "UDP sends protocol-specific queries for DNS, NTP, SNMP, STUN, TFTP, NetBIOS, mDNS, LLMNR and CoAP. A valid reply confirms service; silent protocols remain inconclusive.",
        "扫描范围": "Scan Range",
        "已探测": "Probed",
        "扫描进行中": "Scanning",
        "发现端口": "Detected Ports",
        "只列出检测到的端口": "Detected ports only",
        "探测协议": "Protocol",
        "确认 TCP 开放": "Confirmed open TCP",
        "仅列出有响应 UDP": "Responding UDP only",
        "探测目标": "Targets",
        "开放 / 响应": "Open / Responding",
        "得到明确可达结果": "Conclusive reachable result",
        "拒绝 / 不可达": "Refused / Unreachable",
        "目标明确拒绝连接": "Target explicitly refused",
        "超时 / 无响应": "Timeout / No Response",
        "需要结合协议语义判断": "Interpret by protocol semantics",
        "未发现可确认的端口": "No Confirmed Ports",
        "本次探测没有结果": "No Results",
        "请检查目标地址、协议和端口范围后重试。": "Check the target, protocol and port range and try again.",
        "开放": "Open",
        "已拒绝": "Refused",
        "超时 / 过滤": "Timeout / Filtered",
        "不可达": "Unreachable",
        "收到响应": "Responding",
        "端口不可达": "Port unreachable",
        "无响应 / 无法确认": "No response / Inconclusive",
        "探测失败": "Probe failed",
        "FTP 数据": "FTP Data",
        "FTPS 数据": "FTPS Data",
        "HTTP 备用": "HTTP Alt",
        "HTTPS 备用": "HTTPS Alt",
        "Elasticsearch 集群": "Elasticsearch Cluster",
        "NetBIOS 名称": "NetBIOS Name",
        "RabbitMQ 管理": "RabbitMQ Mgmt",
        "SMTP 提交": "SMTP Submission",
        "应用服务": "App Service",
        "开发 / UPnP": "Dev / UPnP",
        "开发服务": "Dev Server",
        "远程桌面": "Remote Desktop",

        // Routing
        "正在追踪到 ": "Tracing route to ",
        "逐跳等待响应，通常需要数秒": "Waiting for each hop; this may take several seconds",
        "查看数据包经过的路径": "View the Packet Path",
        "开始探测后，Mac Network Tool 会显示默认网关以及最多 20 跳的 Traceroute 结果。": "Run a probe to show the default gateway and up to 20 Traceroute hops.",
        "默认网关": "Default Gateway",
        "本机默认出口": "Default local exit",
        "出口接口": "Exit Interface",
        "活动网络接口": "Active network interface",
        "路径 MTU": "Path MTU",
        "默认路由 MTU": "Default route MTU",
        "路由路径": "Route Path",
        "跳": "hops",
        "路由器未返回 ICMP 超时报文": "Router returned no ICMP Time Exceeded message",
        "最多 20 跳 · 每跳 1 次探测": "Max 20 hops · 1 probe per hop",

        // Service auth
        "服务与连接": "Service & Connection",
        "选择协议后填写对应凭据；目标主机使用窗口右上角地址。": "Choose a protocol and provide credentials. The target host comes from the upper-right field.",
        "端口（必填）": "Port (required)",
        "连接安全": "Transport Security",
        "必填凭据": "Required Credentials",
        "凭据只保存在当前运行内存中，不写入磁盘或日志。": "Credentials stay in memory only and are never written to disk or logs.",
        "密码（必填）": "Password (required)",
        "协议密码": "Protocol password",
        "清除密码": "Clear password",
        "检测完成后立即清除密码": "Clear password after check",
        "协议选项": "Protocol Options",
        "以下均为可选参数，留空时使用服务器默认行为。": "All options are optional. Empty values use server defaults.",
        "FTP Account（ACCT，可选）": "FTP Account (ACCT, optional)",
        "仅服务器要求 FTP account 时填写": "Only if the server requires an FTP account",
        "用于 FTP 的 ACCT 登录步骤；普通 USER / PASS 服务器通常无需填写。": "Used for the FTP ACCT login step; most USER/PASS servers do not need it.",
        "AUTH 机制（可选）": "AUTH Mechanism (optional)",
        "授权身份 / AUTH 地址（可选）": "Authorization / AUTH Identity (optional)",
        "例如 sender@example.com": "e.g. sender@example.com",
        "Base DN（可选）": "Base DN (optional)",
        "例如 dc=example,dc=com": "e.g. dc=example,dc=com",
        "搜索范围（可选）": "Search Scope (optional)",
        "搜索过滤器（可选）": "Search Filter (optional)",
        "留空过滤器时使用 (objectClass=*)；Base DN、范围和过滤器会编码到 LDAP URL。": "An empty filter uses (objectClass=*). Base DN, scope and filter are encoded in the LDAP URL.",
        "邮箱 / Mailbox（可选）": "Mailbox (optional)",
        "例如 INBOX": "e.g. INBOX",
        "认证机制（可选）": "Authentication Mechanism (optional)",
        "自动协商会使用服务器声明且系统协议客户端支持的认证方式。": "Automatic negotiation uses a method advertised by the server and supported by the system client.",
        "取消验证": "Cancel Check",
        "验证登录": "Verify Login",
        "Bind DN（必填）": "Bind DN (required)",
        "用户名（必填）": "Username (required)",
        "macOS 自带 LDAP 客户端不支持 STARTTLS。LDAP 389 可选择不加密，安全场景请使用 LDAPS 636。": "The built-in macOS LDAP client does not support STARTTLS. Use plain LDAP 389 or LDAPS 636 for secure transport.",
        "凭据会通过未加密的协议连接发送。仅在可信网络或测试环境中使用。": "Credentials will be sent over an unencrypted protocol. Use only on trusted networks or in test environments.",
        "先建立服务连接，再要求升级到 TLS；证书验证失败时会终止检测。": "Connects first, then requires a TLS upgrade. Invalid certificates abort the check.",
        "从连接开始即使用 TLS，并验证服务器证书。": "Uses TLS from the start and validates the server certificate.",
        "自动选择连接安全模式。": "Automatically chooses transport security.",
        "自动": "Auto",
        "不加密": "Plain",
        "隐式 TLS": "Implicit TLS",
        "自动协商": "Negotiate",
        "认证成功": "Authenticated",
        "凭据被拒绝": "Credentials rejected",
        "无法连接": "Cannot connect",
        "连接超时": "Connection timed out",
        "TLS 失败": "TLS failure",
        "检测失败": "Check failed",

        // WHOIS
        "默认会跟随注册局引用；自定义服务器只查询一次。": "Registry referrals are followed by default; custom servers are queried once.",
        "查询域名、IP 或 ASN": "Look Up a Domain, IP or ASN",
        "在右上角输入例如 example.com、1.1.1.1、2606:4700:4700::1111 或 AS13335，然后开始查询。": "Enter e.g. example.com, 1.1.1.1, 2606:4700:4700::1111 or AS13335 in the upper-right field.",
        "WHOIS 查询": "WHOIS Lookup",
        "支持域名、IPv4、IPv6 和 ASN；默认自动跟随注册局引用。": "Supports domains, IPv4, IPv6 and ASNs. Follows registry referrals automatically.",
        "自定义 WHOIS 服务器（可选）": "Custom WHOIS Server (optional)",
        "例如 whois.verisign-grs.com": "e.g. whois.verisign-grs.com",
        "WHOIS 数据由各注册局和区域互联网注册机构提供，可能因隐私政策被隐藏，也可能存在缓存延迟。原始响应供核对。": "WHOIS data comes from registries and RIRs. Privacy rules and caching may affect it. Keep the raw response for verification.",
        "自动选择注册局": "Automatic registry selection",
        "复制原始结果": "Copy Raw Response",
        "机构 / 组织": "Organization",
        "注册商": "Registrar",
        "未提供": "Not provided",
        "注册信息": "Registration data",
        "网络范围": "Network Range",
        "网络归属": "Network ownership",
        "国家 / 地区": "Country / Region",
        "注册机构": "Registry",
        "Abuse 联系": "Abuse Contact",
        "滥用或安全事件反馈": "Abuse or security reports",
        "关键信息": "Key Details",
        "域名服务器": "Name Servers",
        "状态": "Status",
        "原始 WHOIS 响应": "Raw WHOIS Response",
        "复制": "Copy",
        "查询类型": "Query Type",
        "WHOIS 服务器": "WHOIS Server",
        "网络名称": "Network Name",
        "创建时间": "Created",
        "更新时间": "Updated",
        "到期时间": "Expires",
        "Abuse 邮箱": "Abuse Email",
        "引用服务器": "Referral Server",
        "数据源": "Source",
        "自动跟随注册局": "Automatic registry selection",

        // Subnet
        "扫描 IPv4 网段": "Scan an IPv4 Subnet",
        "输入 CIDR 网段或地址范围，检测主机是否存活，或扫描这些主机上的指定端口。检测到显示绿色，未检测到显示灰色。": "Enter a CIDR subnet or address range to detect live hosts or scan selected TCP ports. Detected results are green; absent results are gray.",
        "网段扫描": "Subnet Scan",
        "扫描模式": "Scan Mode",
        "IPv4 网段 / 地址范围": "IPv4 Subnet / Address Range",
        "192.168.1.0/24 或 192.168.1.1-192.168.1.254": "192.168.1.0/24 or 192.168.1.1-192.168.1.254",
        "使用 ICMP Echo 判断主机是否存活。收到响应显示绿色，超时或无响应显示灰色。": "Uses ICMP Echo to detect live hosts. Replies are green; timeouts are gray.",
        "对每个地址尝试指定 TCP 端口握手。至少一个端口开放显示绿色，未检测到开放端口显示灰色。": "Attempts a TCP handshake on selected ports. At least one open port is green; no detected open ports is gray.",
        "扫描完成": "Scan Complete",
        "扫描地址": "Addresses",
        "存在开放端口": "Has Open Ports",
        "检测到 · 绿色": "Detected · green",
        "无符合结果 · 灰色": "No match · gray",
        "待完成": "Remaining",
        "实时更新中": "Updating live",
        "扫描已结束": "Scan finished",
        "检测到": "Detected",
        "等待 / 已取消": "Pending / cancelled",
        "开放端口": "Open port",
        "未检测到开放端口": "No open ports detected",
        "等待检测": "Pending",

        // Local network
        "查看本机网络与公网 IP": "View Local Network and Public IP",
        "当前公网 IP": "Current Public IP",
        "复制 IP": "Copy IP",
        "活动接口": "Active Interfaces",
        "排除回环接口": "Loopback excluded",
        "IPv4 地址": "IPv4 Addresses",
        "IPv6 地址": "IPv6 Addresses",
        "已启用接口": "Up interfaces",
        "· 回环": "· Loopback",

        // Generic errors / details
        "请输入有效的主机名或 IP 地址，且不能以“-”开头。": "Enter a valid hostname or IP address that does not start with “-”.",
        "当前环境无法配置公网 IP 服务。": "Public IP service is unavailable.",
        "无法获取公网 IP，请检查网络连接。": "Unable to get public IP. Check your network connection.",
        "无法获取公网 IP，请检查网络连接或稍后重试。": "Unable to get public IP. Check your connection and try again.",
        "请输入有效的域名，例如 example.com。": "Enter a valid domain, e.g. example.com.",
        "请输入有效的 IPv4 或 IPv6 地址，留空可查询当前公网 IP。": "Enter a valid IPv4 or IPv6 address, or leave empty for your current public IP.",
        "归属地查询失败。": "Geolocation lookup failed.",
        "请输入至少一个 Ping 目标地址。": "Enter at least one Ping target.",
        "请输入至少一个端口。": "Enter at least one port."
    ]
}
