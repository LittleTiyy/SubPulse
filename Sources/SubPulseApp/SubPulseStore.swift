import AppKit
import Foundation
import ServiceManagement
import SubPulseCore
import UniformTypeIdentifiers

@MainActor
final class SubPulseStore: ObservableObject {
    @Published var subscriptions: [SubscriptionItem] = []
    @Published var displayCurrency: String = "CNY" {
        didSet {
            guard oldValue != displayCurrency else { return }
            persist()
        }
    }
    @Published var exchangeRates: ExchangeRateSnapshot
    @Published var isRefreshingRates = false
    @Published var privacyMode: Bool = UserDefaults.standard.bool(forKey: "subpulse.privacyMode") {
        didSet { UserDefaults.standard.set(privacyMode, forKey: "subpulse.privacyMode") }
    }
    @Published var showAmountInMenuBar: Bool = UserDefaults.standard.bool(forKey: "subpulse.showAmountInMenuBar") {
        didSet { UserDefaults.standard.set(showAmountInMenuBar, forKey: "subpulse.showAmountInMenuBar") }
    }
    @Published var remindersEnabled: Bool = (UserDefaults.standard.object(forKey: "subpulse.remindersEnabled") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(remindersEnabled, forKey: "subpulse.remindersEnabled"); scheduleReminderSync() }
    }
    @Published var defaultReminderDays: Int = (UserDefaults.standard.object(forKey: "subpulse.defaultReminderDays") as? Int) ?? 3 {
        didSet { UserDefaults.standard.set(defaultReminderDays, forKey: "subpulse.defaultReminderDays"); scheduleReminderSync() }
    }
    @Published var reminderHour: Int = (UserDefaults.standard.object(forKey: "subpulse.reminderHour") as? Int) ?? 10 {
        didSet { UserDefaults.standard.set(reminderHour, forKey: "subpulse.reminderHour"); scheduleReminderSync() }
    }
    @Published var reminderStatusText: String = ""
    @Published var launchAtLogin: Bool = false
    @Published var manualOverrides: [String: Double] = [:]
    @Published var statusMessage: String?

    // UI State
    @Published var selectedTab = 0          // 0 = 订阅列表, 1 = 账单分析
    @Published var showSettings = false
    @Published var searchText = ""
    @Published var categoryFilter = "全部"
    @Published var channelFilter = "全部"
    @Published var analyticsPeriodMode = 0  // 0 = 月账单, 1 = 年账单
    @Published var breakdownDimension = 0   // 0 = 分类, 1 = 渠道, 2 = 周期, 3 = 币种
    @Published var showEditor = false
    @Published var editorModel = SubscriptionEditorModel()

    private let fileURL: URL

    init(fileURL: URL = SubscriptionStorage.defaultFileURL) {
        self.fileURL = fileURL
        let doc = SubscriptionStorage.load(from: fileURL)
        self.subscriptions = doc.subscriptions
        self.displayCurrency = doc.displayCurrency
        self.manualOverrides = doc.manualExchangeRates
        var cached = ExchangeRateService.loadCached()
        cached.manualOverrides = doc.manualExchangeRates
        self.exchangeRates = cached
        self.launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func refreshRatesIfStale(force: Bool = false) async {
        let age = Date().timeIntervalSince(exchangeRates.updatedAt)
        if !force && age < 86_400 && exchangeRates.source != "内置默认汇率" { return }
        isRefreshingRates = true
        defer { isRefreshingRates = false }
        exchangeRates = await ExchangeRateService.fetchLatest(existingOverrides: manualOverrides)
    }

    func analytics(now: Date = Date()) -> SubscriptionAnalyticsReport {
        SubscriptionAnalyticsReport.build(
            items: subscriptions,
            displayCurrency: displayCurrency,
            rates: exchangeRates,
            now: now
        )
    }

    func openNewEditor() {
        editorModel.reset(defaultCurrency: displayCurrency)
        showEditor = true
    }

    func openEditEditor(_ item: SubscriptionItem) {
        editorModel.load(item)
        showEditor = true
    }

    func saveEditor() {
        let item = editorModel.buildItem()
        if editorModel.isEditing { update(item) } else { add(item) }
        showEditor = false
    }

    func add(_ item: SubscriptionItem) {
        var copy = item; copy.createdAt = Date(); copy.updatedAt = Date()
        subscriptions.append(copy); persist()
    }

    func update(_ item: SubscriptionItem) {
        guard let idx = subscriptions.firstIndex(where: { $0.id == item.id }) else { add(item); return }
        var copy = item; copy.updatedAt = Date()
        subscriptions[idx] = copy; persist()
    }

    func delete(_ id: UUID) { subscriptions.removeAll { $0.id == id }; persist() }

    func togglePaused(_ id: UUID) {
        guard let idx = subscriptions.firstIndex(where: { $0.id == id }) else { return }
        subscriptions[idx].isPaused.toggle()
        subscriptions[idx].updatedAt = Date()
        persist()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            launchAtLogin = enabled
        } catch {
            statusMessage = "无法更改开机启动：\(error.localizedDescription)"
        }
    }

    func formatDisplay(_ amount: Double) -> String {
        ExchangeRateSnapshot.format(amount: amount, currencyCode: displayCurrency, masked: privacyMode)
    }

    func formatOriginal(_ amount: Double, currencyCode: String) -> String {
        ExchangeRateSnapshot.format(amount: amount, currencyCode: currencyCode, masked: privacyMode)
    }

    func maskText(_ text: String) -> String {
        guard privacyMode else { return text }
        let parts = text.split(separator: "@", maxSplits: 1)
        if parts.count == 2 {
            return String(parts[0].prefix(2)) + "***@" + parts[1]
        }
        return String(text.prefix(2)) + "****"
    }

    func revealConfigInFinder() {
        persist()
        NSWorkspace.shared.activateFileViewerSelecting([fileURL])
    }

    func exportJSONToPanel() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "SubPulse-subscriptions.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try SubscriptionStorage.exportJSON(currentDocument()).write(to: url, options: .atomic)
            statusMessage = "已导出到 \(url.lastPathComponent)"
        } catch { statusMessage = "导出失败：\(error.localizedDescription)" }
    }

    func importJSONFromPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let doc = try SubscriptionStorage.importJSON(try Data(contentsOf: url))
            subscriptions = doc.subscriptions
            displayCurrency = doc.displayCurrency
            manualOverrides = doc.manualExchangeRates
            exchangeRates.manualOverrides = manualOverrides
            persist()
            statusMessage = "已导入 \(doc.subscriptions.count) 条订阅"
        } catch { statusMessage = "导入失败：\(error.localizedDescription)" }
    }

    private func currentDocument() -> SubPulseConfigDocument {
        SubPulseConfigDocument(
            version: 1,
            displayCurrency: displayCurrency,
            manualExchangeRates: manualOverrides,
            subscriptions: subscriptions,
            accountTags: [:]
        )
    }

    func scheduleReminderSync() {
        Task {
            await ReminderScheduler.shared.sync(
                subscriptions: subscriptions,
                enabled: remindersEnabled,
                defaultDaysBefore: defaultReminderDays,
                hour: reminderHour,
                minute: 0,
                displayCurrency: displayCurrency,
                rates: exchangeRates
            )
            reminderStatusText = await ReminderScheduler.shared.authorizationStatusText()
        }
    }

    func sendTestReminder() {
        Task {
            reminderStatusText = await ReminderScheduler.shared.sendTestNotification()
        }
    }

    private func persist() {
        try? SubscriptionStorage.save(currentDocument(), to: fileURL)
        scheduleReminderSync()
    }
}

@MainActor
final class SubscriptionEditorModel: ObservableObject {
    @Published var editingID: UUID?
    @Published var createdAt: Date = Date()
    @Published var isPaused = false

    @Published var name = ""
    @Published var amountText = ""
    @Published var currencyCode = "USD"
    @Published var customCurrency = ""
    @Published var cycle: BillingCycleKind = .monthly
    @Published var customDaysText = "30"
    @Published var dateInputMode = 0 // 0 = 按订阅开始日, 1 = 按下次扣费日
    @Published var startDate = Date()
    @Published var nextBillingDate = Date()
    @Published var iconKey = ""
    @Published var category: SubscriptionCategory = .ai

    @Published var showOptional = false
    @Published var autoRenew = true
    @Published var isTrial = false
    @Published var reminderDaysBefore = 3
    @Published var channel: SubscriptionChannel? = nil
    @Published var customChannelName = ""
    @Published var loginMethod: SubscriptionLoginMethod? = nil
    @Published var loginAccount = ""
    @Published var paymentMethod = ""
    @Published var splitCount = 1
    @Published var manageURL = ""
    @Published var note = ""
    @Published var brandColorHex = ""

    var isEditing: Bool { editingID != nil }
    var useCustomCurrency: Bool { currencyCode == "__CUSTOM__" }

    var isValid: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let amt = Double(amountText.trimmingCharacters(in: .whitespacesAndNewlines)), amt >= 0 else { return false }
        if useCustomCurrency { return !customCurrency.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return true
    }

    var resolvedNextBillingDate: Date {
        if dateInputMode == 0 {
            let customDays = cycle == .customDays ? max(1, Int(customDaysText) ?? 30) : nil
            return SubscriptionItem.nextBillingDate(fromStart: startDate, cycle: cycle, customDays: customDays)
        }
        return nextBillingDate
    }

    func reset(defaultCurrency: String) {
        editingID = nil; createdAt = Date(); isPaused = false
        name = ""; amountText = ""
        currencyCode = CurrencyOption.common.contains(where: { $0.code == defaultCurrency }) ? defaultCurrency : "USD"
        customCurrency = ""; cycle = .monthly; customDaysText = "30"
        dateInputMode = 0; startDate = Date(); nextBillingDate = Date(); iconKey = ""; category = .ai
        showOptional = false; autoRenew = true; isTrial = false; reminderDaysBefore = 3
        channel = nil; customChannelName = ""; loginMethod = nil; loginAccount = ""
        paymentMethod = ""; splitCount = 1; manageURL = ""; note = ""; brandColorHex = ""
    }

    func load(_ item: SubscriptionItem) {
        editingID = item.id; createdAt = item.createdAt; isPaused = item.isPaused
        name = item.name; amountText = String(item.amount)
        if CurrencyOption.common.contains(where: { $0.code == item.currencyCode }) {
            currencyCode = item.currencyCode; customCurrency = ""
        } else {
            currencyCode = "__CUSTOM__"; customCurrency = item.currencyCode
        }
        cycle = item.cycle; customDaysText = String(item.customCycleDays ?? 30)
        if let sd = item.startDate { dateInputMode = 0; startDate = sd }
        else { dateInputMode = 1; startDate = item.nextBillingDate }
        nextBillingDate = item.nextBillingDate
        iconKey = item.iconKey ?? SubscriptionIconChoice.inferredSymbol(for: item)
        category = item.category
        autoRenew = item.autoRenew; isTrial = item.isTrial; reminderDaysBefore = item.reminderDaysBefore
        channel = item.channel; customChannelName = item.customChannelName ?? ""
        loginMethod = item.loginMethod; loginAccount = item.loginAccount ?? ""
        paymentMethod = item.paymentMethod ?? ""; splitCount = item.splitCount
        manageURL = item.manageURL ?? ""; note = item.note ?? ""
        brandColorHex = item.brandColorHex ?? ""
        showOptional = item.channel != nil || item.loginMethod != nil || item.trimmedNote != nil
    }

    func applyPreset(_ preset: SubscriptionPreset) {
        name = preset.name; amountText = String(preset.amount)
        currencyCode = preset.currencyCode; customCurrency = ""
        cycle = preset.cycle; category = preset.category
        brandColorHex = preset.brandColorHex; iconKey = preset.iconKey
    }

    func buildItem() -> SubscriptionItem {
        let finalCurrency = useCustomCurrency
            ? customCurrency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            : currencyCode
        let amt = Double(amountText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        let customDays = cycle == .customDays ? max(1, Int(customDaysText) ?? 30) : nil

        return SubscriptionItem(
            id: editingID ?? UUID(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            amount: amt,
            currencyCode: finalCurrency,
            cycle: cycle,
            customCycleDays: customDays,
            startDate: dateInputMode == 0 ? startDate : nil,
            nextBillingDate: resolvedNextBillingDate,
            iconKey: iconKey.isEmpty ? nil : iconKey,
            category: category,
            autoRenew: autoRenew,
            isTrial: isTrial,
            reminderDaysBefore: reminderDaysBefore,
            channel: channel,
            customChannelName: channel == .other ? customChannelName : nil,
            loginMethod: loginMethod,
            loginAccount: loginAccount.isEmpty ? nil : loginAccount,
            paymentMethod: paymentMethod.isEmpty ? nil : paymentMethod,
            splitCount: splitCount,
            manageURL: manageURL.isEmpty ? nil : manageURL,
            note: note.isEmpty ? nil : note,
            brandColorHex: brandColorHex.isEmpty ? nil : brandColorHex,
            aiLink: nil,
            isPaused: isPaused,
            createdAt: createdAt,
            updatedAt: Date()
        )
    }
}
