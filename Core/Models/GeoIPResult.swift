import Foundation

public struct GeoIPResult: Equatable, Sendable {
    public let ip: String
    public let country: String
    public let countryCode: String
    public let region: String
    public let city: String
    public let isp: String
    public let organization: String
    public let asn: String
    public let latitude: Double?
    public let longitude: Double?
    public let timezone: String
    public let provider: String
    public let fetchedAt: Date

    public init(
        ip: String,
        country: String,
        countryCode: String,
        region: String,
        city: String,
        isp: String,
        organization: String,
        asn: String,
        latitude: Double?,
        longitude: Double?,
        timezone: String,
        provider: String,
        fetchedAt: Date = Date()
    ) {
        self.ip = ip
        self.country = country
        self.countryCode = countryCode
        self.region = region
        self.city = city
        self.isp = isp
        self.organization = organization
        self.asn = asn
        self.latitude = latitude
        self.longitude = longitude
        self.timezone = timezone
        self.provider = provider
        self.fetchedAt = fetchedAt
    }
}
