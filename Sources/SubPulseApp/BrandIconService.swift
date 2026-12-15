import AppKit
import Foundation
import SubPulseCore
import SwiftUI

/// Resolves real brand logos for subscriptions:
/// 1. Bundled local brand PNGs (offline instant for core AI tools)
/// 2. Disk-cached + auto-fetched HD favicons by inferred brand domain or item's manageURL
/// 3. Graceful fallback to built-in SF Symbol vector icon
@MainActor
final class BrandIconStore: ObservableObject {
    static let shared = BrandIconStore()

    @Published private(set) var loadedImages: [String: NSImage] = [:]
    private var inflight: Set<String> = []

    private var cacheDir: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/SubPulse/icon-cache")
    }

    private static let domainMap: [(keywords: [String], domain: String)] = [
        (["chatgpt", "openai", "codex"], "chatgpt.com"),
        (["claude", "anthropic"], "claude.ai"),
        (["antigravity", "gemini", "google ai"], "gemini.google.com"),
        (["opencode"], "opencode.ai"),
        (["grok", "xai", "supergrok"], "x.ai"),
        (["cursor"], "cursor.com"),
        (["github", "copilot"], "github.com"),
        (["windsurf", "codeium"], "codeium.com"),
        (["perplexity"], "perplexity.ai"),
        (["midjourney"], "midjourney.com"),
        (["deepseek"], "deepseek.com"),
        (["openrouter"], "openrouter.ai"),
        (["poe"], "poe.com"),
        (["replit"], "replit.com"),
        (["jetbrains"], "jetbrains.com"),
        (["icloud", "apple one", "apple music", "apple tv", "apple"], "icloud.com"),
        (["google one", "google photos", "google workspace"], "one.google.com"),
        (["dropbox"], "dropbox.com"),
        (["1password"], "1password.com"),
        (["bitwarden"], "bitwarden.com"),
        (["notion"], "notion.so"),
        (["figma"], "figma.com"),
        (["linear"], "linear.app"),
        (["raycast"], "raycast.com"),
        (["netflix"], "netflix.com"),
        (["spotify"], "spotify.com"),
        (["youtube"], "youtube.com"),
        (["disney"], "disneyplus.com"),
        (["hbo", "max"], "max.com"),
        (["amazon", "prime"], "amazon.com"),
        (["bilibili", "b站", "哔哩"], "bilibili.com"),
        (["网易云"], "music.163.com"),
        (["qq音乐", "qq 音乐"], "y.qq.com"),
        (["爱奇艺"], "iqiyi.com"),
        (["腾讯视频"], "v.qq.com"),
        (["百度网盘"], "pan.baidu.com"),
        (["阿里云"], "aliyun.com"),
        (["腾讯云"], "cloud.tencent.com"),
        (["cloudflare"], "cloudflare.com"),
        (["vercel"], "vercel.com"),
        (["adobe"], "adobe.com"),
        (["microsoft", "office", "365"], "microsoft.com"),
        (["setapp"], "setapp.com"),
        (["tailscale"], "tailscale.com"),
        (["slack"], "slack.com"),
        (["discord"], "discord.com"),
        (["x premium", "twitter"], "x.com"),
        (["telegram"], "telegram.org"),
        (["medium"], "medium.com"),
        (["substack"], "substack.com")
    ]

    func image(for item: SubscriptionItem) -> NSImage? {
        guard let domain = Self.resolveDomain(for: item) else {
            return bundledImage(for: item)
        }
        if let cached = loadedImages[domain] { return cached }

        // Check disk cache synchronously
        let diskURL = cacheFileURL(for: domain)
        if let diskImage = NSImage(contentsOf: diskURL) {
            loadedImages[domain] = diskImage
            return diskImage
        }

        // Trigger background fetch if not already in flight
        if !inflight.contains(domain) {
            inflight.insert(domain)
            Task { await fetchAndCache(domain: domain) }
        }

        return bundledImage(for: item)
    }

    static func resolveDomain(for item: SubscriptionItem) -> String? {
        // 1. Prefer explicit manageURL host if user provided one
        if let raw = item.manageURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !raw.isEmpty,
           let url = URL(string: raw.contains("://") ? raw : "https://" + raw),
           let host = url.host?.lowercased(), !host.isEmpty {
            return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        }
        // 2. Match known brand keywords
        let lower = item.name.lowercased()
        for entry in domainMap {
            if entry.keywords.contains(where: { lower.contains($0) }) {
                return entry.domain
            }
        }
        return nil
    }

    private func bundledImage(for item: SubscriptionItem) -> NSImage? {
        let lower = item.name.lowercased()
        let key: String?
        if lower.contains("antigravity") { key = "antigravity" }
        else if lower.contains("chatgpt") || lower.contains("codex") || lower.contains("openai") { key = "codex" }
        else if lower.contains("grok") || lower.contains("xai") { key = "xai" }
        else if lower.contains("claude") { key = "claude" }
        else { key = nil }

        guard let key else { return nil }
        if let cached = loadedImages["bundled:\(key)"] { return cached }

        let bundledURL = Bundle.main.resourceURL?.appendingPathComponent("Brands/\(key).png")
        let sourceURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/Brands/\(key).png")
        for url in [bundledURL, sourceURL].compactMap({ $0 }) {
            if let img = NSImage(contentsOf: url) {
                loadedImages["bundled:\(key)"] = img
                return img
            }
        }
        return nil
    }

    private func cacheFileURL(for domain: String) -> URL {
        let safe = domain.replacingOccurrences(of: "[^a-zA-Z0-9.-]", with: "_", options: .regularExpression)
        return cacheDir.appendingPathComponent(safe + ".png")
    }

    private func fetchAndCache(domain: String) async {
        defer { inflight.remove(domain) }
        let urls = [
            "https://www.google.com/s2/favicons?domain=\(domain)&sz=128",
            "https://icons.duckduckgo.com/ip3/\(domain).ico"
        ].compactMap { URL(string: $0) }

        for url in urls {
            var req = URLRequest(url: url, timeoutInterval: 8)
            req.setValue("SubPulse/2.0", forHTTPHeaderField: "User-Agent")
            guard let (data, resp) = try? await URLSession.shared.data(for: req),
                  let http = resp as? HTTPURLResponse, http.statusCode == 200,
                  data.count > 100,
                  let image = NSImage(data: data) else { continue }

            try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
            try? data.write(to: cacheFileURL(for: domain), options: .atomic)
            loadedImages[domain] = image
            return
        }
    }
}

struct SubscriptionBrandIconView: View {
    @ObservedObject private var iconStore = BrandIconStore.shared
    let item: SubscriptionItem
    var size: CGFloat = 36

    var body: some View {
        let corner = size * 0.28
        if let nsImage = iconStore.image(for: item) {
            ZStack {
                RoundedRectangle(cornerRadius: corner)
                    .fill(SPTheme.surface)
                    .overlay(RoundedRectangle(cornerRadius: corner).strokeBorder(SPTheme.border))
                Image(nsImage: nsImage)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: size * 0.68, height: size * 0.68)
                    .clipShape(RoundedRectangle(cornerRadius: corner * 0.55))
            }
            .frame(width: size, height: size)
            .opacity(item.isPaused ? 0.45 : 1.0)
        } else {
            let tint = item.brandColorHex.map { Color(hex: $0) }
                ?? (item.category == .ai ? SPTheme.sage : (item.category == .cloud ? SPTheme.slate : SPTheme.terra))
            RoundedRectangle(cornerRadius: corner)
                .fill(tint.opacity(item.isPaused ? 0.35 : 0.92))
                .frame(width: size, height: size)
                .overlay(
                    Image(systemName: SubscriptionIconChoice.inferredSymbol(for: item))
                        .font(.system(size: size * 0.44, weight: .semibold))
                        .foregroundStyle(SPTheme.surface)
                )
        }
    }
}
