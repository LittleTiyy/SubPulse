import AppKit
import Foundation
import SubPulseCore
import UserNotifications

@MainActor
final class ReminderScheduler {
    static let shared = ReminderScheduler()
    private let idPrefix = "subpulse-renewal-"

    func requestAuthorizationIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        default:
            return false
        }
    }

    func authorizationStatusText() async -> String {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized: return "系统通知已开启"
        case .provisional: return "临时通知已开启"
        case .denied: return "系统通知被拒绝，请在「系统设置 → 通知 → SubPulse」中允许"
        case .notDetermined: return "尚未请求系统通知权限"
        @unknown default: return "未知通知状态"
        }
    }

    func sync(
        subscriptions: [SubscriptionItem],
        enabled: Bool,
        defaultDaysBefore: Int,
        hour: Int,
        minute: Int,
        displayCurrency: String,
        rates: ExchangeRateSnapshot
    ) async {
        let center = UNUserNotificationCenter.current()
        let existing = await center.pendingNotificationRequests()
        let oldIDs = existing.map(\.identifier).filter { $0.hasPrefix(idPrefix) }
        if !oldIDs.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: oldIDs)
        }
        guard enabled else { return }
        let granted = await requestAuthorizationIfNeeded()
        guard granted else { return }

        let calendar = Calendar.current
        let now = Date()
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "MM/dd"

        for item in subscriptions where !item.isPaused && item.cycle != .oneTime {
            let targetDate = item.isTrial ? (item.trialEndDate ?? item.upcomingBillingDate(reference: now)) : item.upcomingBillingDate(reference: now)
            let leadDays = max(0, item.reminderDaysBefore > 0 ? item.reminderDaysBefore : defaultDaysBefore)
            guard let fireDay = calendar.date(byAdding: .day, value: -leadDays, to: targetDate) else { continue }

            var comps = calendar.dateComponents([.year, .month, .day], from: fireDay)
            comps.hour = hour
            comps.minute = minute
            comps.second = 0

            guard let fireDate = calendar.date(from: comps) else { continue }
            // If reminder day is already passed today but renewal is still upcoming, skip past fire date
            if fireDate <= now { continue }

            let content = UNMutableNotificationContent()
            content.sound = .default
            content.title = item.isTrial ? "试用期即将结束 · \(item.name)" : "续费提醒 · \(item.name)"

            let displayAmt = ExchangeRateSnapshot.format(
                amount: item.convertedEffectiveAmount(in: displayCurrency, rates: rates),
                currencyCode: displayCurrency
            )
            let origAmt = ExchangeRateSnapshot.format(amount: item.effectiveAmount, currencyCode: item.effectiveCurrencyCode)
            let dateStr = dateFormatter.string(from: targetDate)
            let dayText = leadDays == 0 ? "今日" : "\(leadDays) 天后（\(dateStr)）"
            let priceLabel = item.isSharedSplit ? "实付" : "原价"
            var body = "将于\(dayText)扣费 \(displayAmt)（\(priceLabel) \(origAmt) \(item.effectiveCurrencyCode) / \(item.cycleBadge)）"
            if let ch = item.displayChannel {
                body += " · \(ch)"
            }
            content.body = body

            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let req = UNNotificationRequest(identifier: idPrefix + item.id.uuidString, content: content, trigger: trigger)
            try? await center.add(req)
        }
    }

    func sendTestNotification() async -> String {
        let granted = await requestAuthorizationIfNeeded()
        guard granted else {
            return "未获得通知权限，请在系统设置 → 通知 → SubPulse 中开启"
        }
        let content = UNMutableNotificationContent()
        content.title = "SubPulse 续费提醒测试"
        content.body = "通知通道正常！订阅即将扣费前将按设定时间自动提醒你。"
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let req = UNNotificationRequest(identifier: "subpulse-test-\(UUID().uuidString)", content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(req)
            return "已发送测试通知，请留意屏幕右上角"
        } catch {
            return "测试通知发送失败：\(error.localizedDescription)"
        }
    }

    func openSystemNotificationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
