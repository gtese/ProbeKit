# NetProbe

NetProbe 是一个原生 macOS 网络诊断工作台，用来回答几个常见问题：

- 到多个目标主机的延迟和丢包情况怎样？
- 指定端口能否建立 TCP 连接？
- UDP 服务是否响应，还是只是静默？
- 域名、IP 和 ASN 的注册归属与联系信息是什么？
- 一个 IPv4 网段里哪些主机存活、哪些主机开放指定端口？
- 数据包经过哪些路由节点，默认网关是什么？
- 本机当前有哪些 IPv4/IPv6 接口？

## 界面预览

<p align="center">
  <img src="docs/images/netprobe-overview.png" alt="NetProbe 多行多目标无限 Ping 界面，显示实时进度、延迟、丢包率和延迟曲线" width="100%">
</p>

Ping 主界面使用真正的多行地址编辑区，默认无限发送，直到用户手动停止；多个目标并行实时展示进度、平均延迟、丢包率、抖动、延迟曲线和逐包 TTL。

<p align="center">
  <img src="docs/images/netprobe-ports.png" alt="NetProbe 端口界面，显示常见、服务、1–1024、全端口、自定义和探测结果" width="100%">
</p>

端口页面提供常见、服务、1–1024、全端口和自定义探测选项；UDP 使用协议特征包提高有效响应率。

<p align="center">
  <img src="docs/images/netprobe-login.png" alt="NetProbe 独立登录检测页面，显示 LDAP 必填 Bind DN、密码以及可选 Base DN、搜索范围和过滤器" width="100%">
</p>

登录检测是独立页面，会依据 FTP、SMTP、LDAP、IMAP、POP3 的协议要求显示必填字段和专属可选参数。

## 下载 App

- 最新安装包：[GitHub Releases](https://github.com/gtese/netprobe/releases/latest)
- 当前版本：`0.6.0`，macOS 14 及以上，Apple Silicon（arm64）。
- 下载 `NetProbe-0.6.0-macOS-arm64.zip`，解压后将 `NetProbe.app` 移到“应用程序”文件夹。
- 当前构建使用本地 ad-hoc 签名，未经过 Apple 公证。首次启动若被系统拦截，请在 Finder 中右键应用并选择“打开”。

## 功能

### Ping

- 默认无限发送 ICMP Echo，直到点击取消或停止；可开启“限制次数”并设置为 1–1000 次。
- 使用原生多行编辑区，支持每行一个地址，也支持逗号或分号分隔。
- 每行、逗号或分号分隔多个地址，单次最多并行 Ping 8 个去重后的目标。
- 每个响应或超时都会立即更新目标概览、统计指标、延迟曲线和最近逐包结果。
- 可随时取消全部目标；已接收的数据会保留，并标记为“已取消”。
- 平均延迟、丢包率、延迟范围、标准差。
- 原生 Charts 延迟曲线与逐包序号、TTL、耗时。

### 端口与协议

- TCP 和 UDP 两种探测。
- 端口范围可直接选择：**常见**、**服务**、**1–1024**、**全端口**和**自定义**。
- 常见端口内置常用网络服务；服务端口额外覆盖数据库、远程桌面、容器与基础设施。
- 1–1024 扫描全部知名端口；全端口扫描 1–65535，并只保留检测到的端口。
- 全端口扫描使用 128 并发与流式结果；1–1024 使用 64 并发。
- 自定义模式支持逗号列表和端口范围，例如 `22,80,443,8000-8010`，单次最多 256 个。
- UDP 根据端口生成真实协议请求，覆盖 DNS、NTP、SNMP、STUN、TFTP、NetBIOS、mDNS、LLMNR、CoAP 和 Memcached。

### 独立登录检测

- 登录检测位于独立侧栏页面，主机地址沿用窗口右上角输入。
- 支持 FTP、SMTP、LDAP、IMAP 和 POP3 的实际凭据验证。
- 必填字段按协议显示，例如 LDAP 明确标注 Bind DN 和密码。
- FTP 可选 ACCT；SMTP 可选 AUTH 机制与授权身份；LDAP 可选 Base DN、搜索范围、过滤器；IMAP 可选邮箱和认证机制；POP3 可选认证机制。
- 可按服务自动选择 STARTTLS、隐式 TLS 或不加密连接，并验证服务器证书。
- 支持 SMTP AUTH、FTP USER/PASS、LDAP BIND、IMAP LOGIN 与 POP3 USER/PASS。
- 区分认证成功、凭据被拒绝、连接失败、超时和 TLS 证书错误。
- 用户名与密码只保存在当前运行内存中；密码默认在每次检测后立即清除。
- 凭据通过标准输入传给 macOS 自带协议客户端，不进入命令行参数、磁盘文件或应用日志。

macOS 自带 LDAP 客户端不提供 STARTTLS 升级。LDAP 默认验证 `389` 明文绑定；需要加密时请使用 `LDAPS 636`。未加密连接会显示风险提示。

### WHOIS

- 独立 WHOIS 页面支持域名、IPv4、IPv6 和 ASN 查询，例如 `example.com`、`1.1.1.1`、`AS13335`。
- 默认调用 macOS 自带 `/usr/bin/whois` 并跟随注册局引用；部分域名会自动补查注册商记录。
- 可选填自定义 WHOIS 服务器，例如 `whois.verisign-grs.com`。
- 摘要显示注册商、机构、创建/更新/到期时间、域名服务器、状态、网络范围、ASN、国家/地区和 Abuse 邮箱。
- 保留原始 WHOIS 响应，支持文本选择和一键复制。
- 查询会向公共 WHOIS 服务发送用户输入的目标；注册信息可能被隐私策略隐藏或存在缓存延迟。

### 网段扫描

- 独立“网段扫描”模块支持 IPv4 CIDR（如 `192.168.1.0/24`）、地址范围（如 `192.168.1.1-192.168.1.254`）和单个 IPv4 地址。
- **IP 存活**：并发发送单次 ICMP Echo；收到响应显示绿色，未收到响应显示灰色。
- **端口开放**：对网段内每个地址并发尝试指定 TCP 端口；至少一个端口开放显示绿色，否则显示灰色。
- 端口支持逗号列表和范围，网段端口模式单次最多 16 个端口。
- 默认最多 1024 个地址；自动排除 CIDR 的网络地址和广播地址。
- 实时显示扫描进度、检测数量、未检测数量，以及每个地址的开放端口与延迟。
- 可随时取消，未完成的地址会显示为“已取消”。

### 路由

- 默认网关、出口接口和 MTU。
- 最多 20 跳的 Traceroute。
- 正常节点延迟与超时节点的时间线。

### 本机网络

- 通过 `getifaddrs` 读取 IPv4 和 IPv6 地址。
- 显示接口名称、UP/DOWN 和 Loopback 状态。

## UDP 结果语义

UDP 没有 TCP 式握手，因此不能把“超时”直接解释为端口关闭：

- **协议级探测**：常见 UDP 端口不再发送通用文本，而是发送 DNS 查询、NTP 请求、SNMP GET、STUN Binding、TFTP RRQ、NetBIOS 查询等有效请求。
- **收到响应**：远端返回对应协议数据，界面会显示协议名称与响应字节数。
- **端口不可达**：收到 ICMP Port Unreachable 或对应 Socket 错误。
- **无响应 / 无法确认**：探测包已发送，但端口可能开放、被过滤，或服务程序选择静默。
- **探测失败**：域名解析、本地路由或发送失败。

## 系统要求

- macOS 14 或更高版本。
- Swift 6 工具链。
- 无第三方运行时依赖。
- 使用 macOS 自带的 `/sbin/ping`、`/usr/sbin/traceroute`、`/sbin/route`、`/usr/bin/whois` 和原生 POSIX Socket。

通常不需要以 root 身份运行应用。

## 构建运行

```bash
./script/build_and_run.sh
```

脚本会构建并启动 `dist/NetProbe.app`，同时完成本地 ad-hoc 签名。

只验证进程能否启动：

```bash
./script/build_and_run.sh --verify
```

生成可分发的 release 构建和压缩包：

```bash
./script/build_and_run.sh --package
```

输出位于 `dist/NetProbe-<版本>-macOS-<架构>.zip`。

## 测试

```bash
./script/test.sh
```

测试由 `NetProbeTestRunner` 直接执行并返回非零退出码，不依赖 Xcode 或 Swift Testing 宏插件。当前包含 36 项测试：

- Ping、Traceroute、默认路由输出解析。
- WHOIS 域名、IPv4、IPv6、ASN 分类，以及域名注册信息和 IP 网络归属解析。
- 网段 CIDR、地址范围、广播地址排除、主机上限，以及网段存活/端口扫描真实回环测试。
- 多地址解析、去重、上限校验、实时逐包到达、无限运行与手动取消。
- 端口表达式去重、范围与边界校验。
- 常见、服务、1–1024 与全端口预设及全端口结果过滤。
- UDP 结果语义、协议特征载荷与不可确认状态。
- SMTP 与 FTP 的本地认证成功、拒绝流程。
- 服务认证的 TLS 策略、错误分类、结果脱敏与密码清除。
- 模型运行、错误校验和结果保留。
- 真实 `127.0.0.1` Ping。
- 真实 TCP 开放端口与拒绝端口。
- UDP 静默/不可达分类。
- 真实默认路由与接口读取。

## 限制

- 同一时间只运行一个诊断工具，不支持后台定时监控或历史数据库。
- Traceroute 最多 20 跳，每跳发送 1 个探测。
- 自定义端口最多 256 个；全端口扫描耗时取决于目标网络、丢包和过滤规则。
- 全端口 TCP 只列出握手成功的端口，被过滤的开放端口无法确认。
- UDP 无响应时无法据此判断端口是否开放。
- UDP 协议级探测覆盖常用可主动查询服务；对只接受特定应用载荷或不回复未知客户端的 UDP 服务，超时仍是无法确认。
- LDAP STARTTLS 不受 macOS 自带 LDAP 客户端支持，请使用 LDAP 389 或 LDAPS 636。
- 登录认证使用 macOS 自带 `/usr/bin/curl` 的 FTP、SMTP、LDAP、IMAP 与 POP3 协议实现。
- WHOIS 数据由各注册局和区域互联网注册机构提供，可能被隐私保护、脱敏或存在缓存延迟。
- 网段扫描仅支持 IPv4；单次最多 1024 个地址，端口模式最多 16 个 TCP 端口。
- 主机或防火墙禁用 ICMP 时，存活检测可能显示“未检测到”；灰色代表未检测到，不代表主机一定离线。
- 当前使用 ad-hoc 本地签名，不提供 Apple 公证安装包或 App Store 分发。
- 没有遥测或云同步；目标地址只发送给用户主动探测的主机。

## 工程结构

- `Core/`：解析器、Socket 探测、命令执行、状态模型。
- `App/`：应用入口和共享模型。
- `Views/`：SwiftUI 界面。
- `Tests/NetProbeTestRunner/`：无宏测试运行器。
- `script/`：构建、启动和测试入口。
