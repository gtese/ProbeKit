# Mac Network Tool 设计说明

日期：2026-12-14

## 目标

Mac Network Tool 是一个由 Linyiyao 开发的原生 macOS 网络诊断应用。用户可以在一个中英文双语窗口中完成 ICMP Ping、TCP/UDP 端口探测、登录检测、WHOIS、DNS、IP 归属地、网段扫描、Traceroute 和本机网络查看。

## 首版范围

- ICMP Ping：次数、间隔、丢包率、最小/平均/最大延迟、抖动与逐包结果。
- 端口探测：支持常见、服务、1–1024、全端口和自定义预设；自定义支持逗号分隔端口和范围，单次最多 256 个端口。
- 登录认证：作为独立页面，支持 FTP、SMTP、LDAP、IMAP 和 POP3；按协议显示必填凭据和专属可选参数，并区分认证成功、拒绝、超时和 TLS 错误。
- 批量 Ping：使用多行编辑区，支持最多 8 个地址并行运行；默认无限发送，可选限制 1–1000 个包，逐行解析系统 ping 输出并实时更新目标进度和逐包结果。
- WHOIS：支持域名、IPv4、IPv6、ASN 和自定义 WHOIS 服务器，解析注册商、网络归属、日期、域名服务器、状态与 Abuse 联系人，并保留原始响应。
- 网段扫描：支持 IPv4 CIDR 和地址范围，最多 1024 个地址；提供 ICMP 存活与指定 TCP 端口开放两种模式，检测到显示绿色，未检测到显示灰色。
- 域名解析：支持 A、AAAA、CNAME、MX、NS、TXT；标准递归与权威直连（RD=0、随机 ID、0x20 大小写随机化）模式，以及 30 秒/5 分钟/30 分钟长时间观测。
- IP 归属地：使用免费无密钥 HTTPS 引擎 ipwho.is，失败回退 ipapi.co。
- 本机公网 IP：使用 api.ipify.org，失败回退 api64.ipify.org。
- 双语与作者：中文/English 即时切换；侧栏与元数据显示作者 Linyiyao。
- TCP：区分开放、超时/过滤、拒绝或不可达。
- UDP：按端口发送 DNS、NTP、SNMP、STUN、TFTP、NetBIOS、mDNS、LLMNR、CoAP、Memcached 等协议级探测包，并区分收到响应、端口不可达、无响应/无法确认、发送失败。
- 路由：默认网关、出口接口以及最多 20 跳的 Traceroute。
- 本机接口：IPv4/IPv6 地址、接口名称和状态。
- 探测可取消；切换工具或重新运行不会留下失控子进程。

不在首版范围：后台长期监控、历史趋势数据库、云同步、抓包、DNS 记录管理、GeoIP 和自定义无界端口范围扫描。

## 界面

主窗口采用原生侧边栏加详情布局：

1. Ping
2. 端口与协议
3. 登录检测
4. WHOIS
5. 域名解析
6. IP 归属地
7. 网段扫描
8. 路由
9. 本机网络

顶部统一显示目标主机与运行/取消按钮。每个详情页独立保留最近一次结果，切换页面不会丢失。

界面使用系统材质和语义颜色。结果状态通过图标、文字和颜色共同表达，不能只依赖颜色。

## 技术架构

- Swift 6 / SwiftPM，最低 macOS 14。
- SwiftUI + Charts 负责界面与延迟图。
- `Foundation.Process` 调用系统 Ping 和 Traceroute。
- POSIX `getaddrinfo`、`socket`、`connect`、`poll` 实现 TCP/UDP。
- `getifaddrs` 读取本机接口，`/sbin/route -n get default` 读取默认网关。
- 不引入第三方运行时依赖。

所有外部工具输出先解析成稳定的值类型。解析器、端口表达式解析、Socket 结果分类和模型状态均可单独测试；真实网络调用通过窄服务接口接入。

## UDP 语义

UDP 没有握手，因此超时不能证明端口关闭。结果定义：

- `response`：收到远端协议数据，确认目标有进程响应；界面显示协议名称与响应字节数。
- `unreachable`：收到 ICMP 端口不可达或连接错误。
- `noResponse`：探测包已发送，但超时内没有响应；端口可能开放、被过滤或服务应用选择静默。
- `failed`：本机解析、路由或发送失败。

界面必须显示上述解释。

## 错误与取消

- 主机为空、端口表达式非法时直接显示本地校验错误，不启动探测。
- 命令退出码非零时保留已解析结果，同时显示 stderr 摘要。
- 取消会终止正在运行的 Ping/Traceroute 子进程，并取消端口任务组。
- 常见、服务和自定义端口任务最多并发 32 个；1–1024 为 64，全端口为 128。
- 全端口扫描 1–65535，流式更新进度，TCP 只列出握手成功的端口，UDP 只列出收到响应的端口。
- 认证凭据只保存在运行内存中，通过标准输入传给系统协议客户端；默认在检测结束后清除密码。
- Ping 默认不传 `-c` 参数，持续运行直到手动取消；多行输入使用 `TextEditor`，支持实际换行。
- 登录可选参数包括 FTP Account、SMTP AUTH 机制与身份、LDAP Base DN/范围/过滤器、IMAP 邮箱与机制、POP3 机制。

## 测试

- Ping 成功、丢包和请求超时输出的解析。
- Traceroute 正常跳点、多个 RTT 和 `* * *` 超时跳点解析。
- 端口列表去重、排序、范围展开和非法输入拒绝。
- 默认路由输出解析。
- AppModel 的运行状态、结果保留和输入校验。
- 使用 127.0.0.1 的集成烟测验证真实 Ping、TCP 开放/拒绝、UDP 分类、默认路由和接口，不访问外部网络。

## 构建

SwiftPM 构建并由 `script/build_and_run.sh` 生成 `dist/Mac Network Tool.app`，使用 ad-hoc 本地签名。当前环境只有 Command Line Tools，且 Swift Testing 宏插件在该环境不稳定，因此测试使用独立的 `MacNetworkToolTestRunner` 可执行目标；它直接链接 `MacNetworkToolCore` 并返回明确退出码。

