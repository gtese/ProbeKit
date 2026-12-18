import Foundation

public enum AuthenticatedService: String, CaseIterable, Identifiable, Codable, Sendable {
    case ftp = "FTP"
    case smtp = "SMTP"
    case ldap = "LDAP"
    case imap = "IMAP"
    case pop3 = "POP3"

    public var id: String { rawValue }

    public var defaultPort: UInt16 {
        switch self {
        case .ftp: 21
        case .smtp: 587
        case .ldap: 389
        case .imap: 143
        case .pop3: 110
        }
    }

    public var usernamePlaceholder: String {
        switch self {
        case .ftp: L10n.t("FTP 用户名", "FTP username")
        case .smtp, .imap, .pop3: L10n.t("用户名或邮箱", "Username or email")
        case .ldap: L10n.t("Bind DN，例如 cn=admin,dc=example,dc=com", "Bind DN, e.g. cn=admin,dc=example,dc=com")
        }
    }

    public var detail: String {
        switch self {
        case .ftp: L10n.t("USER / PASS 登录验证", "USER / PASS login check")
        case .smtp: L10n.t("EHLO 与 SMTP AUTH 验证", "EHLO and SMTP AUTH check")
        case .ldap: L10n.t("LDAP BIND 凭据验证", "LDAP BIND credential check")
        case .imap: L10n.t("LOGIN 凭据验证", "LOGIN credential check")
        case .pop3: L10n.t("USER / PASS 凭据验证", "USER / PASS credential check")
        }
    }
}

public enum ServiceSecurityPolicy: String, CaseIterable, Identifiable, Codable, Sendable {
    case automatic
    case none
    case startTLS
    case implicitTLS

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .automatic: L10n.t("自动", "Auto")
        case .none: L10n.t("不加密", "Plain")
        case .startTLS: "STARTTLS"
        case .implicitTLS: L10n.t("隐式 TLS", "Implicit TLS")
        }
    }

    public func resolved(
        service: AuthenticatedService,
        port: UInt16
    ) -> ServiceSecurityPolicy {
        guard self == .automatic else {
            return self
        }

        if [465, 636, 990, 993, 995].contains(port) {
            return .implicitTLS
        }
        if service == .ldap {
            return .none
        }
        return .startTLS
    }
}

public enum ServiceAuthMechanism: String, CaseIterable, Identifiable, Codable, Sendable {
    case automatic
    case plain
    case login
    case cramMD5

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .automatic: L10n.t("自动协商", "Negotiate")
        case .plain: "PLAIN"
        case .login: "LOGIN"
        case .cramMD5: "CRAM-MD5"
        }
    }

    public var curlLoginOption: String? {
        switch self {
        case .automatic: nil
        case .plain: "AUTH=PLAIN"
        case .login: "AUTH=LOGIN"
        case .cramMD5: "AUTH=CRAM-MD5"
        }
    }
}

public enum LDAPSearchScope: String, CaseIterable, Identifiable, Codable, Sendable {
    case base
    case one
    case sub

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .base: L10n.t("Base（仅基准对象）", "Base (object only)")
        case .one: L10n.t("One（下一层）", "One (one level)")
        case .sub: L10n.t("Sub（整棵子树）", "Sub (whole subtree)")
        }
    }
}

public struct ServiceAuthOptions: Equatable, Sendable {
    public var ftpAccount: String
    public var smtpAuthIdentity: String
    public var loginMechanism: ServiceAuthMechanism
    public var ldapBaseDN: String
    public var ldapSearchScope: LDAPSearchScope
    public var ldapFilter: String
    public var imapMailbox: String

    public init(
        ftpAccount: String = "",
        smtpAuthIdentity: String = "",
        loginMechanism: ServiceAuthMechanism = .automatic,
        ldapBaseDN: String = "",
        ldapSearchScope: LDAPSearchScope = .base,
        ldapFilter: String = "(objectClass=*)",
        imapMailbox: String = ""
    ) {
        self.ftpAccount = ftpAccount
        self.smtpAuthIdentity = smtpAuthIdentity
        self.loginMechanism = loginMechanism
        self.ldapBaseDN = ldapBaseDN
        self.ldapSearchScope = ldapSearchScope
        self.ldapFilter = ldapFilter
        self.imapMailbox = imapMailbox
    }
}

public struct ServiceAuthRequest: Sendable {
    public let host: String
    public let port: UInt16
    public let service: AuthenticatedService
    public let security: ServiceSecurityPolicy
    public let username: String
    public let password: String
    public let options: ServiceAuthOptions

    public init(
        host: String,
        port: UInt16,
        service: AuthenticatedService,
        security: ServiceSecurityPolicy,
        username: String,
        password: String,
        options: ServiceAuthOptions = ServiceAuthOptions()
    ) {
        self.host = host
        self.port = port
        self.service = service
        self.security = security
        self.username = username
        self.password = password
        self.options = options
    }
}

public enum ServiceAuthOutcome: String, Codable, Sendable {
    case authenticated
    case rejected
    case unreachable
    case timeout
    case tlsFailure
    case failed

    public var title: String {
        switch self {
        case .authenticated: L10n.t("认证成功", "Authenticated")
        case .rejected: L10n.t("凭据被拒绝", "Credentials rejected")
        case .unreachable: L10n.t("无法连接", "Cannot connect")
        case .timeout: L10n.t("连接超时", "Connection timed out")
        case .tlsFailure: L10n.t("TLS 失败", "TLS failure")
        case .failed: L10n.t("检测失败", "Check failed")
        }
    }

    public var isSuccess: Bool {
        self == .authenticated
    }
}

public struct ServiceAuthResult: Codable, Equatable, Sendable {
    public let service: AuthenticatedService
    public let host: String
    public let port: UInt16
    public let security: ServiceSecurityPolicy
    public let outcome: ServiceAuthOutcome
    public let detail: String
    public let durationMilliseconds: Double

    public init(
        service: AuthenticatedService,
        host: String,
        port: UInt16,
        security: ServiceSecurityPolicy,
        outcome: ServiceAuthOutcome,
        detail: String,
        durationMilliseconds: Double
    ) {
        self.service = service
        self.host = host
        self.port = port
        self.security = security
        self.outcome = outcome
        self.detail = detail
        self.durationMilliseconds = durationMilliseconds
    }
}
