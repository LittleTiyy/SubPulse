import AppKit
import SwiftUI

/// Takram Japanese Speculative Warm Tool Design System (Direction C).
/// Warm rice-paper canvas (#F4F1EA), soft ceramic-white cards (#FDFCF9),
/// sage green (#4E7A65) & terracotta (#C86D51) natural accents, warm charcoal ink (#262421).
enum SPTheme {
    // Surfaces
    static let bg = Color(hex: "F4F1EA")
    static let surface = Color(hex: "FDFCF9")
    static let card = Color(hex: "FDFCF9")
    static let cardMuted = Color(hex: "EFECE4")
    static let pillBg = Color(hex: "E9E4D9")
    static let popoverBg = Color(hex: "F6F3EC")

    // Borders & Shadows
    static let border = Color(hex: "E5DFD3")
    static let borderStrong = Color(hex: "D8D0C1")
    static let accentBorder = Color(hex: "4E7A65").opacity(0.45)
    static let cardShadow = Color(hex: "262421").opacity(0.055)

    // Typography
    static let text = Color(hex: "262421")
    static let secondary = Color(hex: "6E685F")
    static let muted = Color(hex: "938B80")

    // Natural Accents (Takram palette)
    static let sage = Color(hex: "4E7A65")
    static let sageDeep = Color(hex: "3A6351")
    static let sageTint = Color(hex: "E7F0EB")

    static let terra = Color(hex: "C86D51")
    static let terraDeep = Color(hex: "B4563A")
    static let terraTint = Color(hex: "F7EAE4")

    static let ochre = Color(hex: "B8873D")
    static let ochreTint = Color(hex: "F6EFE0")

    static let slate = Color(hex: "546A7B")
    static let slateTint = Color(hex: "E8EEF2")

    static let crimson = Color(hex: "B84A4A")

    static func quotaColor(percent: Double?, stale: Bool = false) -> Color {
        guard let p = percent, !stale else { return muted }
        if p >= 60 { return sage }
        if p >= 25 { return ochre }
        return terra
    }

    static func planTint(for provider: String) -> (bg: Color, fg: Color) {
        switch provider {
        case "opencode-go": (slateTint, slate)
        case "local-codex", "codex": (sageTint, sageDeep)
        case "local-grok", "xai", "local-grok-bot": (ochreTint, ochre)
        default: (sageTint, sageDeep)
        }
    }
}

struct SPBar: View {
    let percent: Double
    let color: Color
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(SPTheme.cardMuted)
                Capsule()
                    .fill(color)
                    .frame(width: max(0, geo.size.width * min(1, max(0, percent / 100.0))))
            }
        }
        .frame(height: height)
    }
}

struct SPPlanBadge: View {
    let text: String
    let provider: String

    var body: some View {
        let tint = SPTheme.planTint(for: provider)
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .tracking(0.3)
            .foregroundStyle(tint.fg)
            .padding(.horizontal, 7)
            .padding(.vertical, 2.5)
            .background(tint.bg, in: Capsule())
    }
}

struct SPTag: View {
    let text: String
    var fg: Color = SPTheme.secondary
    var bg: Color = SPTheme.cardMuted

    var body: some View {
        Text(text)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(fg)
            .padding(.horizontal, 8)
            .padding(.vertical, 2.5)
            .background(bg, in: Capsule())
            .lineLimit(1)
    }
}

struct SPChipButton: View {
    let title: String
    let active: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                .foregroundStyle(active ? SPTheme.surface : SPTheme.secondary)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(active ? SPTheme.sage : SPTheme.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(active ? SPTheme.sage : SPTheme.border))
        }
        .buttonStyle(.plain)
    }
}

struct SPSegmentedControl: View {
    @Binding var selection: Int
    let titles: [String]
    var horizontalPadding: CGFloat = 14

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(titles.enumerated()), id: \.offset) { idx, title in
                Button { selection = idx } label: {
                    Text(title)
                        .font(.system(size: 12, weight: selection == idx ? .semibold : .medium))
                        .lineLimit(1)
                        .foregroundStyle(selection == idx ? SPTheme.text : SPTheme.secondary)
                        .padding(.horizontal, horizontalPadding)
                        .frame(height: 28)
                        .background(selection == idx ? SPTheme.surface : .clear, in: RoundedRectangle(cornerRadius: 8))
                        .shadow(color: selection == idx ? SPTheme.cardShadow : .clear, radius: 3, y: 1)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(SPTheme.pillBg, in: RoundedRectangle(cornerRadius: 10))
    }
}

struct SPWarmIconButton: View {
    let systemName: String
    var title: String? = nil
    var active: Bool = false
    let helpText: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemName).font(.system(size: 12, weight: .medium))
                if let title {
                    Text(title).font(.system(size: 11.5, weight: .medium)).lineLimit(1)
                }
            }
            .fixedSize()
            .foregroundStyle(active ? SPTheme.sageDeep : SPTheme.text)
            .padding(.horizontal, title == nil ? 9 : 11)
            .frame(height: 29)
            .background(active ? SPTheme.sageTint : SPTheme.surface, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(active ? SPTheme.accentBorder : SPTheme.border))
            .shadow(color: SPTheme.cardShadow, radius: 2, y: 1)
        }
        .buttonStyle(.plain)
        .help(helpText)
    }
}

struct SPPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(SPTheme.surface)
            .padding(.horizontal, 13)
            .frame(height: 29)
            .background(
                SPTheme.sage.opacity(enabled ? (configuration.isPressed ? 0.82 : 1) : 0.4),
                in: RoundedRectangle(cornerRadius: 9)
            )
            .shadow(color: SPTheme.cardShadow, radius: 2, y: 1)
    }
}

struct SPCardModifier: ViewModifier {
    var highlighted: Bool = false
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(SPTheme.surface, in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(highlighted ? SPTheme.accentBorder : SPTheme.border, lineWidth: highlighted ? 1.3 : 1)
            )
            .shadow(color: SPTheme.cardShadow, radius: 6, y: 2)
    }
}

extension View {
    func spCard(highlighted: Bool = false, padding: CGFloat = 16) -> some View {
        modifier(SPCardModifier(highlighted: highlighted, padding: padding))
    }
}
