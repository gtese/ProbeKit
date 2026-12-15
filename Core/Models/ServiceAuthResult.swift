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
        case .ftp: "FTP 用户名"
        case .smtp, .imap, .pop3: "用户名或邮箱"
        case .ldap: "Bind DN，例如 cn=admin,dc=example,dc=com"
        }
    }

    public var detail: String {
        switch self {
        case .ftp: "USER / PASS 登录验证"
        case .smtp: "EHLO 与 SMTP AUTH 验证"
        case .ldap: "LDAP BIND 凭据验证"
        case .imap: "LOGIN 凭据验证"
        case .pop3: "USER / PASS 凭据验证"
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
        case .automatic: "自动"
        case .none: "不加密"
        case .startTLS: "STARTTLS"
        case .implicitTLS: "隐式 TLS"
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
        case .automatic: "自动协商"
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
        case .base: "Base（仅基准对象）"
        case .one: "One（下一层）"
        case .sub: "Sub（整棵子树）"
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
        case .authenticated: "认证成功"
        case .rejected: "凭据被拒绝"
        case .unreachable: "无法连接"
        case .timeout: "连接超时"
        case .tlsFailure: "TLS 失败"
        case .failed: "检测失败"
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
