import Foundation

public enum BillingCycleKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case monthly
    case yearly
    case quarterly
    case semiannual
    case weekly
    case biweekly
    case daily
    case customDays
    case oneTime

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .monthly: "月付"
        case .yearly: "年付"
        case .quarterly: "季付"
        case .semiannual: "半年付"
        case .weekly: "周付"
        case .biweekly: "双周付"
        case .daily: "日付"
        case .customDays: "自定义天数"
        case .oneTime: "一次性买断"
        }
    }

    public func badgeText(customDays: Int?) -> String {
        if self == .customDays, let days = customDays, days > 0 {
            return "每\(days)天"
        }
        return title
    }

    public func monthlyMultiplier(customDays: Int?) -> Double {
        switch self {
        case .monthly: 1.0
        case .yearly: 1.0 / 12.0
        case .quarterly: 1.0 / 3.0
        case .semiannual: 1.0 / 6.0
        case .weekly: 52.0 / 12.0
        case .biweekly: 26.0 / 12.0
        case .daily: 30.4375
        case .customDays: 30.4375 / Double(max(1, customDays ?? 30))
        case .oneTime: 0.0
        }
    }

    public func nextDate(after date: Date, customDays: Int?, calendar: Calendar = .current) -> Date? {
        switch self {
        case .monthly: calendar.date(byAdding: .month, value: 1, to: date)
        case .yearly: calendar.date(byAdding: .year, value: 1, to: date)
        case .quarterly: calendar.date(byAdding: .month, value: 3, to: date)
        case .semiannual: calendar.date(byAdding: .month, value: 6, to: date)
        case .weekly: calendar.date(byAdding: .day, value: 7, to: date)
        case .biweekly: calendar.date(byAdding: .day, value: 14, to: date)
        case .daily: calendar.date(byAdding: .day, value: 1, to: date)
        case .customDays: calendar.date(byAdding: .day, value: max(1, customDays ?? 30), to: date)
        case .oneTime: nil
        }
    }
}

public enum SubscriptionCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case ai
    case cloud
    case media
    case productivity
    case infra
    case lifestyle
    case other

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .ai: "AI 工具"
        case .cloud: "云存储"
        case .media: "影音娱乐"
        case .productivity: "效率软件"
        case .infra: "服务器 / 网络"
        case .lifestyle: "生活会员"
        case .other: "其他"
        }
    }

    public var colorHex: String {
        switch self {
        case .ai: "3B82F6"
        case .cloud: "0EA5E9"
        case .media: "22C55E"
        case .productivity: "8B5CF6"
        case .infra: "F97316"
        case .lifestyle: "EC4899"
        case .other: "64748B"
        }
    }
}

public enum SubscriptionChannel: String, Codable, CaseIterable, Identifiable, Sendable {
    case appStore
    case officialWeb
    case googlePlay
    case alipayWechat
    case sharedGroup
    case other

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .appStore: "App Store 订阅"
        case .officialWeb: "官网订阅"
        case .googlePlay: "Google Play"
        case .alipayWechat: "支付宝 / 微信"
        case .sharedGroup: "拼车 / 代充"
        case .other: "其他渠道"
        }
    }
}

public enum SubscriptionLoginMethod: String, Codable, CaseIterable, Identifiable, Sendable {
    case google
    case github
    case apple
    case email
    case phone
    case other

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .google: "Google 登录"
        case .github: "GitHub 登录"
        case .apple: "Apple 登录"
        case .email: "邮箱登录"
        case .phone: "手机号登录"
        case .other: "其他方式"
        }
    }
}

public enum SplitMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case equal
    case custom

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .none: return "不拆分"
        case .equal: return "按人数均分"
        case .custom: return "自定义实付"
        }
    }
}

public struct AISubscriptionLink: Codable, Equatable, Sendable {
    public var provider: String
    public var accountID: String?
    public var primaryPeriod: String?

    public init(provider: String, accountID: String? = nil, primaryPeriod: String? = nil) {
        self.provider = provider
        self.accountID = accountID
        self.primaryPeriod = primaryPeriod
    }
}

public struct SubscriptionItem: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var amount: Double
    public var currencyCode: String
    public var cycle: BillingCycleKind
    public var customCycleDays: Int?
    public var startDate: Date?
    public var nextBillingDate: Date
    public var iconKey: String?
    public var category: SubscriptionCategory
    public var autoRenew: Bool
    public var isTrial: Bool
    public var trialEndDate: Date?
    public var reminderDaysBefore: Int
    public var channel: SubscriptionChannel?
    public var customChannelName: String?
    public var loginMethod: SubscriptionLoginMethod?
    public var loginAccount: String?
    public var paymentMethod: String?
    public var splitCount: Int
    public var splitMode: SplitMode?
    public var customSplitAmount: Double?
    public var customSplitCurrencyCode: String?
    public var manageURL: String?
    public var note: String?
    public var brandColorHex: String?
    public var aiLink: AISubscriptionLink?
    public var isPaused: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        amount: Double,
        currencyCode: String = "USD",
        cycle: BillingCycleKind = .monthly,
        customCycleDays: Int? = nil,
        startDate: Date? = nil,
        nextBillingDate: Date = Date(),
        iconKey: String? = nil,
        category: SubscriptionCategory = .ai,
        autoRenew: Bool = true,
        isTrial: Bool = false,
        trialEndDate: Date? = nil,
        reminderDaysBefore: Int = 3,
        channel: SubscriptionChannel? = nil,
        customChannelName: String? = nil,
        loginMethod: SubscriptionLoginMethod? = nil,
        loginAccount: String? = nil,
        paymentMethod: String? = nil,
        splitCount: Int = 1,
        splitMode: SplitMode? = nil,
        customSplitAmount: Double? = nil,
        customSplitCurrencyCode: String? = nil,
        manageURL: String? = nil,
        note: String? = nil,
        brandColorHex: String? = nil,
        aiLink: AISubscriptionLink? = nil,
        isPaused: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.amount = amount
        self.currencyCode = currencyCode.uppercased()
        self.cycle = cycle
        self.customCycleDays = customCycleDays
        self.startDate = startDate
        self.nextBillingDate = nextBillingDate
        self.iconKey = iconKey
        self.category = category
        self.autoRenew = autoRenew
        self.isTrial = isTrial
        self.trialEndDate = trialEndDate
        self.reminderDaysBefore = reminderDaysBefore
        self.channel = channel
        self.customChannelName = customChannelName
        self.loginMethod = loginMethod
        self.loginAccount = loginAccount
        self.paymentMethod = paymentMethod
        self.splitCount = max(1, splitCount)
        self.splitMode = splitMode
        if let custom = customSplitAmount, custom.isFinite, custom >= 0 {
            self.customSplitAmount = custom
        } else {
            self.customSplitAmount = nil
        }
        let normalizedCustomCurrency = customSplitCurrencyCode?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        if let customCurr = normalizedCustomCurrency, !customCurr.isEmpty, customCurr != self.currencyCode {
            self.customSplitCurrencyCode = customCurr
        } else {
            self.customSplitCurrencyCode = nil
        }
        self.manageURL = manageURL
        self.note = note
        self.brandColorHex = brandColorHex
        self.aiLink = aiLink
        self.isPaused = isPaused
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var resolvedSplitMode: SplitMode {
        if let mode = splitMode { return mode }
        if customSplitAmount != nil { return .custom }
        return splitCount > 1 ? .equal : .none
    }

    public var isSharedSplit: Bool {
        resolvedSplitMode != .none
    }

    public var effectiveCurrencyCode: String {
        if resolvedSplitMode == .custom,
           let customCurr = customSplitCurrencyCode?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
           !customCurr.isEmpty {
            return customCurr
        }
        return currencyCode
    }

    /// Personal share after splitting (e.g. family plan or custom carpool amount).
    public var effectiveAmount: Double {
        switch resolvedSplitMode {
        case .none:
            return amount
        case .equal:
            return amount / Double(max(1, splitCount))
        case .custom:
            if let custom = customSplitAmount, custom.isFinite, custom >= 0 {
                return custom
            }
            return amount
        }
    }

    public var cycleBadge: String {
        cycle.badgeText(customDays: customCycleDays)
    }

    public var displayChannel: String? {
        if let custom = customChannelName?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return custom
        }
        return channel?.title
    }

    public var trimmedNote: String? {
        guard let n = note?.trimmingCharacters(in: .whitespacesAndNewlines), !n.isEmpty else { return nil }
        return n
    }

    public var trimmedLoginAccount: String? {
        guard let a = loginAccount?.trimmingCharacters(in: .whitespacesAndNewlines), !a.isEmpty else { return nil }
        return a
    }

    /// Computes the next billing date strictly >= today from a subscription start date.
    public static func nextBillingDate(
        fromStart startDate: Date,
        cycle: BillingCycleKind,
        customDays: Int?,
        reference now: Date = Date(),
        calendar: Calendar = .current
    ) -> Date {
        let today = calendar.startOfDay(for: now)
        var cursor = calendar.startOfDay(for: startDate)
        guard cycle != .oneTime else { return cursor }
        if cursor > today { return cursor }
        var safety = 0
        while cursor <= today && safety < 1000 {
            guard let next = cycle.nextDate(after: cursor, customDays: customDays, calendar: calendar) else { break }
            cursor = next
            safety += 1
        }
        return cursor
    }

    /// Computes the next billing date that is >= start of today when autoRenew is on.
    public func upcomingBillingDate(reference now: Date = Date(), calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        var current = calendar.startOfDay(for: nextBillingDate)
        guard autoRenew, cycle != .oneTime else { return current }
        var guardCounter = 0
        while current < today && guardCounter < 500 {
            guard let next = cycle.nextDate(after: current, customDays: customCycleDays, calendar: calendar) else { break }
            current = next
            guardCounter += 1
        }
        return current
    }

    public func daysUntilRenewal(reference now: Date = Date(), calendar: Calendar = .current) -> Int {
        let today = calendar.startOfDay(for: now)
        let target = upcomingBillingDate(reference: now, calendar: calendar)
        return calendar.dateComponents([.day], from: today, to: target).day ?? 0
    }

    public func monthlyEquivalent(in displayCurrency: String, rates: ExchangeRateSnapshot) -> Double {
        guard !isPaused else { return 0 }
        let converted = rates.convert(amount: effectiveAmount, from: effectiveCurrencyCode, to: displayCurrency)
        return converted * cycle.monthlyMultiplier(customDays: customCycleDays)
    }

    public func convertedEffectiveAmount(in displayCurrency: String, rates: ExchangeRateSnapshot) -> Double {
        rates.convert(amount: effectiveAmount, from: effectiveCurrencyCode, to: displayCurrency)
    }

    /// Returns all billing occurrences within [startDate, endDate).
    public func billingOccurrences(from startDate: Date, to endDate: Date, calendar: Calendar = .current) -> [Date] {
        guard !isPaused else { return [] }
        var result: [Date] = []
        var cursor = calendar.startOfDay(for: nextBillingDate)
        let start = calendar.startOfDay(for: startDate)
        let end = calendar.startOfDay(for: endDate)

        if cycle == .oneTime {
            if cursor >= start && cursor < end { result.append(cursor) }
            return result
        }

        // Fast-forward to >= start
        var safety = 0
        while cursor < start && safety < 1000 {
            guard let next = cycle.nextDate(after: cursor, customDays: customCycleDays, calendar: calendar) else { break }
            cursor = next
            safety += 1
        }
        while cursor < end && safety < 1500 {
            if cursor >= start { result.append(cursor) }
            if !autoRenew { break }
            guard let next = cycle.nextDate(after: cursor, customDays: customCycleDays, calendar: calendar) else { break }
            cursor = next
            safety += 1
        }
        return result
    }
}

public struct MonthlyCashflowPoint: Identifiable, Equatable, Sendable {
    public var id: String
    public var monthIndex: Int
    public var label: String
    public var amount: Double
    public var itemCount: Int
    public var hasAnnualSpike: Bool

    public init(id: String, monthIndex: Int, label: String, amount: Double, itemCount: Int, hasAnnualSpike: Bool) {
        self.id = id
        self.monthIndex = monthIndex
        self.label = label
        self.amount = amount
        self.itemCount = itemCount
        self.hasAnnualSpike = hasAnnualSpike
    }
}

public struct SpendBreakdownRow: Identifiable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var amount: Double
    public var share: Double
    public var count: Int
    public var colorHex: String

    public init(id: String, title: String, amount: Double, share: Double, count: Int, colorHex: String) {
        self.id = id
        self.title = title
        self.amount = amount
        self.share = share
        self.count = count
        self.colorHex = colorHex
    }
}

public struct SubscriptionAnalyticsReport: Equatable, Sendable {
    public var displayCurrency: String
    public var activeCount: Int
    public var pausedCount: Int
    public var monthlyEquivalentTotal: Double
    public var yearlyEquivalentTotal: Double
    public var currentMonthCashflow: Double
    public var currentMonthItemCount: Int
    public var next12MonthsCashflowTotal: Double
    public var upcoming7DaysTotal: Double
    public var upcoming7DaysItems: [SubscriptionItem]
    public var aiMonthlyTotal: Double
    public var aiShare: Double
    public var cashflow12Months: [MonthlyCashflowPoint]
    public var byCategory: [SpendBreakdownRow]
    public var byChannel: [SpendBreakdownRow]
    public var byCurrency: [SpendBreakdownRow]
    public var byCycle: [SpendBreakdownRow]
    public var bySubscription: [SpendBreakdownRow]

    public static func build(
        items: [SubscriptionItem],
        displayCurrency: String,
        rates: ExchangeRateSnapshot,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Self {
        let active = items.filter { !$0.isPaused }
        let pausedCount = items.count - active.count

        let monthlyEq = active.reduce(0.0) { $0 + $1.monthlyEquivalent(in: displayCurrency, rates: rates) }
        let yearlyEq = monthlyEq * 12.0

        let aiMonthly = active.filter { $0.category == .ai }
            .reduce(0.0) { $0 + $1.monthlyEquivalent(in: displayCurrency, rates: rates) }
        let aiShare = monthlyEq > 0 ? aiMonthly / monthlyEq : 0

        let upcoming7 = active.filter {
            let days = $0.daysUntilRenewal(reference: now, calendar: calendar)
            return days >= 0 && days <= 7
        }.sorted { $0.daysUntilRenewal(reference: now, calendar: calendar) < $1.daysUntilRenewal(reference: now, calendar: calendar) }
        let upcoming7Total = upcoming7.reduce(0.0) { $0 + $1.convertedEffectiveAmount(in: displayCurrency, rates: rates) }

        // 12-month cashflow starting from current month
        let startOfCurrentMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) ?? now
        var points: [MonthlyCashflowPoint] = []
        var currentMonthTotal = 0.0
        var currentMonthItems = 0
        var total12 = 0.0

        for offset in 0..<12 {
            guard let mStart = calendar.date(byAdding: .month, value: offset, to: startOfCurrentMonth),
                  let mEnd = calendar.date(byAdding: .month, value: 1, to: mStart) else { continue }
            let monthNumber = calendar.component(.month, from: mStart)
            let yearNumber = calendar.component(.year, from: mStart)
            var monthSum = 0.0
            var count = 0
            var hasAnnual = false
            for item in active {
                let occ = item.billingOccurrences(from: mStart, to: mEnd, calendar: calendar)
                if !occ.isEmpty {
                    let perCharge = item.convertedEffectiveAmount(in: displayCurrency, rates: rates)
                    monthSum += perCharge * Double(occ.count)
                    count += occ.count
                    if item.cycle == .yearly || item.cycle == .semiannual { hasAnnual = true }
                }
            }
            if offset == 0 {
                currentMonthTotal = monthSum
                currentMonthItems = count
            }
            total12 += monthSum
            points.append(.init(
                id: "\(yearNumber)-\(monthNumber)",
                monthIndex: monthNumber,
                label: "\(monthNumber)月",
                amount: monthSum,
                itemCount: count,
                hasAnnualSpike: hasAnnual
            ))
        }

        // Breakdowns (monthly equivalent basis)
        func breakdown<K: Hashable>(
            key: (SubscriptionItem) -> K,
            title: (K) -> String,
            color: (K) -> String
        ) -> [SpendBreakdownRow] {
            var sums: [K: (Double, Int)] = [:]
            for item in active {
                let k = key(item)
                let v = item.monthlyEquivalent(in: displayCurrency, rates: rates)
                let cur = sums[k] ?? (0, 0)
                sums[k] = (cur.0 + v, cur.1 + 1)
            }
            return sums.map { k, v in
                SpendBreakdownRow(
                    id: String(describing: k),
                    title: title(k),
                    amount: v.0,
                    share: monthlyEq > 0 ? v.0 / monthlyEq : 0,
                    count: v.1,
                    colorHex: color(k)
                )
            }.sorted { $0.amount > $1.amount }
        }

        let byCat = breakdown(key: \.category, title: \.title, color: \.colorHex)
        let byChan = breakdown(
            key: { $0.displayChannel ?? "未填写渠道" },
            title: { $0 },
            color: { $0.contains("App Store") ? "0EA5E9" : $0.contains("官网") ? "6366F1" : $0.contains("拼车") ? "22C55E" : "64748B" }
        )
        let byCurr = breakdown(
            key: \.effectiveCurrencyCode,
            title: { $0 },
            color: { $0 == "USD" ? "3B82F6" : $0 == "CNY" ? "EF4444" : $0 == "JPY" ? "F59E0B" : "8B5CF6" }
        )
        let byCyc = breakdown(
            key: \.cycle,
            title: \.title,
            color: { $0 == .monthly ? "3B82F6" : $0 == .yearly ? "F59E0B" : "10B981" }
        )
        let bySub: [SpendBreakdownRow] = active.map { item in
            let monthly = item.monthlyEquivalent(in: displayCurrency, rates: rates)
            return SpendBreakdownRow(
                id: item.id.uuidString,
                title: item.name,
                amount: monthly,
                share: monthlyEq > 0 ? monthly / monthlyEq : 0,
                count: 1,
                colorHex: item.brandColorHex ?? item.category.colorHex
            )
        }.sorted { $0.amount > $1.amount }

        return Self(
            displayCurrency: displayCurrency,
            activeCount: active.count,
            pausedCount: pausedCount,
            monthlyEquivalentTotal: monthlyEq,
            yearlyEquivalentTotal: yearlyEq,
            currentMonthCashflow: currentMonthTotal,
            currentMonthItemCount: currentMonthItems,
            next12MonthsCashflowTotal: total12,
            upcoming7DaysTotal: upcoming7Total,
            upcoming7DaysItems: upcoming7,
            aiMonthlyTotal: aiMonthly,
            aiShare: aiShare,
            cashflow12Months: points,
            byCategory: byCat,
            byChannel: byChan,
            byCurrency: byCurr,
            byCycle: byCyc,
            bySubscription: bySub
        )
    }
}

public struct SubscriptionPreset: Identifiable, Sendable {
    public var id: String
    public var name: String
    public var amount: Double
    public var currencyCode: String
    public var cycle: BillingCycleKind
    public var category: SubscriptionCategory
    public var brandColorHex: String
    public var iconKey: String
    public var defaultProvider: String?

    public static let defaults: [SubscriptionPreset] = [
        .init(id: "chatgpt-plus", name: "ChatGPT Plus", amount: 20, currencyCode: "USD", cycle: .monthly, category: .ai, brandColorHex: "10A37F", iconKey: "bubble.left.and.bubble.right.fill", defaultProvider: "local-codex"),
        .init(id: "google-ai-pro", name: "Google AI Pro", amount: 19.99, currencyCode: "USD", cycle: .monthly, category: .ai, brandColorHex: "4285F4", iconKey: "sparkles", defaultProvider: "local-antigravity"),
        .init(id: "opencode-go", name: "OpenCode Go", amount: 10, currencyCode: "USD", cycle: .monthly, category: .ai, brandColorHex: "6366F1", iconKey: "terminal.fill", defaultProvider: "opencode-go"),
        .init(id: "claude-pro", name: "Claude Pro", amount: 20, currencyCode: "USD", cycle: .monthly, category: .ai, brandColorHex: "C86D51", iconKey: "brain.head.profile", defaultProvider: nil),
        .init(id: "cursor-pro", name: "Cursor Pro", amount: 20, currencyCode: "USD", cycle: .monthly, category: .ai, brandColorHex: "262421", iconKey: "cursorarrow.rays", defaultProvider: nil),
        .init(id: "supergrok", name: "SuperGrok", amount: 30, currencyCode: "USD", cycle: .monthly, category: .ai, brandColorHex: "262421", iconKey: "bolt.circle.fill", defaultProvider: "local-grok"),
        .init(id: "github-copilot", name: "GitHub Copilot", amount: 10, currencyCode: "USD", cycle: .monthly, category: .ai, brandColorHex: "24292F", iconKey: "chevron.left.forwardslash.chevron.right", defaultProvider: nil),
        .init(id: "icloud-200", name: "iCloud+ 200GB", amount: 21, currencyCode: "CNY", cycle: .monthly, category: .cloud, brandColorHex: "007AFF", iconKey: "icloud.fill", defaultProvider: nil),
        .init(id: "spotify", name: "Spotify", amount: 10.99, currencyCode: "USD", cycle: .monthly, category: .media, brandColorHex: "1DB954", iconKey: "music.note", defaultProvider: nil),
        .init(id: "netflix", name: "Netflix", amount: 15.99, currencyCode: "USD", cycle: .monthly, category: .media, brandColorHex: "E50914", iconKey: "play.tv.fill", defaultProvider: nil),
        .init(id: "youtube-premium", name: "YouTube Premium", amount: 13.99, currencyCode: "USD", cycle: .monthly, category: .media, brandColorHex: "FF0000", iconKey: "play.rectangle.fill", defaultProvider: nil),
        .init(id: "1password", name: "1Password", amount: 35.88, currencyCode: "USD", cycle: .yearly, category: .productivity, brandColorHex: "0EA5E9", iconKey: "key.fill", defaultProvider: nil),
        .init(id: "apple-one", name: "Apple One", amount: 19.95, currencyCode: "USD", cycle: .monthly, category: .cloud, brandColorHex: "374151", iconKey: "apple.logo", defaultProvider: nil),
        .init(id: "notion", name: "Notion", amount: 10, currencyCode: "USD", cycle: .monthly, category: .productivity, brandColorHex: "262421", iconKey: "doc.text.fill", defaultProvider: nil)
    ]
}

public struct SubscriptionIconChoice: Identifiable, Sendable {
    public var id: String { symbol }
    public var symbol: String
    public var label: String

    public static let library: [SubscriptionIconChoice] = [
        .init(symbol: "sparkles", label: "AI"),
        .init(symbol: "bubble.left.and.bubble.right.fill", label: "对话"),
        .init(symbol: "terminal.fill", label: "终端"),
        .init(symbol: "brain.head.profile", label: "模型"),
        .init(symbol: "bolt.circle.fill", label: "算力"),
        .init(symbol: "chevron.left.forwardslash.chevron.right", label: "代码"),
        .init(symbol: "icloud.fill", label: "云盘"),
        .init(symbol: "server.rack", label: "服务器"),
        .init(symbol: "key.fill", label: "密码"),
        .init(symbol: "music.note", label: "音乐"),
        .init(symbol: "play.tv.fill", label: "影视"),
        .init(symbol: "play.rectangle.fill", label: "视频"),
        .init(symbol: "doc.text.fill", label: "笔记"),
        .init(symbol: "creditcard.fill", label: "会员"),
        .init(symbol: "globe", label: "网络"),
        .init(symbol: "cart.fill", label: "购物")
    ]

    public static func inferredSymbol(for item: SubscriptionItem) -> String {
        if let k = item.iconKey, !k.isEmpty { return k }
        let lower = item.name.lowercased()
        if lower.contains("chatgpt") || lower.contains("codex") { return "bubble.left.and.bubble.right.fill" }
        if lower.contains("claude") { return "brain.head.profile" }
        if lower.contains("gemini") || lower.contains("antigravity") || lower.contains("google ai") { return "sparkles" }
        if lower.contains("opencode") { return "terminal.fill" }
        if lower.contains("grok") { return "bolt.circle.fill" }
        if lower.contains("cursor") || lower.contains("copilot") || lower.contains("github") { return "chevron.left.forwardslash.chevron.right" }
        if lower.contains("icloud") || lower.contains("google one") || lower.contains("dropbox") { return "icloud.fill" }
        if lower.contains("spotify") || lower.contains("apple music") { return "music.note" }
        if lower.contains("netflix") || lower.contains("disney") || lower.contains("tv") { return "play.tv.fill" }
        if lower.contains("youtube") || lower.contains("bilibili") || lower.contains("b站") { return "play.rectangle.fill" }
        if lower.contains("1password") || lower.contains("bitwarden") { return "key.fill" }
        if lower.contains("notion") { return "doc.text.fill" }
        switch item.category {
        case .ai: return "sparkles"
        case .cloud: return "icloud.fill"
        case .media: return "play.tv.fill"
        case .productivity: return "doc.text.fill"
        case .infra: return "server.rack"
        case .lifestyle: return "cart.fill"
        case .other: return "creditcard.fill"
        }
    }
}
