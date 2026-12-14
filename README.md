# NetProbe

NetProbe 是一个原生 macOS 网络诊断工作台，用来回答几个常见问题：

- 到目标主机的延迟和丢包情况怎样？
- 指定端口能否建立 TCP 连接？
- UDP 服务是否响应，还是只是静默？
- 数据包经过哪些路由节点，默认网关是什么？
- 本机当前有哪些 IPv4/IPv6 接口？

## 功能

### Ping

- 1–10 次 ICMP Echo。
- 平均延迟、丢包率、延迟范围、标准差。
- 原生 Charts 延迟曲线与逐包序号、TTL、耗时。

### 端口与协议

- TCP 和 UDP 两种探测。
- 支持逗号列表和端口范围，例如 `22,80,443,8000-8010`。
- 自动去重、排序，单次最多展开 256 个端口。
- 最大 32 个并发探测任务。

### 路由

- 默认网关、出口接口和 MTU。
- 最多 20 跳的 Traceroute。
- 正常节点延迟与超时节点的时间线。

### 本机网络

- 通过 `getifaddrs` 读取 IPv4 和 IPv6 地址。
- 显示接口名称、UP/DOWN 和 Loopback 状态。

## UDP 结果语义

UDP 没有 TCP 式握手，因此不能把“超时”直接解释为端口关闭：

- **收到响应**：远端返回了 UDP 数据。
- **端口不可达**：收到 ICMP Port Unreachable 或对应 Socket 错误。
- **无响应 / 无法确认**：探测包已发送，但端口可能开放、被过滤，或服务程序选择静默。
- **探测失败**：域名解析、本地路由或发送失败。

## 系统要求

- macOS 14 或更高版本。
- Swift 6 工具链。
- 无第三方运行时依赖。
- 使用 macOS 自带的 `/sbin/ping`、`/usr/sbin/traceroute`、`/sbin/route` 和原生 POSIX Socket。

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

## 测试

```bash
./script/test.sh
```

测试由 `NetProbeTestRunner` 直接执行并返回非零退出码，不依赖 Xcode 或 Swift Testing 宏插件。当前包含 15 项测试：

- Ping、Traceroute、默认路由输出解析。
- 端口表达式去重、范围与边界校验。
- UDP 结果语义与不可确认状态。
- 模型运行、错误校验和结果保留。
- 真实 `127.0.0.1` Ping。
- 真实 TCP 开放端口与拒绝端口。
- UDP 静默/不可达分类。
- 真实默认路由与接口读取。

## 限制

- 每次运行只执行一个诊断任务，不支持后台定时监控或历史数据库。
- Traceroute 最多 20 跳，每跳发送 1 个探测。
- 端口探测最多 256 个，不提供全端口扫描。
- UDP 无响应时无法据此判断端口是否开放。
- 当前使用 ad-hoc 本地签名，不提供公证安装包或 App Store 分发。
- 没有遥测或云同步；目标地址只发送给用户主动探测的主机。

## 工程结构

- `Core/`：解析器、Socket 探测、命令执行、状态模型。
- `App/`：应用入口和共享模型。
- `Views/`：SwiftUI 界面。
- `Tests/NetProbeTestRunner/`：无宏测试运行器。
- `script/`：构建、启动和测试入口。
