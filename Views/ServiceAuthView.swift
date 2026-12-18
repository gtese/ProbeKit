import MacNetworkToolCore
import SwiftUI

struct ServiceAuthView: View {
    let model: MacNetworkToolModel

    private var isAuthenticating: Bool {
        model.isRunning && model.activeTool == .serviceAuth
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                serviceCard
                credentialsCard
                optionsCard

                if let error = model.serviceAuthError {
                    ErrorBanner(message: error)
                }

                if let result = model.serviceAuthResult {
                    resultCard(result)
                }

                actionRow
            }
            .padding(24)
        }
    }

    private var serviceCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            cardHeader(
                icon: "person.badge.key.fill",
                title: "服务与连接",
                detail: "选择协议后填写对应凭据；目标主机使用窗口右上角地址。"
            )

            Picker(
                "服务",
                selection: Binding(
                    get: { model.serviceAuthService },
                    set: { model.selectAuthenticatedService($0) }
                )
            ) {
                ForEach(AuthenticatedService.allCases) { service in
                    Text(service.rawValue).tag(service)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            HStack(alignment: .bottom, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("端口（必填）")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField(
                        L10n.t("端口", "Port"),
                        text: Binding(
                            get: { String(model.serviceAuthPort) },
                            set: { model.serviceAuthPort = Int($0) ?? 0 }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .frame(width: 96)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("连接安全")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Picker(
                        "连接安全",
                        selection: Binding(
                            get: { model.serviceAuthSecurity },
                            set: { model.serviceAuthSecurity = $0 }
                        )
                    ) {
                        ForEach(ServiceSecurityPolicy.allCases) { security in
                            Text(security.title).tag(security)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(width: 150)
                }

                Label(model.serviceAuthService.detail, systemImage: "network")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 7)
                Spacer()
            }

            HStack(alignment: .top, spacing: 9) {
                Image(systemName: securityIcon)
                    .foregroundStyle(securityTint)
                Text(securityExplanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(10)
            .background {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(securityTint.opacity(0.08))
            }
        }
        .padding(16)
        .surfaceCard()
    }

    private var credentialsCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            cardHeader(
                icon: "key.horizontal.fill",
                title: "必填凭据",
                detail: "凭据只保存在当前运行内存中，不写入磁盘或日志。"
            )

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(usernameLabel)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField(
                        model.serviceAuthService.usernamePlaceholder,
                        text: Binding(
                            get: { model.serviceAuthUsername },
                            set: { model.serviceAuthUsername = $0 }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("密码（必填）")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        SecureField(
                            L10n.t("协议密码", "Protocol password"),
                            text: Binding(
                                get: { model.serviceAuthPassword },
                                set: { model.serviceAuthPassword = $0 }
                            )
                        )
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))

                        Button {
                            model.clearServiceAuthPassword()
                        } label: {
                            Image(systemName: "xmark.circle")
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .help(L10n.t("清除密码", "Clear password"))
                    }
                }
            }

            Toggle(
                L10n.t("检测完成后立即清除密码", "Clear password after check"),
                isOn: Binding(
                    get: { model.serviceAuthClearsPassword },
                    set: { model.serviceAuthClearsPassword = $0 }
                )
            )
            .toggleStyle(.checkbox)
            .font(.callout)
        }
        .padding(16)
        .surfaceCard()
    }

    @ViewBuilder
    private var optionsCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            cardHeader(
                icon: "slider.horizontal.3",
                title: "协议选项",
                detail: "以下均为可选参数，留空时使用服务器默认行为。"
            )

            switch model.serviceAuthService {
            case .ftp:
                labeledField(
                    "FTP Account（ACCT，可选）",
                    placeholder: "仅服务器要求 FTP account 时填写",
                    keyPath: \.ftpAccount
                )
                Text("用于 FTP 的 ACCT 登录步骤；普通 USER / PASS 服务器通常无需填写。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .smtp:
                HStack(alignment: .bottom, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("AUTH 机制（可选）")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Picker(
                            "AUTH 机制",
                            selection: Binding(
                                get: { model.serviceAuthOptions.loginMechanism },
                                set: { model.serviceAuthOptions.loginMechanism = $0 }
                            )
                        ) {
                            ForEach(ServiceAuthMechanism.allCases) { mechanism in
                                Text(mechanism.title).tag(mechanism)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(width: 150)
                    }
                    labeledField(
                        "授权身份 / AUTH 地址（可选）",
                        placeholder: "例如 sender@example.com",
                        keyPath: \.smtpAuthIdentity
                    )
                }
            case .ldap:
                HStack(alignment: .bottom, spacing: 12) {
                    labeledField(
                        "Base DN（可选）",
                        placeholder: "例如 dc=example,dc=com",
                        keyPath: \.ldapBaseDN
                    )
                    VStack(alignment: .leading, spacing: 4) {
                        Text("搜索范围（可选）")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Picker(
                            "搜索范围",
                            selection: Binding(
                                get: { model.serviceAuthOptions.ldapSearchScope },
                                set: { model.serviceAuthOptions.ldapSearchScope = $0 }
                            )
                        ) {
                            ForEach(LDAPSearchScope.allCases) { scope in
                                Text(scope.title).tag(scope)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(width: 180)
                    }
                }
                labeledField(
                    "搜索过滤器（可选）",
                    placeholder: "(objectClass=*)",
                    keyPath: \.ldapFilter
                )
                Text("留空过滤器时使用 (objectClass=*)；Base DN、范围和过滤器会编码到 LDAP URL。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .imap:
                HStack(alignment: .bottom, spacing: 12) {
                    labeledField(
                        "邮箱 / Mailbox（可选）",
                        placeholder: "例如 INBOX",
                        keyPath: \.imapMailbox
                    )
                    VStack(alignment: .leading, spacing: 4) {
                        Text("认证机制（可选）")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Picker(
                            "认证机制",
                            selection: Binding(
                                get: { model.serviceAuthOptions.loginMechanism },
                                set: { model.serviceAuthOptions.loginMechanism = $0 }
                            )
                        ) {
                            ForEach(ServiceAuthMechanism.allCases) { mechanism in
                                Text(mechanism.title).tag(mechanism)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(width: 150)
                    }
                }
            case .pop3:
                VStack(alignment: .leading, spacing: 4) {
                    Text("认证机制（可选）")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Picker(
                        "认证机制",
                        selection: Binding(
                            get: { model.serviceAuthOptions.loginMechanism },
                            set: { model.serviceAuthOptions.loginMechanism = $0 }
                        )
                    ) {
                        ForEach(ServiceAuthMechanism.allCases) { mechanism in
                            Text(mechanism.title).tag(mechanism)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(width: 150)
                }
                Text("自动协商会使用服务器声明且系统协议客户端支持的认证方式。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .surfaceCard()
    }

    private var actionRow: some View {
        HStack {
            Text("\(model.serviceAuthService.detail) · 最长等待 15 秒")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()
            Button {
                if isAuthenticating {
                    model.cancel()
                } else {
                    model.startServiceAuth()
                }
            } label: {
                if isAuthenticating {
                    Label("取消验证", systemImage: "stop.fill")
                } else {
                    Label("验证登录", systemImage: "key.horizontal.fill")
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(isAuthenticating ? .orange : .accentColor)
            .disabled(model.isRunning && !isAuthenticating)
        }
    }

    private var usernameLabel: String {
        if model.serviceAuthService == .ldap {
            return "Bind DN（必填）"
        }
        return "用户名（必填）"
    }

    private var effectiveServiceSecurity: ServiceSecurityPolicy {
        model.serviceAuthSecurity.resolved(
            service: model.serviceAuthService,
            port: UInt16(clamping: max(model.serviceAuthPort, 0))
        )
    }

    private var securityExplanation: String {
        if model.serviceAuthService == .ldap,
           effectiveServiceSecurity == .startTLS {
            return "macOS 自带 LDAP 客户端不支持 STARTTLS。LDAP 389 可选择不加密，安全场景请使用 LDAPS 636。"
        }
        return switch effectiveServiceSecurity {
        case .none:
            "凭据会通过未加密的协议连接发送。仅在可信网络或测试环境中使用。"
        case .startTLS:
            "先建立服务连接，再要求升级到 TLS；证书验证失败时会终止检测。"
        case .implicitTLS:
            "从连接开始即使用 TLS，并验证服务器证书。"
        case .automatic:
            "自动选择连接安全模式。"
        }
    }

    private var securityIcon: String {
        effectiveServiceSecurity == .none
            || (model.serviceAuthService == .ldap
                && effectiveServiceSecurity == .startTLS)
            ? "exclamationmark.shield.fill"
            : "lock.shield.fill"
    }

    private var securityTint: Color {
        effectiveServiceSecurity == .none
            || (model.serviceAuthService == .ldap
                && effectiveServiceSecurity == .startTLS)
            ? .orange
            : .green
    }

    private func cardHeader(
        icon: String,
        title: String,
        detail: String
    ) -> some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.accentColor.opacity(0.11))
                Image(systemName: icon)
                    .foregroundStyle(Color.accentColor)
            }
            .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private func labeledField(
        _ title: String,
        placeholder: String,
        keyPath: WritableKeyPath<ServiceAuthOptions, String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            TextField(
                L10n.translate(placeholder),
                text: Binding(
                    get: { model.serviceAuthOptions[keyPath: keyPath] },
                    set: { model.serviceAuthOptions[keyPath: keyPath] = $0 }
                )
            )
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
        }
    }

    private func resultCard(_ result: ServiceAuthResult) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: resultIcon(result.outcome))
                .foregroundStyle(resultColor(result.outcome))
                .font(.title3)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(result.outcome.title)
                        .font(.headline)
                        .foregroundStyle(resultColor(result.outcome))
                    Text(result.service.rawValue)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                }
                Text(result.detail)
                    .font(.callout)
                    .textSelection(.enabled)
                HStack(spacing: 10) {
                    Text("\(result.host):\(result.port)")
                    Text(result.security.title)
                    Text(String(format: "%.0f ms", result.durationMilliseconds))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(13)
        .background {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(resultColor(result.outcome).opacity(0.08))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(resultColor(result.outcome).opacity(0.22))
        }
    }

    private func resultIcon(_ outcome: ServiceAuthOutcome) -> String {
        switch outcome {
        case .authenticated: "checkmark.shield.fill"
        case .rejected: "xmark.shield.fill"
        case .unreachable, .timeout: "network.slash"
        case .tlsFailure: "lock.trianglebadge.exclamationmark.fill"
        case .failed: "exclamationmark.triangle.fill"
        }
    }

    private func resultColor(_ outcome: ServiceAuthOutcome) -> Color {
        switch outcome {
        case .authenticated: .green
        case .rejected, .tlsFailure: .red
        case .unreachable, .timeout, .failed: .orange
        }
    }
}
