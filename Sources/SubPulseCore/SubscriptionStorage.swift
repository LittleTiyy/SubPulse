import Foundation

public struct SubPulseConfigDocument: Codable, Equatable, Sendable {
    public var version: Int
    public var displayCurrency: String
    public var manualExchangeRates: [String: Double]
    public var subscriptions: [SubscriptionItem]
    public var accountTags: [String: String]

    public init(
        version: Int = 1,
        displayCurrency: String = "CNY",
        manualExchangeRates: [String: Double] = [:],
        subscriptions: [SubscriptionItem] = [],
        accountTags: [String: String] = [:]
    ) {
        self.version = version
        self.displayCurrency = displayCurrency
        self.manualExchangeRates = manualExchangeRates
        self.subscriptions = subscriptions
        self.accountTags = accountTags
    }
}

public enum SubscriptionStorage {
    public static var defaultFileURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/SubPulse/subscriptions.json")
    }

    private static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }

    private static var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    public static func load(from url: URL = defaultFileURL) -> SubPulseConfigDocument {
        guard let data = try? Data(contentsOf: url),
              let doc = try? decoder.decode(SubPulseConfigDocument.self, from: data) else {
            return SubPulseConfigDocument()
        }
        return doc
    }

    public static func save(_ document: SubPulseConfigDocument, to url: URL = defaultFileURL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try encoder.encode(document)
        try data.write(to: url, options: .atomic)
    }

    public static func exportJSON(_ document: SubPulseConfigDocument) throws -> Data {
        try encoder.encode(document)
    }

    public static func importJSON(_ data: Data) throws -> SubPulseConfigDocument {
        try decoder.decode(SubPulseConfigDocument.self, from: data)
    }
}
