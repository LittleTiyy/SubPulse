import Foundation
import Testing
@testable import SubPulseCore

@Suite("SubscriptionModels")
struct SubscriptionModelsTests {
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

    // MARK: - BillingCycleKind

    @Test func billingCycleMonthlyMultipliers() {
        #expect(approxEqual(BillingCycleKind.monthly.monthlyMultiplier(customDays: nil), 1.0))
        #expect(approxEqual(BillingCycleKind.yearly.monthlyMultiplier(customDays: nil), 1.0 / 12.0))
        #expect(approxEqual(BillingCycleKind.quarterly.monthlyMultiplier(customDays: nil), 1.0 / 3.0))
        #expect(approxEqual(BillingCycleKind.semiannual.monthlyMultiplier(customDays: nil), 1.0 / 6.0))
        #expect(approxEqual(BillingCycleKind.weekly.monthlyMultiplier(customDays: nil), 52.0 / 12.0))
        #expect(approxEqual(BillingCycleKind.biweekly.monthlyMultiplier(customDays: nil), 26.0 / 12.0))
        #expect(approxEqual(BillingCycleKind.daily.monthlyMultiplier(customDays: nil), 30.4375))
        #expect(approxEqual(BillingCycleKind.customDays.monthlyMultiplier(customDays: 15), 30.4375 / 15.0))
        #expect(approxEqual(BillingCycleKind.customDays.monthlyMultiplier(customDays: 0), 30.4375))
        #expect(approxEqual(BillingCycleKind.customDays.monthlyMultiplier(customDays: nil), 30.4375 / 30.0))
        #expect(approxEqual(BillingCycleKind.oneTime.monthlyMultiplier(customDays: nil), 0.0))
    }

    @Test func billingCycleBadgeText() {
        #expect(BillingCycleKind.monthly.badgeText(customDays: nil) == "月付")
        #expect(BillingCycleKind.customDays.badgeText(customDays: 45) == "每45天")
        #expect(BillingCycleKind.customDays.badgeText(customDays: 0) == "自定义天数")
        #expect(BillingCycleKind.customDays.badgeText(customDays: nil) == "自定义天数")
    }

    @Test func billingCycleNextDate() {
        let base = makeDate(2026, 1, 15)
        #expect(BillingCycleKind.monthly.nextDate(after: base, customDays: nil, calendar: utcCalendar) == makeDate(2026, 2, 15))
        #expect(BillingCycleKind.yearly.nextDate(after: base, customDays: nil, calendar: utcCalendar) == makeDate(2027, 1, 15))
        #expect(BillingCycleKind.quarterly.nextDate(after: base, customDays: nil, calendar: utcCalendar) == makeDate(2026, 4, 15))
        #expect(BillingCycleKind.semiannual.nextDate(after: base, customDays: nil, calendar: utcCalendar) == makeDate(2026, 7, 15))
        #expect(BillingCycleKind.weekly.nextDate(after: base, customDays: nil, calendar: utcCalendar) == makeDate(2026, 1, 22))
        #expect(BillingCycleKind.biweekly.nextDate(after: base, customDays: nil, calendar: utcCalendar) == makeDate(2026, 1, 29))
        #expect(BillingCycleKind.daily.nextDate(after: base, customDays: nil, calendar: utcCalendar) == makeDate(2026, 1, 16))
        #expect(BillingCycleKind.customDays.nextDate(after: base, customDays: 10, calendar: utcCalendar) == makeDate(2026, 1, 25))
        #expect(BillingCycleKind.customDays.nextDate(after: base, customDays: -5, calendar: utcCalendar) == makeDate(2026, 1, 16))
        #expect(BillingCycleKind.oneTime.nextDate(after: base, customDays: nil, calendar: utcCalendar) == nil)
    }

    // MARK: - Date Calculations

    @Test func nextBillingDateFromStart() {
        let today = makeDate(2026, 6, 15)

        // Start in future stays at start
        let futureStart = makeDate(2026, 7, 1)
        #expect(
            SubscriptionItem.nextBillingDate(fromStart: futureStart, cycle: .monthly, customDays: nil, reference: today, calendar: utcCalendar)
            == makeDate(2026, 7, 1)
        )

        // Start == today advances one cycle (strictly > today)
        #expect(
            SubscriptionItem.nextBillingDate(fromStart: today, cycle: .monthly, customDays: nil, reference: today, calendar: utcCalendar)
            == makeDate(2026, 7, 15)
        )

        // Start in past fast-forwards to strictly > today
        let pastStart = makeDate(2026, 3, 10)
        #expect(
            SubscriptionItem.nextBillingDate(fromStart: pastStart, cycle: .monthly, customDays: nil, reference: today, calendar: utcCalendar)
            == makeDate(2026, 7, 10)
        )

        // One-time keeps start date
        #expect(
            SubscriptionItem.nextBillingDate(fromStart: pastStart, cycle: .oneTime, customDays: nil, reference: today, calendar: utcCalendar)
            == pastStart
        )
    }

    @Test func upcomingBillingDateAndDaysUntilRenewal() {
        let today = makeDate(2026, 6, 15)

        // autoRenew on, billing date in past -> fast-forwards >= today
        let autoPast = SubscriptionItem(name: "A", amount: 10, cycle: .monthly, nextBillingDate: makeDate(2026, 4, 20), autoRenew: true)
        #expect(autoPast.upcomingBillingDate(reference: today, calendar: utcCalendar) == makeDate(2026, 6, 20))
        #expect(autoPast.daysUntilRenewal(reference: today, calendar: utcCalendar) == 5)

        // autoRenew on, billing date == today -> stays on today (0 days)
        let autoToday = SubscriptionItem(name: "B", amount: 10, cycle: .monthly, nextBillingDate: today, autoRenew: true)
        #expect(autoToday.upcomingBillingDate(reference: today, calendar: utcCalendar) == today)
        #expect(autoToday.daysUntilRenewal(reference: today, calendar: utcCalendar) == 0)

        // autoRenew off, billing date in past -> stays in past (negative days)
        let manualPast = SubscriptionItem(name: "C", amount: 10, cycle: .monthly, nextBillingDate: makeDate(2026, 6, 10), autoRenew: false)
        #expect(manualPast.upcomingBillingDate(reference: today, calendar: utcCalendar) == makeDate(2026, 6, 10))
        #expect(manualPast.daysUntilRenewal(reference: today, calendar: utcCalendar) == -5)

        // One-time stays at original date even with autoRenew == true
        let oneTime = SubscriptionItem(name: "D", amount: 50, cycle: .oneTime, nextBillingDate: makeDate(2026, 6, 12), autoRenew: true)
        #expect(oneTime.upcomingBillingDate(reference: today, calendar: utcCalendar) == makeDate(2026, 6, 12))
    }

    @Test func billingOccurrences() {
        let start = makeDate(2026, 1, 1)
        let end = makeDate(2026, 4, 1)

        // Normal recurring monthly
        let monthly = SubscriptionItem(name: "M", amount: 10, cycle: .monthly, nextBillingDate: makeDate(2025, 11, 15), autoRenew: true)
        #expect(
            monthly.billingOccurrences(from: start, to: end, calendar: utcCalendar)
            == [makeDate(2026, 1, 15), makeDate(2026, 2, 15), makeDate(2026, 3, 15)]
        )

        // Paused item produces no occurrences
        let paused = SubscriptionItem(name: "P", amount: 10, cycle: .monthly, nextBillingDate: makeDate(2026, 1, 15), isPaused: true)
        #expect(paused.billingOccurrences(from: start, to: end, calendar: utcCalendar).isEmpty)

        // One-time inside vs outside range
        let oneTimeIn = SubscriptionItem(name: "O1", amount: 99, cycle: .oneTime, nextBillingDate: makeDate(2026, 2, 1))
        #expect(oneTimeIn.billingOccurrences(from: start, to: end, calendar: utcCalendar) == [makeDate(2026, 2, 1)])
        let oneTimeOut = SubscriptionItem(name: "O2", amount: 99, cycle: .oneTime, nextBillingDate: makeDate(2026, 4, 1))
        #expect(oneTimeOut.billingOccurrences(from: start, to: end, calendar: utcCalendar).isEmpty)

        // autoRenew == false stops after first occurrence in range
        let noRenew = SubscriptionItem(name: "NR", amount: 10, cycle: .monthly, nextBillingDate: makeDate(2026, 1, 10), autoRenew: false)
        #expect(noRenew.billingOccurrences(from: start, to: end, calendar: utcCalendar) == [makeDate(2026, 1, 10)])
    }

    // MARK: - Split Modes & Legacy Compatibility

    @Test func splitModesAndCurrencies() {
        let noneItem = SubscriptionItem(name: "Solo", amount: 20, currencyCode: "usd", splitCount: 1, splitMode: SplitMode.none)
        #expect(noneItem.currencyCode == "USD")
        #expect(noneItem.resolvedSplitMode == .none)
        #expect(!noneItem.isSharedSplit)
        #expect(noneItem.effectiveCurrencyCode == "USD")
        #expect(approxEqual(noneItem.effectiveAmount, 20))

        let equalItem = SubscriptionItem(name: "Family", amount: 60, currencyCode: "USD", splitCount: 4, splitMode: .equal)
        #expect(equalItem.resolvedSplitMode == .equal)
        #expect(equalItem.isSharedSplit)
        #expect(equalItem.effectiveCurrencyCode == "USD")
        #expect(approxEqual(equalItem.effectiveAmount, 15))

        let customSameCurrency = SubscriptionItem(
            name: "CarpoolSame",
            amount: 20,
            currencyCode: "USD",
            splitCount: 3,
            splitMode: .custom,
            customSplitAmount: 8.5,
            customSplitCurrencyCode: "usd"
        )
        #expect(customSameCurrency.customSplitCurrencyCode == nil)
        #expect(customSameCurrency.effectiveCurrencyCode == "USD")
        #expect(approxEqual(customSameCurrency.effectiveAmount, 8.5))

        let customCrossCurrency = SubscriptionItem(
            name: "CarpoolCross",
            amount: 20,
            currencyCode: "USD",
            splitCount: 3,
            splitMode: .custom,
            customSplitAmount: 45,
            customSplitCurrencyCode: " cny "
        )
        #expect(customCrossCurrency.customSplitCurrencyCode == "CNY")
        #expect(customCrossCurrency.effectiveCurrencyCode == "CNY")
        #expect(approxEqual(customCrossCurrency.effectiveAmount, 45))

        // Custom mode without amount falls back to total amount (current behavior)
        let customMissing = SubscriptionItem(name: "CarpoolFallback", amount: 20, currencyCode: "USD", splitMode: .custom, customSplitAmount: nil)
        #expect(approxEqual(customMissing.effectiveAmount, 20))
    }

    @Test func splitInitSanitizationAndLegacyResolution() {
        let negativeCustom = SubscriptionItem(name: "Neg", amount: 20, splitMode: .custom, customSplitAmount: -5)
        #expect(negativeCustom.customSplitAmount == nil)
        #expect(approxEqual(negativeCustom.effectiveAmount, 20))

        let nanCustom = SubscriptionItem(name: "NaN", amount: 20, splitMode: .custom, customSplitAmount: .nan)
        #expect(nanCustom.customSplitAmount == nil)

        let infCustom = SubscriptionItem(name: "Inf", amount: 20, splitMode: .custom, customSplitAmount: .infinity)
        #expect(infCustom.customSplitAmount == nil)

        // splitMode == nil infers from customSplitAmount / splitCount
        let legacyNone = SubscriptionItem(name: "LegacyNone", amount: 20, splitCount: 1, splitMode: nil)
        #expect(legacyNone.resolvedSplitMode == .none)

        let legacyEqual = SubscriptionItem(name: "LegacyEqual", amount: 20, splitCount: 4, splitMode: nil)
        #expect(legacyEqual.resolvedSplitMode == .equal)
        #expect(approxEqual(legacyEqual.effectiveAmount, 5))

        let legacyCustom = SubscriptionItem(name: "LegacyCustom", amount: 20, splitCount: 1, splitMode: nil, customSplitAmount: 7)
        #expect(legacyCustom.resolvedSplitMode == .custom)
        #expect(approxEqual(legacyCustom.effectiveAmount, 7))

        // splitCount < 1 clamped to 1
        let zeroSplit = SubscriptionItem(name: "Zero", amount: 20, splitCount: 0, splitMode: .equal)
        #expect(zeroSplit.splitCount == 1)
        #expect(approxEqual(zeroSplit.effectiveAmount, 20))
    }

    // MARK: - Icon Inference

    @Test func inferredSymbol() {
        let explicit = SubscriptionItem(name: "ChatGPT Plus", amount: 20, iconKey: "star.fill", category: .ai)
        #expect(SubscriptionIconChoice.inferredSymbol(for: explicit) == "star.fill")

        let keyword = SubscriptionItem(name: "My Claude Pro", amount: 20, category: .other)
        #expect(SubscriptionIconChoice.inferredSymbol(for: keyword) == "brain.head.profile")

        let fallback = SubscriptionItem(name: "Custom VPS", amount: 5, category: .infra)
        #expect(SubscriptionIconChoice.inferredSymbol(for: fallback) == "server.rack")
    }
}
