import Foundation

public struct ServiceAuthProbeService: Sendable {
    private let runner: CommandRunner

    public init(runner: CommandRunner = CommandRunner()) {
        self.runner = runner
    }

    public func probe(_ request: ServiceAuthRequest) async throws -> ServiceAuthResult {
        try Task.checkCancellation()

        let started = DispatchTime.now().uptimeNanoseconds
        let security = request.security.resolved(
            service: request.service,
            port: request.port
        )
        var configuration = try Self.configuration(
            for: request,
            security: security
        )
        defer {
            configuration.resetBytes(in: 0..<configuration.count)
            configuration.removeAll(keepingCapacity: false)
        }

        let command = try await runner.run(
            executable: "/usr/bin/curl",
            arguments: ["--config", "-"],
            standardInput: configuration
        )
        let outcome = Self.outcome(forExitStatus: command.status)
        let duration = Double(
            DispatchTime.now().uptimeNanoseconds - started
        ) / 1_000_000

        return ServiceAuthResult(
            service: request.service,
            host: request.host,
            port: request.port,
            security: security,
            outcome: outcome,
            detail: Self.detail(
                for: outcome,
                status: command.status,
                serverError: command.stderr,
                username: request.username,
                password: request.password
            ),
            durationMilliseconds: duration
        )
    }

    public static func outcome(forExitStatus status: Int32) -> ServiceAuthOutcome {
        switch status {
        case 0:
            .authenticated
        case 38, 67:
            .rejected
        case 6, 7:
            .unreachable
        case 28:
            .timeout
        case 35, 51, 58, 59, 60, 64, 66, 77, 80, 83, 90, 91, 98:
            .tlsFailure
        default:
            .failed
        }
    }

    private static func configuration(
        for request: ServiceAuthRequest,
        security: ServiceSecurityPolicy
    ) throws -> Data {
        let host = try normalizedHost(request.host)
        guard !request.username.isEmpty else {
            throw ServiceAuthProbeError.message(L10n.t("请输入用户名或 Bind DN。", "Enter a username or Bind DN."))
        }
        guard !request.password.isEmpty else {
            throw ServiceAuthProbeError.message(L10n.t("请输入密码。", "Enter a password."))
        }
        try validateCredential(request.username)
        try validateCredential(request.password)

        let scheme: String
        switch (request.service, security) {
        case (.ftp, .implicitTLS): scheme = "ftps"
        case (.smtp, .implicitTLS): scheme = "smtps"
        case (.ldap, .implicitTLS): scheme = "ldaps"
        case (.imap, .implicitTLS): scheme = "imaps"
        case (.pop3, .implicitTLS): scheme = "pop3s"
        case (.ftp, _): scheme = "ftp"
        case (.smtp, _): scheme = "smtp"
        case (.ldap, _): scheme = "ldap"
        case (.imap, _): scheme = "imap"
        case (.pop3, _): scheme = "pop3"
        }

        let path: String
        switch request.service {
        case .ldap:
            let base = percentEncoded(request.options.ldapBaseDN)
            let filter = request.options.ldapFilter.trimmingCharacters(
                in: .whitespacesAndNewlines
            )
            let encodedFilter = percentEncoded(
                filter.isEmpty ? "(objectClass=*)" : filter
            )
            path = "/\(base)??\(request.options.ldapSearchScope.rawValue)?\(encodedFilter)"
        case .imap:
            let mailbox = request.options.imapMailbox.trimmingCharacters(
                in: .whitespacesAndNewlines
            )
            path = mailbox.isEmpty ? "/" : "/" + percentEncoded(mailbox)
        case .ftp, .smtp, .pop3:
            path = "/"
        }
        var lines = [
            "url = \"\(scheme)://\(host):\(request.port)\(path)\"",
            "user = \"\(quote(request.username)):\(quote(request.password))\"",
            "silent",
            "show-error",
            "no-progress-meter",
            "connect-timeout = 6",
            "max-time = 15",
            "output = \"/dev/null\""
        ]

        if security == .startTLS {
            lines.append("ssl-reqd")
        }
        if request.service == .ftp,
           !request.options.ftpAccount.isEmpty {
            try validateCredential(request.options.ftpAccount)
            lines.append("ftp-account = \"\(quote(request.options.ftpAccount))\"")
        }
        if request.service == .smtp,
           !request.options.smtpAuthIdentity.isEmpty {
            try validateCredential(request.options.smtpAuthIdentity)
            lines.append("mail-auth = \"\(quote(request.options.smtpAuthIdentity))\"")
        }
        if [.smtp, .imap, .pop3].contains(request.service),
           let loginOption = request.options.loginMechanism.curlLoginOption {
            lines.append("login-options = \"\(loginOption)\"")
        }
        switch request.service {
        case .ftp:
            lines.append("request = \"PWD\"")
        case .smtp, .imap, .pop3:
            lines.append("request = \"NOOP\"")
        case .ldap:
            break
        }

        return Data((lines.joined(separator: "\n") + "\n").utf8)
    }

    private static func normalizedHost(_ input: String) throws -> String {
        var host = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if host.hasPrefix("["), host.hasSuffix("]") {
            host.removeFirst()
            host.removeLast()
        }
        guard
            !host.isEmpty,
            !host.contains(where: \.isWhitespace),
            !host.contains(where: { "/?#@\"\\".contains($0) })
        else {
            throw ServiceAuthProbeError.message(L10n.t("目标主机格式无效。", "Invalid target host."))
        }
        return host.contains(":") ? "[\(host)]" : host
    }

    private static func validateCredential(_ value: String) throws {
        guard
            value.utf8.count <= 4096,
            !value.contains("\n"),
            !value.contains("\r"),
            !value.contains("\0")
        else {
            throw ServiceAuthProbeError.message(L10n.t("用户名或密码包含不支持的字符。", "The username or password contains unsupported characters."))
        }
    }

    private static func quote(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }

    private static func percentEncoded(_ value: String) -> String {
        let allowed = CharacterSet(
            charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
        )
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
    }

    private static func detail(
        for outcome: ServiceAuthOutcome,
        status: Int32,
        serverError: String,
        username: String,
        password: String
    ) -> String {
        switch outcome {
        case .authenticated:
            return L10n.t("服务器已接受用户名和密码。", "The server accepted the username and password.")
        case .rejected:
            return L10n.t("服务器拒绝了用户名或密码。", "The server rejected the username or password.")
        case .unreachable:
            return L10n.t("无法建立到目标端口的网络连接。", "Could not connect to the target port.")
        case .timeout:
            return L10n.t("在限定时间内未完成连接或认证。", "Connection or authentication did not finish before timeout.")
        case .tlsFailure:
            return L10n.t("TLS 握手或证书验证失败。请检查端口、证书和加密模式。", "TLS handshake or certificate validation failed. Check the port, certificate and security mode.")
        case .failed:
            let cleaned = sanitizedServerError(
                serverError,
                username: username,
                password: password
            )
            return cleaned.isEmpty
                ? L10n.t("认证检测失败（错误代码 \(status)）。", "Login check failed (error \(status)).")
                : cleaned
        }
    }

    private static func sanitizedServerError(
        _ input: String,
        username: String,
        password: String
    ) -> String {
        var value = input
        if !password.isEmpty {
            value = value.replacingOccurrences(of: password, with: "[已隐藏]")
        }
        if !username.isEmpty {
            value = value.replacingOccurrences(of: username, with: "[已隐藏]")
        }
        value = value
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .replacingOccurrences(of: "curl: ", with: "")
        if value.count > 260 {
            value = String(value.prefix(260)) + "…"
        }
        return value
    }
}

public enum ServiceAuthProbeError: Error, LocalizedError, Sendable {
    case message(String)

    public var errorDescription: String? {
        switch self {
        case let .message(message): message
        }
    }
}
