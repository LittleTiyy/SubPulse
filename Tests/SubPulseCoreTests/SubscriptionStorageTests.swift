import Foundation
import Testing
@testable import SubPulseCore

@Suite("SubscriptionStorage")
struct SubscriptionStorageTests {
    private func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SubPulseCoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test func saveAndLoadRoundTrip() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let fileURL = dir.appendingPathComponent("nested/subscriptions.json")
        let fixedDate = ISO8601DateFormatter().date(from: "2026-06-15T00:00:00Z")!
        let item = SubscriptionItem(
            name: "ChatGPT Plus",
            amount: 20,
            currencyCode: "USD",
            cycle: .monthly,
            nextBillingDate: fixedDate,
            category: .ai,
            channel: .sharedGroup,
            splitCount: 2,
            splitMode: .custom,
            customSplitAmount: 55,
            customSplitCurrencyCode: "CNY",
            note: "合租",
            createdAt: fixedDate,
            updatedAt: fixedDate
        )
        let original = SubPulseConfigDocument(
            version: 1,
            displayCurrency: "CNY",
            manualExchangeRates: ["USD": 1.0, "CNY": 7.2],
            subscriptions: [item],
            accountTags: ["main": "个人"]
        )

        try SubscriptionStorage.save(original, to: fileURL)
        let loaded = SubscriptionStorage.load(from: fileURL)
        #expect(loaded == original)
    }

    @Test func exportAndImportJSONRoundTrip() throws {
        let fixedDate = ISO8601DateFormatter().date(from: "2026-08-01T00:00:00Z")!
        let item = SubscriptionItem(
            name: "iCloud+",
            amount: 21,
            currencyCode: "CNY",
            cycle: .monthly,
            nextBillingDate: fixedDate,
            category: .cloud,
            createdAt: fixedDate,
            updatedAt: fixedDate
        )
        let original = SubPulseConfigDocument(
            version: 2,
            displayCurrency: "USD",
            manualExchangeRates: ["CNY": 7.15],
            subscriptions: [item],
            accountTags: ["icloud": "家庭"]
        )

        let data = try SubscriptionStorage.exportJSON(original)
        let imported = try SubscriptionStorage.importJSON(data)
        #expect(imported == original)
    }

    @Test func legacyJSONWithoutSplitFieldsDecodesSafely() throws {
        let legacyJSON = """
        {
          "version": 1,
          "displayCurrency": "CNY",
          "manualExchangeRates": {},
          "accountTags": {},
          "subscriptions": [
            {
              "id": "11111111-1111-1111-1111-111111111111",
              "name": "Solo Legacy",
              "amount": 20,
              "currencyCode": "USD",
              "cycle": "monthly",
              "nextBillingDate": "2026-06-15T00:00:00Z",
              "category": "ai",
              "autoRenew": true,
              "isTrial": false,
              "reminderDaysBefore": 3,
              "splitCount": 1,
              "isPaused": false,
              "createdAt": "2026-05-15T00:00:00Z",
              "updatedAt": "2026-05-15T00:00:00Z"
            },
            {
              "id": "22222222-2222-2222-2222-222222222222",
              "name": "Family Legacy",
              "amount": 80,
              "currencyCode": "USD",
              "cycle": "monthly",
              "nextBillingDate": "2026-06-20T00:00:00Z",
              "category": "media",
              "autoRenew": true,
              "isTrial": false,
              "reminderDaysBefore": 3,
              "splitCount": 4,
              "isPaused": false,
              "createdAt": "2026-05-20T00:00:00Z",
              "updatedAt": "2026-05-20T00:00:00Z"
            }
          ]
        }
        """

        let doc = try SubscriptionStorage.importJSON(Data(legacyJSON.utf8))
        #expect(doc.subscriptions.count == 2)

        let solo = doc.subscriptions[0]
        #expect(solo.splitMode == nil)
        #expect(solo.resolvedSplitMode == .none)
        #expect(abs(solo.effectiveAmount - 20) <= 1e-9)

        let family = doc.subscriptions[1]
        #expect(family.splitMode == nil)
        #expect(family.resolvedSplitMode == .equal)
        #expect(abs(family.effectiveAmount - 20) <= 1e-9)
    }

    // MARK: - 现状特征测试（锁住当前行为，不改变业务逻辑）

    @Test func currentBehaviorLoadMissingFileReturnsEmptyDocument() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let missingURL = dir.appendingPathComponent("does-not-exist.json")
        let doc = SubscriptionStorage.load(from: missingURL)
        #expect(doc == SubPulseConfigDocument())
    }

    @Test func currentBehaviorLoadCorruptJSONReturnsEmptyDocument() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let corruptURL = dir.appendingPathComponent("corrupt.json")
        try Data("{not valid json".utf8).write(to: corruptURL)

        // 现状：解码失败会静默返回空文档（风险点，后续改进时再按需调整）
        let doc = SubscriptionStorage.load(from: corruptURL)
        #expect(doc == SubPulseConfigDocument())
    }
}
