import Foundation
import Testing
@testable import SubPulseCore

@Suite("ExchangeRateAndAnalytics")
struct ExchangeRateAndAnalyticsTests {
    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func makeDate(_ year: Int, _ month: Int, _ day: Int) -> Date {
        let components = DateComponents(year: year, month: month, day: day, hour: 0, minute: 0, second: 0)
        return utcCalendar.date(from: components)!
    }

    private func approxEqual(_ lhs: Double, _ rhs: Double, accuracy: Double = 1e-9) -> Bool {
        abs(lhs - rhs) <= accuracy
    }

    // MARK: - ExchangeRateSnapshot

    @Test func rateRelativeToUSDPriority() {
        let snapshot = ExchangeRateSnapshot(
            base: "USD",
            rates: ["USD": 9.9, "CNY": 7.1, "HKD": 7.8, "BAD": -1.0],
            manualOverrides: ["USD": 2.0, "CNY": 7.3, "HKD": 0.0]
        )

        // USD is always 1.0 regardless of overrides/rates
        #expect(approxEqual(snapshot.rateRelativeToUSD(for: "usd"), 1.0))
        // manualOverrides > rates when > 0
        #expect(approxEqual(snapshot.rateRelativeToUSD(for: "CNY"), 7.3))
        // Non-positive manual override is ignored; falls back to live rate
        #expect(approxEqual(snapshot.rateRelativeToUSD(for: "HKD"), 7.8))
        // Missing from live rates falls back to built-in fallbackRates
        #expect(approxEqual(snapshot.rateRelativeToUSD(for: "JPY"), ExchangeRateSnapshot.fallbackRates["JPY"]!))
        // Non-positive live rate and unknown code falls back to 1.0
        #expect(approxEqual(snapshot.rateRelativeToUSD(for: "BAD"), 1.0))
        #expect(approxEqual(snapshot.rateRelativeToUSD(for: "ZZZ"), 1.0))
    }

    @Test func currencyConversion() {
        let snapshot = ExchangeRateSnapshot(
            base: "USD",
            rates: ["USD": 1.0, "CNY": 7.0, "JPY": 140.0],
            manualOverrides: [:]
        )

        #expect(approxEqual(snapshot.convert(amount: 123.45, from: "usd", to: "USD"), 123.45))
        #expect(approxEqual(snapshot.convert(amount: 10, from: "USD", to: "CNY"), 70.0))
        #expect(approxEqual(snapshot.convert(amount: 70, from: "CNY", to: "USD"), 10.0))
        #expect(approxEqual(snapshot.convert(amount: 7, from: "CNY", to: "JPY"), 140.0))
    }

    @Test func currencyFormattingAndMask() {
        #expect(ExchangeRateSnapshot.format(amount: 99.5, currencyCode: "CNY", masked: true) == "****")

        let cny = ExchangeRateSnapshot.format(amount: 12.5, currencyCode: "CNY")
        #expect(cny.hasPrefix("¥"))
        #expect(cny.hasSuffix("12.50"))

        let jpy = ExchangeRateSnapshot.format(amount: 1500.7, currencyCode: "JPY")
        #expect(jpy.hasPrefix("¥"))
        #expect(!jpy.contains("."))
        #expect(jpy.contains("501"))

        let unknown = ExchangeRateSnapshot.format(amount: 5, currencyCode: "xyz")
        #expect(unknown.hasPrefix("XYZ "))
        #expect(unknown.hasSuffix("5.00"))
    }

    // MARK: - SubscriptionAnalyticsReport

    @Test func analyticsEmptyInputHasNoNaN() {
        let rates = ExchangeRateSnapshot(rates: ["USD": 1.0, "CNY": 7.0])
        let report = SubscriptionAnalyticsReport.build(
            items: [],
            displayCurrency: "CNY",
            rates: rates,
            now: makeDate(2026, 6, 15),
            calendar: utcCalendar
        )

        #expect(report.activeCount == 0)
        #expect(report.pausedCount == 0)
        #expect(approxEqual(report.monthlyEquivalentTotal, 0))
        #expect(approxEqual(report.yearlyEquivalentTotal, 0))
        #expect(approxEqual(report.aiShare, 0))
        #expect(!report.aiShare.isNaN)
        #expect(report.cashflow12Months.count == 12)
        #expect(report.upcoming7DaysItems.isEmpty)
        #expect(report.byCategory.isEmpty)
    }

    @Test func analyticsCalculationsBreakdownsAndCashflow() {
        let now = makeDate(2026, 6, 15)
        let rates = ExchangeRateSnapshot(rates: ["USD": 1.0, "CNY": 7.0], manualOverrides: [:])

        let items: [SubscriptionItem] = [
            // AI, monthly, USD 20 -> CNY 140/mo, renews in 2 days (2026-06-17)
            SubscriptionItem(
                name: "AI Monthly",
                amount: 20,
                currencyCode: "USD",
                cycle: .monthly,
                nextBillingDate: makeDate(2026, 6, 17),
                category: .ai,
                channel: .officialWeb
            ),
            // AI, cross-currency custom carpool: total USD 20, custom CNY 50/mo, renews in 5 days (2026-06-20)
            SubscriptionItem(
                name: "AI Carpool",
                amount: 20,
                currencyCode: "USD",
                cycle: .monthly,
                nextBillingDate: makeDate(2026, 6, 20),
                category: .ai,
                channel: .sharedGroup,
                splitCount: 2,
                splitMode: .custom,
                customSplitAmount: 50,
                customSplitCurrencyCode: "CNY"
            ),
            // Productivity, yearly, CNY 120/yr -> CNY 10/mo, renews in 1 month (2026-07-05) -> annual spike in July
            SubscriptionItem(
                name: "Yearly App",
                amount: 120,
                currencyCode: "CNY",
                cycle: .yearly,
                nextBillingDate: makeDate(2026, 7, 5),
                category: .productivity,
                channel: nil
            ),
            // Paused item should be excluded from totals, cashflow, and breakdowns
            SubscriptionItem(
                name: "Paused Item",
                amount: 999,
                currencyCode: "CNY",
                cycle: .monthly,
                nextBillingDate: makeDate(2026, 6, 16),
                category: .media,
                isPaused: true
            ),
        ]

        let report = SubscriptionAnalyticsReport.build(
            items: items,
            displayCurrency: "CNY",
            rates: rates,
            now: now,
            calendar: utcCalendar
        )

        #expect(report.activeCount == 3)
        #expect(report.pausedCount == 1)

        // Monthly equivalent: 140 + 50 + 10 = 200
        #expect(approxEqual(report.monthlyEquivalentTotal, 200))
        #expect(approxEqual(report.yearlyEquivalentTotal, 2400))
        #expect(approxEqual(report.aiMonthlyTotal, 190))
        #expect(approxEqual(report.aiShare, 190.0 / 200.0))

        // Upcoming 7 days: sorted ascending by days until renewal
        #expect(report.upcoming7DaysItems.map(\.name) == ["AI Monthly", "AI Carpool"])
        #expect(approxEqual(report.upcoming7DaysTotal, 190))

        // 12-month cashflow checks
        #expect(report.cashflow12Months.count == 12)
        #expect(report.cashflow12Months[0].id == "2026-6")
        #expect(approxEqual(report.cashflow12Months[0].amount, 190))
        #expect(report.cashflow12Months[0].itemCount == 2)
        #expect(!report.cashflow12Months[0].hasAnnualSpike)
        #expect(approxEqual(report.currentMonthCashflow, 190))
        #expect(report.currentMonthItemCount == 2)

        #expect(report.cashflow12Months[1].id == "2026-7")
        #expect(approxEqual(report.cashflow12Months[1].amount, 310))
        #expect(report.cashflow12Months[1].itemCount == 3)
        #expect(report.cashflow12Months[1].hasAnnualSpike)

        // 12 months total: 12 * (140 + 50) + 120 = 2400
        #expect(approxEqual(report.next12MonthsCashflowTotal, 2400))

        // byCurrency uses effectiveCurrencyCode: USD (140) vs CNY (50 + 10 = 60)
        #expect(report.byCurrency.map(\.id) == ["USD", "CNY"])
        #expect(approxEqual(report.byCurrency[0].amount, 140))
        #expect(approxEqual(report.byCurrency[1].amount, 60))

        // byChannel defaults nil channel to "未填写渠道"
        #expect(report.byChannel.contains { $0.title == "未填写渠道" && $0.count == 1 })
    }
}
