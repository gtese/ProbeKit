# ProbeKit

原生 macOS 网络诊断工作台，由 **Deepseek** 开发维护。所有诊断能力集中在一个界面，支持中文和 English 即时切换。

## 功能总览

- **Ping**：多行多目标、默认无限运行、实时延迟/丢包/抖动曲线。
- **端口与协议**：常见/服务/1–1024/全端口/自定义，TCP 与协议级 UDP 探测。
- **登录检测**：FTP、SMTP、LDAP、IMAP、POP3，真实凭据验证与协议专属参数。
- **WHOIS**：域名、IPv4、IPv6、ASN 注册归属与原始响应。
- **域名解析**：A、AAAA、CNAME、MX、NS、TXT；支持权威服务器直连和长时观测，排除递归 DNS 缓存。
- **IP 归属地**：使用免费无密钥在线引擎查询国家、城市、ISP、ASN 和坐标。
- **带宽测试**：iperf 风格原生 TCP 吞吐测试，可运行服务端或客户端，支持上传/下载和多并发流。
- **网段扫描**：IPv4 CIDR/地址范围的 ICMP 存活与指定 TCP 端口开放检测。
- **掩码计算器**：网络地址、广播地址、有效 IP、二进制网络位，以及按期望主机数反推掩码。
- **路由**：默认网关、出口接口、MTU 与最多 20 跳 Traceroute。
- **本机网络**：IPv4/IPv6 接口、链路状态和当前公网 IP。

## 界面预览

<p align="center">
  <img src="docs/images/probekit-overview.png" alt="ProbeKit 多行多目标实时 Ping 界面" width="100%">
</p>

<p align="center">
  <img src="docs/images/probekit-dns.png" alt="ProbeKit 域名解析界面，显示 A、MX、NS、TXT 记录与权威直连选项" width="100%">
</p>

<p align="center">
  <img src="docs/images/probekit-geoip.png" alt="ProbeKit IP 归属地界面，显示 1.1.1.1 的国家、城市、ISP、ASN 和坐标" width="100%">
</p>

## 下载安装

- 最新版本：[GitHub Releases](https://github.com/gtese/ProbeKit/releases/latest)
- 当前版本：`1.2.0`，macOS 14 及以上，Apple Silicon（arm64）。
- 下载 `ProbeKit-1.2.0-macOS-arm64.zip`，解压后将 `ProbeKit.app` 移到“应用程序”文件夹。
- 当前构建使用 ad-hoc 本地签名，未经过 Apple 公证。首次启动若被拦截，请在 Finder 中右键应用并选择“打开”。

## 主要说明

### 中英文与作者

- 左侧栏底部可即时切换中文 / English，偏好保存在本机。
- 作者信息显示在应用侧栏和 About/Copyright 元数据中：**Linyiyao**。
- 项目主页：https://github.com/gtese
- 默认目标统一为 `example.com`；GeoIP 会自动把域名解析为 IP，避免域名默认值在归属地模块失效。

### Ping

- 多行地址编辑区支持换行、逗号、分号，单次最多 8 个去重目标。
- 默认无限发送直到手动停止；可开启“限制次数”并设为 1–1000。
- 实时显示每个目标的进度、平均延迟、丢包率、抖动、延迟曲线和逐包结果。

### 端口、UDP 与登录检测

- 端口预设：常见、服务、1–1024、全端口、自定义。
- UDP 按端口发送 DNS、NTP、SNMP、STUN、TFTP、NetBIOS、mDNS、LLMNR、CoAP、Memcached 协议级请求。
- 登录检测独立成页：FTP Account；SMTP AUTH 机制/授权身份；LDAP Base DN/范围/过滤器；IMAP 邮箱/机制；POP3 机制。
- 凭据只保存在当前内存，通过标准输入传给系统协议客户端，不进入命令行参数、磁盘文件或日志；密码默认检测后清除。
- macOS 自带 LDAP 客户端不支持 STARTTLS，请使用 LDAP 389 或 LDAPS 636。

### WHOIS

- 支持域名、IPv4、IPv6、ASN 和可选自定义 WHOIS 服务器。
- 默认使用 `/usr/bin/whois` 跟随注册局引用，并补查部分域名的注册商记录。
- 摘要展示注册商、机构、日期、域名服务器、状态、网络范围、ASN、国家/地区、Abuse 邮箱，并保留原始响应。

### 域名解析与排除缓存

“域名解析”模块支持 A、AAAA、CNAME、MX、NS、TXT，提供两种模式：

- **标准递归**：使用系统解析器 `/usr/bin/dig`，速度快，但可能命中本地或运营商缓存。
- **权威直连（排除缓存）**：先通过 NS 记录发现权威服务器并解析其地址，再直接向权威服务器发送 `RD=0` 非递归查询；查询使用随机 ID 与 0x20 大小写随机化，不依赖递归解析器缓存。

可选的“长时间观测”支持 30 秒、5 分钟、30 分钟，每 5 秒直接查询权威服务器。每次记录数量、耗时、服务器和变化标记都会保留；发现记录变化会用橙色标出，可随时取消。

### IP 归属地

- 主引擎：`https://ipwho.is/`
- 自动回退：`https://ipapi.co/`
- 无需 API Key；支持 IPv4、IPv6 或域名自动解析，留空查询会识别当前公网 IP。
- 显示国家/地区、城市、ISP、组织、ASN、经纬度、时区和数据提供方，可复制摘要。
- 结果为第三方估算，通常精确到城市或运营商，不代表设备位置；查询目标会发送到上述公共服务。

### 网段扫描

- 支持 IPv4 CIDR、地址范围和单个 IPv4，单次最多 1024 个地址。
- **IP 存活**：ICMP 检测，检测到绿色，未检测到灰色。
- **端口开放**：指定 TCP 端口检测，至少一个开放为绿色，否则灰色；单次最多 16 个端口。
- 实时进度、自动排除 CIDR 网络与广播地址，可取消。

### 本机网络与公网 IP

- 读取 IPv4/IPv6 接口、UP/DOWN 与 Loopback 状态。
- 点击开始后并行获取接口和公网 IP；公网 IP 使用 HTTPS `api.ipify.org`，失败时回退 `api64.ipify.org`。
- 显示公网 IP 类型、来源和更新时间，支持一键复制。公网 IP 由外部服务观察，可能受代理/VPN 影响。

### 带宽测试（iperf 风格）

- App 可作为 **客户端** 或 **服务端**，默认端口 `5201`。
- 默认以服务端监听模式打开，开箱即可接收另一台设备连接；切换客户端后连接右上角默认 `example.com`（可改为实际服务端 IP）。
- 客户端支持上传、下载、5/10/30 秒时长和 1–8 条并发 TCP 流。
- 服务端监听所有 IPv4 接口，持续运行直到手动取消，并逐流显示完成结果。
- 实时显示 Mbps、累计传输量、活动流、端口和每个流的速率。
- 使用原生 POSIX Socket 和自定义轻量 TCP 测试协议，无第三方运行时依赖。
- 测试数据不加密，仅建议在可信局域网使用。

### 网络掩码与有效 IP 计算

- 输入 IPv4 地址和 `/24` 或 `255.255.255.0` 形式的掩码。
- 输出前缀、子网掩码、反掩码、网络地址、广播地址、首/末可用 IP、总地址数、有效主机数。
- 显示地址类别、私有/公有/回环/链路本地范围和 IP、掩码、网络地址二进制。
- 支持输入期望主机数反推最合适掩码，例如 500 台主机推荐 `/23`（510 个有效地址）。
- 传统子网排除网络地址和广播地址；`/31` 按点对点 2 个地址、`/32` 按单主机 1 个地址计算。

## 系统要求

- macOS 14 或更高版本。
- Swift 6 / Xcode 16 或更高版本构建。
- 无第三方运行时依赖。
- 使用 macOS 自带 `ping`、`traceroute`、`route`、`whois`、`dig`、`curl` 和原生 POSIX Socket。

## 构建运行

```bash
./script/build_and_run.sh
./script/build_and_run.sh --verify
./script/build_and_run.sh --package
```

产物：

- App：`dist/ProbeKit.app`
- 压缩包：`dist/ProbeKit-1.2.0-macOS-arm64.zip`

## 测试与 CI

```bash
./script/test.sh
./script/test.sh --online-smoke
```

- 自动测试当前包含 46 项，覆盖解析、模型、真实回环网络、带宽上传/下载和掩码计算。
- `--online-smoke` 显式请求公网服务，验证公网 IP、递归 DNS、权威直连 DNS 和 IP 归属地。
- CircleCI 配置位于 `.circleci/config.yml`，在 Apple Silicon macOS executor 上执行测试、构建、签名、校验和归档。

## 限制与隐私

- 同一时间只运行一个诊断工具，不保存历史数据库。
- 公网 IP、DNS 和 IP 归属地功能会把用户主动输入的目标发送给对应公共解析器/API。
- 递归 DNS 可能命中缓存；需要排除缓存时请使用“权威直连”或“长时间观测”。
- WHOIS 与 IP 归属地可能被隐私脱敏、存在缓存或只能估算到城市/运营商。
- 网段扫描仅支持 IPv4；禁用 ICMP 的主机会显示“未检测到”，不代表一定离线。

## 作者

**Deepseek**

- GitHub：https://github.com/gtese
- 项目仓库：https://github.com/gtese/ProbeKit
