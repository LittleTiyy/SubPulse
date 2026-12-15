import Foundation

public struct CurrencyOption: Identifiable, Equatable, Sendable {
    public var id: String { code }
    public var code: String
    public var symbol: String
    public var name: String
    public var fractionDigits: Int

    public static let common: [CurrencyOption] = [
        .init(code: "CNY", symbol: "¥", name: "人民币", fractionDigits: 2),
        .init(code: "USD", symbol: "$", name: "美元", fractionDigits: 2),
        .init(code: "HKD", symbol: "HK$", name: "港币", fractionDigits: 2),
        .init(code: "JPY", symbol: "¥", name: "日元", fractionDigits: 0),
        .init(code: "EUR", symbol: "€", name: "欧元", fractionDigits: 2),
        .init(code: "GBP", symbol: "£", name: "英镑", fractionDigits: 2),
        .init(code: "TWD", symbol: "NT$", name: "新台币", fractionDigits: 0),
        .init(code: "SGD", symbol: "S$", name: "新加坡元", fractionDigits: 2),
        .init(code: "KRW", symbol: "₩", name: "韩元", fractionDigits: 0),
        .init(code: "AUD", symbol: "A$", name: "澳元", fractionDigits: 2),
        .init(code: "CAD", symbol: "C$", name: "加元", fractionDigits: 2),
        .init(code: "TRY", symbol: "₺", name: "土耳其里拉", fractionDigits: 2),
        .init(code: "NGN", symbol: "₦", name: "尼日利亚奈拉", fractionDigits: 0),
        .init(code: "ARS", symbol: "ARS$", name: "阿根廷比索", fractionDigits: 0)
    ]

    public static func option(for code: String) -> CurrencyOption {
        let upper = code.uppercased()
        return common.first { $0.code == upper } ?? .init(code: upper, symbol: upper + " ", name: upper, fractionDigits: 2)
    }
}

/// Rates are stored relative to 1 USD (i.e., `rates["CNY"] = 7.25` means 1 USD = 7.25 CNY).
public struct ExchangeRateSnapshot: Codable, Equatable, Sendable {
    public var base: String
    public var rates: [String: Double]
    public var manualOverrides: [String: Double]
    public var source: String
    public var updatedAt: Date

    public init(
        base: String = "USD",
        rates: [String: Double] = Self.fallbackRates,
        manualOverrides: [String: Double] = [:],
        source: String = "内置默认汇率",
        updatedAt: Date = Date()
    ) {
        self.base = base
        self.rates = rates
        self.manualOverrides = manualOverrides
        self.source = source
        self.updatedAt = updatedAt
    }

    public static let fallbackRates: [String: Double] = [
        "USD": 1.0,
        "CNY": 7.25,
        "HKD": 7.78,
        "JPY": 153.5,
        "EUR": 0.94,
        "GBP": 0.79,
        "TWD": 32.4,
        "SGD": 1.34,
        "KRW": 1395.0,
        "AUD": 1.54,
        "CAD": 1.40,
        "TRY": 34.8,
        "NGN": 1620.0,
        "ARS": 1015.0
    ]

    public func rateRelativeToUSD(for code: String) -> Double {
        let upper = code.uppercased()
        if upper == "USD" { return 1.0 }
        if let override = manualOverrides[upper], override > 0 { return override }
        if let live = rates[upper], live > 0 { return live }
        if let fallback = Self.fallbackRates[upper], fallback > 0 { return fallback }
        return 1.0
    }

    public func convert(amount: Double, from sourceCode: String, to targetCode: String) -> Double {
        let src = sourceCode.uppercased()
        let dst = targetCode.uppercased()
        if src == dst { return amount }
        let srcRate = rateRelativeToUSD(for: src)
        let dstRate = rateRelativeToUSD(for: dst)
        guard srcRate > 0 else { return amount }
        return (amount / srcRate) * dstRate
    }

    public static func format(amount: Double, currencyCode: String, masked: Bool = false) -> String {
        if masked { return "****" }
        let opt = CurrencyOption.option(for: currencyCode)
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = opt.fractionDigits
        formatter.maximumFractionDigits = opt.fractionDigits
        let text = formatter.string(from: NSNumber(value: amount)) ?? String(format: "%.\(opt.fractionDigits)f", amount)
        return opt.symbol + text
    }
}

public enum ExchangeRateService {
    public static var cacheURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/SubPulse/fx-cache.json")
    }

    public static func loadCached() -> ExchangeRateSnapshot {
        guard let data = try? Data(contentsOf: cacheURL),
              let decoded = try? JSONDecoder().decode(ExchangeRateSnapshot.self, from: data) else {
            return ExchangeRateSnapshot()
        }
        return decoded
    }

    public static func saveCache(_ snapshot: ExchangeRateSnapshot) {
        let fm = FileManager.default
        let dir = cacheURL.deletingLastPathComponent()
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: cacheURL, options: .atomic)
        }
    }

    public static func fetchLatest(existingOverrides: [String: Double] = [:], session: URLSession = .shared) async -> ExchangeRateSnapshot {
        // Primary: open.er-api.com (free, no key, supports 160+ currencies including TRY/NGN/ARS/TWD)
        if let snapshot = await fetchFromOpenER(overrides: existingOverrides, session: session) {
            saveCache(snapshot)
            return snapshot
        }
        // Fallback: Frankfurter (ECB official rates, free, no key)
        if let snapshot = await fetchFromFrankfurter(overrides: existingOverrides, session: session) {
            saveCache(snapshot)
            return snapshot
        }
        var cached = loadCached()
        cached.manualOverrides = existingOverrides
        return cached
    }

    private static func fetchFromOpenER(overrides: [String: Double], session: URLSession) async -> ExchangeRateSnapshot? {
        guard let url = URL(string: "https://open.er-api.com/v6/latest/USD") else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 10)
        req.setValue("SubPulse/1.0", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await session.data(for: req),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawRates = json["rates"] as? [String: Any] else { return nil }
        var parsed: [String: Double] = ["USD": 1.0]
        for (k, v) in rawRates {
            if let num = v as? NSNumber { parsed[k.uppercased()] = num.doubleValue }
        }
        guard parsed.count > 10 else { return nil }
        return ExchangeRateSnapshot(base: "USD", rates: parsed, manualOverrides: overrides, source: "ExchangeRate-API", updatedAt: Date())
    }

    private static func fetchFromFrankfurter(overrides: [String: Double], session: URLSession) async -> ExchangeRateSnapshot? {
        guard let url = URL(string: "https://api.frankfurter.dev/v1/latest?base=USD") else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 10)
        req.setValue("SubPulse/1.0", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await session.data(for: req),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawRates = json["rates"] as? [String: Any] else { return nil }
        var parsed = ExchangeRateSnapshot.fallbackRates
        parsed["USD"] = 1.0
        for (k, v) in rawRates {
            if let num = v as? NSNumber { parsed[k.uppercased()] = num.doubleValue }
        }
        return ExchangeRateSnapshot(base: "USD", rates: parsed, manualOverrides: overrides, source: "Frankfurter (ECB)", updatedAt: Date())
    }
}
