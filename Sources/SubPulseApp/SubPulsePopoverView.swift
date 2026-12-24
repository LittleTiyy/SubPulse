import AppKit
import SubPulseCore
import SwiftUI

struct SubPulsePopoverView: View {
    @ObservedObject var store: SubPulseStore
    let onOpenDashboard: (Int) -> Void
    let onQuickAdd: () -> Void
    let onOpenSettings: () -> Void

    private var upcomingItems: [SubscriptionItem] {
        store.subscriptions
            .filter { !$0.isPaused }
            .sorted { $0.daysUntilRenewal(reference: store.currentDate) < $1.daysUntilRenewal(reference: store.currentDate) }
            .prefix(5)
            .map { $0 }
    }

    var body: some View {
        let report = store.analytics()

        VStack(spacing: 0) {
            // Top summary header
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    HStack(spacing: 7) {
                        if let appIcon = NSApp.applicationIconImage {
                            Image(nsImage: appIcon)
                                .resizable()
                                .interpolation(.high)
                                .frame(width: 24, height: 24)
                        }
                        Text("SubPulse")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundStyle(SPTheme.text)
                    }
                    Spacer()
                    SPWarmIconButton(
                        systemName: store.privacyMode ? "eye.slash" : "eye",
                        active: store.privacyMode,
                        helpText: "切换隐私模式"
                    ) { store.privacyMode.toggle() }
                }

                // Monthly spend hero card
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("月均折算支出").font(.system(size: 10.5)).foregroundStyle(SPTheme.secondary)
                            Text(store.formatDisplay(report.monthlyEquivalentTotal))
                                .font(.system(size: 22, weight: .bold).monospacedDigit())
                                .foregroundStyle(SPTheme.text)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("年化总计").font(.system(size: 10)).foregroundStyle(SPTheme.muted)
                            Text(store.formatDisplay(report.yearlyEquivalentTotal))
                                .font(.system(size: 13, weight: .semibold).monospacedDigit())
                                .foregroundStyle(SPTheme.secondary)
                        }
                    }

                    if !report.upcoming7DaysItems.isEmpty {
                        HStack(spacing: 5) {
                            Image(systemName: "bell.badge.fill").font(.system(size: 10))
                            Text("近 7 天有 \(report.upcoming7DaysItems.count) 笔扣费，共 \(store.formatDisplay(report.upcoming7DaysTotal))")
                                .font(.system(size: 10.5, weight: .medium))
                        }
                        .foregroundStyle(SPTheme.terraDeep)
                        .padding(.horizontal, 8).padding(.vertical, 5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(SPTheme.terraTint, in: RoundedRectangle(cornerRadius: 7))
                    }
                }
                .padding(12)
                .background(SPTheme.surface, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(SPTheme.border))
            }
            .padding(14)

            Rectangle().fill(SPTheme.border).frame(height: 1)

            // Upcoming renewals list
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("即将续费").font(.system(size: 11, weight: .semibold)).foregroundStyle(SPTheme.secondary)
                    Spacer()
                    Text("共 \(report.activeCount) 项生效").font(.system(size: 10.5)).foregroundStyle(SPTheme.muted)
                }

                if upcomingItems.isEmpty {
                    VStack(spacing: 6) {
                        Text("还没有订阅记录").font(.system(size: 12, weight: .medium)).foregroundStyle(SPTheme.secondary)
                        Text("点击下方「快速记一笔」添加你的第一个订阅").font(.system(size: 10.5)).foregroundStyle(SPTheme.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                } else {
                    VStack(spacing: 6) {
                        ForEach(upcomingItems) { item in
                            let days = item.daysUntilRenewal(reference: store.currentDate)
                            let monthly = item.monthlyEquivalent(in: store.displayCurrency, rates: store.exchangeRates)
                            HStack(spacing: 9) {
                                SubscriptionBrandIconView(item: item, size: 28)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.name)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(SPTheme.text)
                                        .lineLimit(1)
                                    Text("\(item.cycleBadge) · \(days == 0 ? "今日续费" : days < 0 ? "已过期" : "\(days)天后续费")")
                                        .font(.system(size: 10))
                                        .foregroundStyle(days <= 5 ? SPTheme.terraDeep : SPTheme.muted)
                                }
                                Spacer()
                                Text(store.formatDisplay(monthly))
                                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                                    .foregroundStyle(SPTheme.text)
                            }
                            .padding(.horizontal, 9).padding(.vertical, 7)
                            .background(SPTheme.surface, in: RoundedRectangle(cornerRadius: 9))
                            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(SPTheme.border))
                        }
                    }
                }

                // Action buttons
                HStack(spacing: 8) {
                    Button { onQuickAdd() } label: {
                        Label("快速记一笔", systemImage: "plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SPPrimaryButtonStyle())

                    Button { onOpenDashboard(0) } label: {
                        Text("完整看板")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(SPTheme.text)
                            .frame(maxWidth: .infinity)
                            .frame(height: 29)
                            .background(SPTheme.surface, in: RoundedRectangle(cornerRadius: 9))
                            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(SPTheme.border))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)
            }
            .padding(14)

            Rectangle().fill(SPTheme.border).frame(height: 1)

            // Bottom menu
            VStack(spacing: 2) {
                menuRow(icon: "chart.bar.xaxis", title: "月 / 年账单分析") { onOpenDashboard(1) }
                menuRow(icon: "gearshape", title: "设置") { onOpenSettings() }
                menuRow(icon: "power", title: "退出 SubPulse", destructive: true) {
                    NSApplication.shared.terminate(nil)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
        }
        .frame(width: 326)
        .background(SPTheme.popoverBg)
        .preferredColorScheme(.light)
    }

    private func menuRow(icon: String, title: String, destructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 12))
                    .foregroundStyle(destructive ? SPTheme.crimson : SPTheme.secondary)
                    .frame(width: 18)
                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(destructive ? SPTheme.crimson : SPTheme.text)
                Spacer()
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
