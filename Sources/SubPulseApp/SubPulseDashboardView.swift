import AppKit
import SubPulseCore
import SwiftUI

struct SubPulseDashboardView: View {
    @ObservedObject var store: SubPulseStore

    var body: some View {
        Group {
            if store.showSettings {
                SubPulseSettingsView(store: store)
            } else {
                mainContent
            }
        }
        .frame(minWidth: 780, idealWidth: 940, maxWidth: .infinity, minHeight: 560, idealHeight: 680, maxHeight: .infinity)
        .background(SPTheme.bg)
        .preferredColorScheme(.light)
        .sheet(isPresented: $store.showEditor) {
            SubscriptionEditorSheet(
                model: store.editorModel,
                displayCurrency: store.displayCurrency,
                exchangeRates: store.exchangeRates,
                onSave: { store.saveEditor() },
                onCancel: { store.showEditor = false }
            )
        }
    }

    private var mainContent: some View {
        let report = store.analytics()

        return VStack(spacing: 0) {
            // Single clean toolbar directly below standard macOS titlebar
            HStack(spacing: 12) {
                HStack(spacing: 9) {
                    if let appIcon = NSApp.applicationIconImage {
                        Image(nsImage: appIcon)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 28, height: 28)
                    }
                    Text("SubPulse").font(.system(size: 17, weight: .bold)).foregroundStyle(SPTheme.text)
                }

                Spacer()

                SPSegmentedControl(selection: $store.selectedTab, titles: ["订阅列表", "账单分析"])

                Spacer()

                HStack(spacing: 7) {
                    Menu {
                        ForEach(CurrencyOption.common.prefix(10)) { opt in
                            Button { store.displayCurrency = opt.code } label: {
                                Text("\(opt.code) · \(opt.name) (\(opt.symbol))")
                            }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text("\(store.displayCurrency) \(CurrencyOption.option(for: store.displayCurrency).symbol)")
                                .font(.system(size: 11.5, weight: .semibold)).lineLimit(1)
                            Image(systemName: "chevron.down").font(.system(size: 9))
                        }
                        .fixedSize()
                        .foregroundStyle(SPTheme.text)
                        .padding(.horizontal, 11).frame(height: 29)
                        .background(SPTheme.surface, in: RoundedRectangle(cornerRadius: 9))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(SPTheme.border))
                        .shadow(color: SPTheme.cardShadow, radius: 2, y: 1)
                    }
                    .menuStyle(.button)
                    .buttonStyle(.plain)
                    .fixedSize()
                    .help("切换 Display 展示货币")

                    SPWarmIconButton(
                        systemName: store.privacyMode ? "eye.slash" : "eye",
                        title: "隐私",
                        active: store.privacyMode,
                        helpText: "一键隐藏账号与金额"
                    ) { store.privacyMode.toggle() }

                    Button { store.openNewEditor() } label: {
                        Label("添加订阅", systemImage: "plus").lineLimit(1).fixedSize()
                    }
                    .buttonStyle(SPPrimaryButtonStyle())
                    .fixedSize()

                    SPWarmIconButton(systemName: "gearshape", helpText: "设置") {
                        store.showSettings = true
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .overlay(alignment: .bottom) { Rectangle().fill(SPTheme.border).frame(height: 1) }

            if store.selectedTab == 0 {
                SubscriptionListSection(store: store, report: report)
            } else {
                SubscriptionAnalyticsSection(store: store, fullReport: report)
            }
        }
    }
}

private struct SubscriptionListSection: View {
    @ObservedObject var store: SubPulseStore
    let report: SubscriptionAnalyticsReport

    private var availableChannels: [String] {
        var set = ["全部"]
        for item in store.subscriptions {
            if let ch = item.displayChannel, !set.contains(ch) { set.append(ch) }
        }
        return set
    }

    private var filteredItems: [SubscriptionItem] {
        let q = store.searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.subscriptions.filter { item in
            if store.categoryFilter != "全部", item.category.title != store.categoryFilter { return false }
            if store.channelFilter != "全部", item.displayChannel != store.channelFilter { return false }
            if !q.isEmpty {
                let hay = [item.name, item.trimmedNote ?? "", item.displayChannel ?? "", item.trimmedLoginAccount ?? ""].joined(separator: " ").lowercased()
                if !hay.contains(q) { return false }
            }
            return true
        }.sorted { lhs, rhs in
            if lhs.isPaused != rhs.isPaused { return !lhs.isPaused }
            return lhs.daysUntilRenewal(reference: store.currentDate) < rhs.daysUntilRenewal(reference: store.currentDate)
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                // 3 KPI Cards
                HStack(spacing: 12) {
                    kpiCard(
                        title: "月均折算总支出",
                        value: store.formatDisplay(report.monthlyEquivalentTotal),
                        sub: "\(report.activeCount) 项生效 · \(report.pausedCount) 项暂停",
                        subColor: SPTheme.sageDeep
                    )
                    kpiCard(
                        title: "全年预计总计",
                        value: store.formatDisplay(report.yearlyEquivalentTotal),
                        sub: "汇率：\(store.exchangeRates.source)",
                        subColor: SPTheme.muted
                    )
                    kpiCard(
                        title: "近 7 天即将扣费",
                        value: store.formatDisplay(report.upcoming7DaysTotal),
                        sub: report.upcoming7DaysItems.isEmpty ? "未来 7 天无扣款" : "\(report.upcoming7DaysItems.count) 笔即将续费",
                        valueColor: report.upcoming7DaysItems.isEmpty ? SPTheme.text : SPTheme.terraDeep,
                        subColor: SPTheme.secondary
                    )
                }

                // Filter & Search bar
                HStack(spacing: 10) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            SPChipButton(title: "全部", active: store.categoryFilter == "全部") { store.categoryFilter = "全部" }
                            ForEach(SubscriptionCategory.allCases) { cat in
                                SPChipButton(title: cat.title, active: store.categoryFilter == cat.title) {
                                    store.categoryFilter = cat.title
                                }
                            }
                        }
                    }

                    if availableChannels.count > 1 {
                        Picker("", selection: $store.channelFilter) {
                            ForEach(availableChannels, id: \.self) { ch in Text("渠道：\(ch)").tag(ch) }
                        }
                        .labelsHidden()
                        .frame(width: 135)
                    }

                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(SPTheme.muted)
                        TextField("搜索订阅 / 备注", text: $store.searchText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12))
                    }
                    .padding(.horizontal, 10).frame(width: 170, height: 28)
                    .background(SPTheme.surface, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(SPTheme.border))
                }

                if filteredItems.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "creditcard")
                            .font(.system(size: 30)).foregroundStyle(SPTheme.muted)
                        Text(store.subscriptions.isEmpty ? "还没有添加任何订阅" : "没有符合筛选条件的订阅")
                            .font(.system(size: 14, weight: .semibold)).foregroundStyle(SPTheme.text)
                        Text("支持自由添加任意订阅、按开始日或下次扣费日记录、多币种实时换算与月/年账单分析。")
                            .font(.system(size: 12)).foregroundStyle(SPTheme.secondary)
                        if store.subscriptions.isEmpty {
                            Button("添加第一条订阅") { store.openNewEditor() }
                                .buttonStyle(SPPrimaryButtonStyle())
                                .padding(.top, 4)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(40)
                    .spCard()
                } else {
                    VStack(spacing: 10) {
                        ForEach(filteredItems) { item in
                            subscriptionCard(item)
                        }
                    }
                }

                HStack {
                    Text("汇率源：\(store.exchangeRates.source) · 每日自动更新并缓存 24h")
                    Spacer()
                    Button(store.isRefreshingRates ? "更新汇率中…" : "立即更新汇率") {
                        Task { await store.refreshRatesIfStale(force: true) }
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(SPTheme.sageDeep)
                }
                .font(.system(size: 11))
                .foregroundStyle(SPTheme.muted)
                .padding(.top, 2)
            }
            .padding(20)
        }
    }

    private func kpiCard(title: String, value: String, sub: String, valueColor: Color = SPTheme.text, subColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 11.5)).foregroundStyle(SPTheme.secondary)
            Text(value).font(.system(size: 22, weight: .bold).monospacedDigit()).foregroundStyle(valueColor)
            Text(sub).font(.system(size: 11)).foregroundStyle(subColor).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .spCard(padding: 15)
    }

    private func subscriptionCard(_ item: SubscriptionItem) -> some View {
        let days = item.daysUntilRenewal(reference: store.currentDate)
        let monthly = item.monthlyEquivalent(in: store.displayCurrency, rates: store.exchangeRates)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                SubscriptionBrandIconView(item: item, size: 38)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(item.name)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(item.isPaused ? SPTheme.muted : SPTheme.text)
                        SPTag(
                            text: item.cycleBadge,
                            fg: item.cycle == .yearly ? SPTheme.terraDeep : SPTheme.sageDeep,
                            bg: item.cycle == .yearly ? SPTheme.terraTint : SPTheme.sageTint
                        )
                        if !item.isPaused && item.cycle != .oneTime {
                            SPTag(
                                text: days == 0 ? "今日续费" : days < 0 ? "已过期" : "\(days)天后续费",
                                fg: days <= 5 ? SPTheme.terraDeep : SPTheme.secondary,
                                bg: days <= 5 ? SPTheme.terraTint : SPTheme.cardMuted
                            )
                        }
                        if item.isTrial { SPTag(text: "试用期", fg: SPTheme.crimson, bg: SPTheme.terraTint) }
                        if item.isPaused { SPTag(text: "已暂停", fg: SPTheme.muted, bg: SPTheme.cardMuted) }
                    }

                    HStack(spacing: 6) {
                        if let ch = item.displayChannel {
                            SPTag(text: ch, fg: SPTheme.slate, bg: SPTheme.slateTint)
                        }
                        if let method = item.loginMethod {
                            let accText = item.trimmedLoginAccount.map { " · \(store.maskText($0))" } ?? ""
                            SPTag(text: "\(method.title)\(accText)", fg: SPTheme.secondary, bg: SPTheme.cardMuted)
                        } else if let acc = item.trimmedLoginAccount {
                            SPTag(text: store.maskText(acc), fg: SPTheme.secondary, bg: SPTheme.cardMuted)
                        }
                        if let pay = item.paymentMethod, !pay.isEmpty {
                            SPTag(text: pay, fg: SPTheme.secondary, bg: SPTheme.cardMuted)
                        }
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    if item.cycle == .oneTime {
                        Text(store.formatDisplay(item.convertedEffectiveAmount(in: store.displayCurrency, rates: store.exchangeRates)))
                            .font(.system(size: 15.5, weight: .bold).monospacedDigit())
                            .foregroundStyle(SPTheme.text)
                    } else {
                        HStack(alignment: .lastTextBaseline, spacing: 2) {
                            Text(store.formatDisplay(monthly))
                                .font(.system(size: 15.5, weight: .bold).monospacedDigit())
                                .foregroundStyle(SPTheme.text)
                            Text("/月").font(.system(size: 11)).foregroundStyle(SPTheme.secondary)
                        }
                    }
                    Text(priceSubtitle(for: item))
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(SPTheme.muted)
                }
            }

            if let note = item.trimmedNote {
                Text(note)
                    .font(.system(size: 11.5))
                    .foregroundStyle(SPTheme.secondary)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(SPTheme.bg, in: RoundedRectangle(cornerRadius: 8))
            }

            HStack(spacing: 14) {
                Text(item.category.title).font(.system(size: 10.5)).foregroundStyle(SPTheme.muted)
                if let start = item.startDate {
                    Text("· 始于 \(start.formatted(date: .numeric, time: .omitted))").font(.system(size: 10.5)).foregroundStyle(SPTheme.muted)
                }
                Spacer()
                if let urlStr = item.manageURL, let url = URL(string: urlStr), !urlStr.isEmpty {
                    Button { NSWorkspace.shared.open(url) } label: {
                        Label("管理页", systemImage: "arrow.up.right.square").font(.system(size: 11))
                    }.buttonStyle(.plain).foregroundStyle(SPTheme.secondary)
                }
                Button { store.togglePaused(item.id) } label: {
                    Label(item.isPaused ? "恢复" : "暂停", systemImage: item.isPaused ? "play.circle" : "pause.circle")
                        .font(.system(size: 11))
                }.buttonStyle(.plain).foregroundStyle(SPTheme.secondary)
                Button { store.openEditEditor(item) } label: {
                    Label("编辑", systemImage: "pencil").font(.system(size: 11))
                }.buttonStyle(.plain).foregroundStyle(SPTheme.secondary)
                Button { store.delete(item.id) } label: {
                    Label("删除", systemImage: "trash").font(.system(size: 11))
                }.buttonStyle(.plain).foregroundStyle(SPTheme.crimson)
            }
        }
        .spCard(padding: 15)
    }

    private func priceSubtitle(for item: SubscriptionItem) -> String {
        switch item.resolvedSplitMode {
        case .none:
            let origText = store.formatOriginal(item.effectiveAmount, currencyCode: item.currencyCode)
            return "原价 \(origText) \(item.currencyCode) / \(item.cycleBadge)"
        case .equal:
            let shareText = store.formatOriginal(item.effectiveAmount, currencyCode: item.currencyCode)
            let totalText = store.formatOriginal(item.amount, currencyCode: item.currencyCode)
            return "实付 \(shareText) \(item.currencyCode) / \(item.cycleBadge) (总 \(totalText) · 1/\(item.splitCount))"
        case .custom:
            let shareText = store.formatOriginal(item.effectiveAmount, currencyCode: item.effectiveCurrencyCode)
            let peopleText = item.splitCount > 1 ? "\(item.splitCount)人拼车·自填" : "拼车自填"
            if item.amount > 0 {
                let totalCurrSuffix = item.effectiveCurrencyCode != item.currencyCode ? " \(item.currencyCode)" : ""
                let totalText = "总 \(store.formatOriginal(item.amount, currencyCode: item.currencyCode))\(totalCurrSuffix)"
                return "实付 \(shareText) \(item.effectiveCurrencyCode) / \(item.cycleBadge) (\(totalText) · \(peopleText))"
            }
            return "实付 \(shareText) \(item.effectiveCurrencyCode) / \(item.cycleBadge) (\(peopleText))"
        }
    }
}

private struct SubscriptionAnalyticsSection: View {
    @ObservedObject var store: SubPulseStore
    let fullReport: SubscriptionAnalyticsReport

    private var availableCategories: [String] {
        ["全部"] + SubscriptionCategory.allCases.map(\.title)
    }

    private var availableAnalyticsChannels: [String] {
        var result = ["全部"]
        var hasEmpty = false
        for item in store.activeSubscriptions {
            if let ch = item.displayChannel {
                if !result.contains(ch) { result.append(ch) }
            } else {
                hasEmpty = true
            }
        }
        if hasEmpty { result.append("未填写渠道") }
        return result
    }

    private var availableAnalyticsCycles: [String] {
        var result = ["全部"]
        for item in store.activeSubscriptions {
            let title = item.cycle.title
            if !result.contains(title) { result.append(title) }
        }
        return result
    }

    var body: some View {
        let report = store.filteredAnalytics()
        let candidates = store.analyticsDimensionMatchedItems
        let selectedItems = store.analyticsFilteredItems
        let hasExcludedInCandidates = candidates.contains { store.analyticsExcludedIDs.contains($0.id) }

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    SPSegmentedControl(selection: $store.analyticsPeriodMode, titles: ["月账单分析", "年账单分析"])
                    Spacer()
                    Text("统计币种：\(store.displayCurrency) · 汇率：\(store.exchangeRates.source)")
                        .font(.system(size: 11)).foregroundStyle(SPTheme.muted)
                }

                // Subscription filter bar for analytics
                HStack(spacing: 8) {
                    filterMenu(
                        prefix: "分类",
                        selection: store.analyticsCategoryFilter,
                        options: availableCategories
                    ) { store.analyticsCategoryFilter = $0 }

                    filterMenu(
                        prefix: "渠道",
                        selection: store.analyticsChannelFilter,
                        options: availableAnalyticsChannels
                    ) { store.analyticsChannelFilter = $0 }

                    filterMenu(
                        prefix: "周期",
                        selection: store.analyticsCycleFilter,
                        options: availableAnalyticsCycles
                    ) { store.analyticsCycleFilter = $0 }

                    SPWarmIconButton(
                        systemName: store.showAnalyticsFilterPanel
                            ? "line.3.horizontal.decrease.circle.fill"
                            : "line.3.horizontal.decrease.circle",
                        title: "自选订阅 \(selectedItems.count)/\(candidates.count)",
                        active: store.showAnalyticsFilterPanel || hasExcludedInCandidates,
                        helpText: "展开或收起订阅多选清单"
                    ) {
                        store.showAnalyticsFilterPanel.toggle()
                    }

                    Spacer()

                    if store.isAnalyticsFiltered {
                        Button("重置筛选") { store.resetAnalyticsFilters() }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(SPTheme.terraDeep)
                    }
                }

                // Collapsible multi-select subscription checklist
                if store.showAnalyticsFilterPanel {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("勾选纳入本次分析的订阅（已选 \(selectedItems.count) / \(candidates.count) 项）")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(SPTheme.text)
                            Spacer()
                            HStack(spacing: 12) {
                                Button("全选") { store.selectAllAnalyticsCandidates() }
                                    .buttonStyle(.plain)
                                    .foregroundStyle(SPTheme.sageDeep)
                                Button("反选") { store.invertAnalyticsCandidates() }
                                    .buttonStyle(.plain)
                                    .foregroundStyle(SPTheme.sageDeep)
                                Button("清空") { store.clearAllAnalyticsCandidates() }
                                    .buttonStyle(.plain)
                                    .foregroundStyle(SPTheme.terraDeep)
                                Button("收起") { store.showAnalyticsFilterPanel = false }
                                    .buttonStyle(.plain)
                                    .foregroundStyle(SPTheme.secondary)
                            }
                            .font(.system(size: 11, weight: .medium))
                        }

                        if candidates.isEmpty {
                            Text("当前维度条件下暂无生效订阅")
                                .font(.system(size: 11.5))
                                .foregroundStyle(SPTheme.muted)
                                .padding(.vertical, 8)
                        } else {
                            let cols = [
                                GridItem(.flexible(), spacing: 8),
                                GridItem(.flexible(), spacing: 8),
                                GridItem(.flexible(), spacing: 8)
                            ]
                            LazyVGrid(columns: cols, spacing: 8) {
                                ForEach(candidates) { item in
                                    let isSelected = store.isIncludedInAnalytics(item.id)
                                    let monthly = item.monthlyEquivalent(in: store.displayCurrency, rates: store.exchangeRates)
                                    Button {
                                        store.toggleAnalyticsSelection(item.id)
                                    } label: {
                                        HStack(spacing: 8) {
                                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                                .font(.system(size: 13))
                                                .foregroundStyle(isSelected ? SPTheme.sage : SPTheme.muted)
                                            SubscriptionBrandIconView(item: item, size: 22)
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(item.name)
                                                    .font(.system(size: 11.5, weight: .semibold))
                                                    .foregroundStyle(SPTheme.text)
                                                    .lineLimit(1)
                                                Text("\(item.cycleBadge) · \(store.formatDisplay(monthly))/月")
                                                    .font(.system(size: 10).monospacedDigit())
                                                    .foregroundStyle(SPTheme.muted)
                                                    .lineLimit(1)
                                            }
                                            Spacer(minLength: 0)
                                        }
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 7)
                                        .background(
                                            isSelected ? SPTheme.sageTint.opacity(0.55) : SPTheme.bg,
                                            in: RoundedRectangle(cornerRadius: 9)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 9)
                                                .strokeBorder(isSelected ? SPTheme.accentBorder : SPTheme.border)
                                        )
                                        .opacity(isSelected ? 1.0 : 0.65)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .spCard(padding: 14)
                }

                HStack(spacing: 12) {
                    kpiBox(
                        title: store.analyticsPeriodMode == 0 ? "本月实际扣费" : "未来 12 个月预计实扣",
                        value: store.formatDisplay(store.analyticsPeriodMode == 0 ? report.currentMonthCashflow : report.next12MonthsCashflowTotal),
                        sub: store.analyticsPeriodMode == 0 ? "本月共 \(report.currentMonthItemCount) 笔扣款" : "包含月付与年付集中扣款"
                    )
                    kpiBox(
                        title: store.analyticsPeriodMode == 0 ? "月均折算成本" : "年化总支出",
                        value: store.formatDisplay(store.analyticsPeriodMode == 0 ? report.monthlyEquivalentTotal : report.yearlyEquivalentTotal),
                        sub: store.analyticsPeriodMode == 0 ? "年付订阅已按 1/12 摊平" : "月均 \(store.formatDisplay(report.monthlyEquivalentTotal))"
                    )
                    if store.isAnalyticsFiltered {
                        let shareOfTotal = fullReport.monthlyEquivalentTotal > 0
                            ? report.monthlyEquivalentTotal / fullReport.monthlyEquivalentTotal
                            : 0
                        let savedMonthly = max(0, fullReport.monthlyEquivalentTotal - report.monthlyEquivalentTotal)
                        let periodMult = store.analyticsPeriodMode == 1 ? 12.0 : 1.0
                        let suffix = store.analyticsPeriodMode == 1 ? "/年" : "/月"
                        kpiBox(
                            title: "已选占全部支出",
                            value: "\(Int((shareOfTotal * 100).rounded()))%",
                            sub: "已选 \(report.activeCount)/\(fullReport.activeCount) 项 · 其余 \(store.formatDisplay(savedMonthly * periodMult))\(suffix)",
                            accent: SPTheme.sageDeep
                        )
                    } else {
                        kpiBox(
                            title: "AI 订阅支出占比",
                            value: "\(Int((report.aiShare * 100).rounded()))%",
                            sub: "AI 月均 \(store.formatDisplay(report.aiMonthlyTotal))",
                            accent: SPTheme.sageDeep
                        )
                    }
                }

                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("未来 12 个月扣费现金流预测")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(SPTheme.text)
                            Spacer()
                            SPTag(text: "陶土橙 = 年付高峰月", fg: SPTheme.terraDeep, bg: SPTheme.terraTint)
                        }

                        if report.activeCount == 0 {
                            Text("请至少勾选 1 项订阅以查看现金流预测")
                                .font(.system(size: 12))
                                .foregroundStyle(SPTheme.muted)
                                .frame(maxWidth: .infinity, minHeight: 156)
                        } else {
                            let maxVal = max(1.0, report.cashflow12Months.map(\.amount).max() ?? 1.0)
                            HStack(alignment: .bottom, spacing: 7) {
                                ForEach(report.cashflow12Months) { pt in
                                    let ratio = pt.amount / maxVal
                                    VStack(spacing: 4) {
                                        Text(shortAmount(pt.amount))
                                            .font(.system(size: 9.5).monospacedDigit())
                                            .foregroundStyle(SPTheme.secondary)
                                            .lineLimit(1)
                                        RoundedRectangle(cornerRadius: 5)
                                            .fill(pt.hasAnnualSpike ? SPTheme.terra : SPTheme.sage)
                                            .frame(height: max(8, CGFloat(ratio) * 116))
                                        Text(pt.label).font(.system(size: 10)).foregroundStyle(SPTheme.muted)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .help("\(pt.label)：\(store.formatDisplay(pt.amount))（\(pt.itemCount) 笔）")
                                }
                            }
                            .frame(height: 156, alignment: .bottom)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .spCard(padding: 16)

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("支出构成拆解").font(.system(size: 13.5, weight: .bold)).foregroundStyle(SPTheme.text)
                            Spacer()
                            SPSegmentedControl(
                                selection: $store.breakdownDimension,
                                titles: ["分类", "渠道", "周期", "币种", "单项"],
                                horizontalPadding: 9
                            )
                        }

                        let rows = activeBreakdownRows(for: report)
                        let mult = store.analyticsPeriodMode == 1 ? 12.0 : 1.0
                        if rows.isEmpty {
                            Text("暂无生效订阅数据").font(.system(size: 12)).foregroundStyle(SPTheme.muted).padding(.vertical, 20)
                        } else {
                            VStack(spacing: 10) {
                                ForEach(Array(rows.enumerated()), id: \.element.id) { idx, row in
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(store.breakdownDimension == 4 ? row.title : "\(row.title)（\(row.count) 项）")
                                                .font(.system(size: 11.5, weight: .medium))
                                                .foregroundStyle(SPTheme.text)
                                                .lineLimit(1)
                                            Spacer()
                                            Text("\(store.formatDisplay(row.amount * mult)) (\(Int((row.share * 100).rounded()))%)")
                                                .font(.system(size: 11.5, weight: .bold).monospacedDigit()).foregroundStyle(SPTheme.text)
                                        }
                                        SPBar(percent: row.share * 100, color: naturalColor(at: idx), height: 6)
                                    }
                                }
                            }
                        }
                    }
                    .frame(width: 380)
                    .spCard(padding: 16)
                }
            }
            .padding(20)
        }
    }

    private func filterMenu(
        prefix: String,
        selection: String,
        options: [String],
        onSelect: @escaping (String) -> Void
    ) -> some View {
        let active = selection != "全部"
        return Menu {
            ForEach(options, id: \.self) { opt in
                Button {
                    onSelect(opt)
                } label: {
                    if opt == selection {
                        Label(opt, systemImage: "checkmark")
                    } else {
                        Text(opt)
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text("\(prefix)：\(selection)")
                    .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9))
            }
            .fixedSize()
            .foregroundStyle(active ? SPTheme.sageDeep : SPTheme.text)
            .padding(.horizontal, 11)
            .frame(height: 29)
            .background(active ? SPTheme.sageTint : SPTheme.surface, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(active ? SPTheme.accentBorder : SPTheme.border))
            .shadow(color: SPTheme.cardShadow, radius: 2, y: 1)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .fixedSize()
    }

    private func naturalColor(at idx: Int) -> Color {
        let palette = [SPTheme.sage, SPTheme.terra, SPTheme.slate, SPTheme.ochre, SPTheme.muted]
        return palette[idx % palette.count]
    }

    private func activeBreakdownRows(for report: SubscriptionAnalyticsReport) -> [SpendBreakdownRow] {
        switch store.breakdownDimension {
        case 0: report.byCategory
        case 1: report.byChannel
        case 2: report.byCycle
        case 3: report.byCurrency
        default: report.bySubscription
        }
    }

    private func kpiBox(title: String, value: String, sub: String, accent: Color = SPTheme.text) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 11.5)).foregroundStyle(SPTheme.secondary)
            Text(value).font(.system(size: 22, weight: .bold).monospacedDigit()).foregroundStyle(accent)
            Text(sub).font(.system(size: 11)).foregroundStyle(SPTheme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .spCard(padding: 15)
    }

    private func shortAmount(_ v: Double) -> String {
        if store.privacyMode { return "**" }
        if v >= 10000 { return String(format: "%.1fw", v / 10000) }
        if v >= 1000 { return String(format: "%.1fk", v / 1000) }
        return "\(Int(v.rounded()))"
    }
}

struct SubPulseSettingsView: View {
    @ObservedObject var store: SubPulseStore

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                SPWarmIconButton(systemName: "chevron.left", title: "返回看板", helpText: "返回主面板") {
                    store.showSettings = false
                }
                Text("设置").font(.system(size: 17, weight: .bold)).foregroundStyle(SPTheme.text)
                Spacer()
                Text("SubPulse 2.0").font(.system(size: 12)).foregroundStyle(SPTheme.muted)
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
            .overlay(alignment: .bottom) { Rectangle().fill(SPTheme.border).frame(height: 1) }

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    settingCard("续费与试用期提醒") {
                        Toggle("开启 macOS 系统通知提醒", isOn: $store.remindersEnabled)
                        HStack(spacing: 16) {
                            HStack {
                                Text("默认提前").foregroundStyle(SPTheme.secondary)
                                Picker("", selection: $store.defaultReminderDays) {
                                    Text("当天").tag(0)
                                    Text("1 天").tag(1)
                                    Text("2 天").tag(2)
                                    Text("3 天").tag(3)
                                    Text("5 天").tag(5)
                                    Text("7 天").tag(7)
                                }.labelsHidden().frame(width: 82)
                            }
                            HStack {
                                Text("提醒时间").foregroundStyle(SPTheme.secondary)
                                Picker("", selection: $store.reminderHour) {
                                    Text("09:00").tag(9)
                                    Text("10:00").tag(10)
                                    Text("12:00").tag(12)
                                    Text("18:00").tag(18)
                                    Text("20:00").tag(20)
                                    Text("21:00").tag(21)
                                }.labelsHidden().frame(width: 86)
                            }
                        }
                        HStack(spacing: 8) {
                            Button("发送测试通知") { store.sendTestReminder() }
                                .buttonStyle(SPPrimaryButtonStyle())
                            SPWarmIconButton(systemName: "bell.badge", title: "系统通知设置", helpText: "打开 macOS 通知设置") {
                                ReminderScheduler.shared.openSystemNotificationSettings()
                            }
                        }
                        Text(store.reminderStatusText.isEmpty ? "会在到期前按设定时间推送续费金额与渠道信息；每条订阅也可单独设置提前天数。" : store.reminderStatusText)
                            .font(.system(size: 11)).foregroundStyle(SPTheme.muted)
                    }

                    settingCard("菜单栏与显示") {
                        Toggle("在菜单栏图标旁直接显示本月折算金额", isOn: $store.showAmountInMenuBar)
                        Text("左键单击弹出「订阅快览」，左键双击直接打开完整看板，右键弹出快捷菜单。")
                            .font(.system(size: 11)).foregroundStyle(SPTheme.muted)
                        Toggle("隐私模式（隐藏账号与订阅金额）", isOn: $store.privacyMode)
                        Toggle("开机自动启动", isOn: Binding(get: { store.launchAtLogin }, set: { store.setLaunchAtLogin($0) }))
                    }

                    settingCard("Display 展示货币与汇率") {
                        HStack {
                            Text("Display 展示货币").foregroundStyle(SPTheme.secondary)
                            Spacer()
                            Picker("", selection: $store.displayCurrency) {
                                ForEach(CurrencyOption.common) { opt in
                                    Text("\(opt.code) · \(opt.name) (\(opt.symbol))").tag(opt.code)
                                }
                            }
                            .labelsHidden().frame(width: 200)
                        }
                        HStack(spacing: 8) {
                            Button(store.isRefreshingRates ? "更新中…" : "立即更新汇率") {
                                Task { await store.refreshRatesIfStale(force: true) }
                            }
                            .buttonStyle(SPPrimaryButtonStyle())
                            .disabled(store.isRefreshingRates)
                            SPWarmIconButton(systemName: "folder", title: "打开数据文件", helpText: "在 Finder 中显示") {
                                store.revealConfigInFinder()
                            }
                            SPWarmIconButton(systemName: "square.and.arrow.up", title: "导出 JSON", helpText: "导出备份") {
                                store.exportJSONToPanel()
                            }
                            SPWarmIconButton(systemName: "square.and.arrow.down", title: "导入 JSON", helpText: "导入备份") {
                                store.importJSONFromPanel()
                            }
                        }
                        Text("汇率来源：\(store.exchangeRates.source) · 更新于 \(store.exchangeRates.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.system(size: 11)).foregroundStyle(SPTheme.muted)
                        if let msg = store.statusMessage {
                            Text(msg).font(.system(size: 11)).foregroundStyle(SPTheme.sageDeep)
                        }
                    }
                }
                .font(.system(size: 12))
                .foregroundStyle(SPTheme.text)
                .padding(20)
            }

            HStack {
                Text("SubPulse · 个人订阅账单手账").font(.system(size: 11)).foregroundStyle(SPTheme.muted)
                Spacer()
                Button("退出 SubPulse") { NSApplication.shared.terminate(nil) }
                    .buttonStyle(.plain).foregroundStyle(SPTheme.crimson)
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
            .overlay(alignment: .top) { Rectangle().fill(SPTheme.border).frame(height: 1) }
        }
        .background(SPTheme.bg)
        .preferredColorScheme(.light)
    }

    private func settingCard<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 13.5, weight: .bold)).foregroundStyle(SPTheme.text)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .spCard(padding: 16)
    }
}

struct SubscriptionEditorSheet: View {
    @ObservedObject var model: SubscriptionEditorModel
    let displayCurrency: String
    let exchangeRates: ExchangeRateSnapshot
    let onSave: () -> Void
    let onCancel: () -> Void

    private var amountFieldTitle: String {
        switch model.splitMode {
        case .none: return "金额"
        case .equal: return "订阅总价（按人数均分）"
        case .custom: return "订阅总价（可留空，以个人实付为准）"
        }
    }

    private var resolvedCustomDays: Int? {
        model.cycle == .customDays ? max(1, Int(model.customDaysText) ?? 30) : nil
    }

    private func convertedPreviewSuffix(amount: Double, currencyCode: String) -> String {
        let converted = exchangeRates.convert(amount: amount, from: currencyCode, to: displayCurrency)
        if model.cycle == .oneTime {
            return "折合 \(ExchangeRateSnapshot.format(amount: converted, currencyCode: displayCurrency))"
        }
        let monthly = converted * model.cycle.monthlyMultiplier(customDays: resolvedCustomDays)
        return "折合 \(ExchangeRateSnapshot.format(amount: monthly, currencyCode: displayCurrency))/月"
    }

    private var customSplitPreviewText: String? {
        guard let share = model.parsedCustomSplitAmount else { return nil }
        let effCurr = model.resolvedEffectiveCurrencyCode
        let shareStr = ExchangeRateSnapshot.format(amount: share, currencyCode: effCurr)
        let convertedSuffix = convertedPreviewSuffix(amount: share, currencyCode: effCurr)
        if let total = model.parsedTotalAmount, total > 0 {
            let totalStr = ExchangeRateSnapshot.format(amount: total, currencyCode: model.resolvedCurrencyCode)
            if effCurr == model.resolvedCurrencyCode {
                let pct = Int(((share / total) * 100).rounded())
                return "总价 \(totalStr) · 个人实付 \(shareStr)（占 \(pct)%）· \(convertedSuffix)"
            }
            return "原订阅总价 \(totalStr) \(model.resolvedCurrencyCode) · 个人实付 \(shareStr) \(effCurr) · \(convertedSuffix)"
        }
        return "个人实付 \(shareStr) \(effCurr) · \(convertedSuffix)"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(model.isEditing ? "编辑订阅" : "添加任意订阅")
                    .font(.system(size: 16, weight: .bold)).foregroundStyle(SPTheme.text)
                Spacer()
                Button("取消") { onCancel() }
                    .buttonStyle(.plain).foregroundStyle(SPTheme.secondary).padding(.horizontal, 10)
                Button("保存") { onSave() }
                    .buttonStyle(SPPrimaryButtonStyle())
                    .disabled(!model.isValid)
            }
            .padding(18)
            .overlay(alignment: .bottom) { Rectangle().fill(SPTheme.border).frame(height: 1) }

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !model.isEditing {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("快捷模板（点一下自动填充，也可直接空白填写）").font(.system(size: 11)).foregroundStyle(SPTheme.secondary)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(SubscriptionPreset.defaults) { preset in
                                        SPChipButton(title: preset.name, active: model.name == preset.name) {
                                            model.applyPreset(preset)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 11) {
                        Text("基本信息（必填）").font(.system(size: 12.5, weight: .bold)).foregroundStyle(SPTheme.text)

                        HStack(spacing: 10) {
                            editorField("服务名称") {
                                TextField("例如：ChatGPT Plus / Netflix", text: $model.name).textFieldStyle(.roundedBorder)
                            }
                            editorField("分类") {
                                Picker("", selection: $model.category) {
                                    ForEach(SubscriptionCategory.allCases) { c in Text(c.title).tag(c) }
                                }.labelsHidden()
                            }.frame(width: 130)
                        }

                        HStack(spacing: 10) {
                            editorField(amountFieldTitle) {
                                TextField("20.00", text: $model.amountText).textFieldStyle(.roundedBorder)
                            }
                            editorField("币种（自选）") {
                                HStack(spacing: 6) {
                                    Picker("", selection: $model.currencyCode) {
                                        ForEach(CurrencyOption.common) { c in Text("\(c.code) \(c.name)").tag(c.code) }
                                        Text("自定义代码…").tag("__CUSTOM__")
                                    }.labelsHidden()
                                    if model.useCustomCurrency {
                                        TextField("如 CHF", text: $model.customCurrency)
                                            .textFieldStyle(.roundedBorder).frame(width: 70)
                                    }
                                }
                            }
                        }

                        HStack(spacing: 10) {
                            editorField("计费周期（月付/年付等）") {
                                HStack(spacing: 6) {
                                    Picker("", selection: $model.cycle) {
                                        ForEach(BillingCycleKind.allCases) { c in Text(c.title).tag(c) }
                                    }.labelsHidden()
                                    if model.cycle == .customDays {
                                        TextField("天数", text: $model.customDaysText)
                                            .textFieldStyle(.roundedBorder).frame(width: 56)
                                    }
                                }
                            }
                            editorField("日期方式") {
                                SPSegmentedControl(selection: $model.dateInputMode, titles: ["按开始日", "按下次扣费"])
                            }
                        }

                        HStack(spacing: 10) {
                            if model.dateInputMode == 0 {
                                editorField("订阅开始时间") {
                                    DatePicker("", selection: $model.startDate, displayedComponents: .date).labelsHidden()
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("自动推算下次扣费日").font(.system(size: 10.5)).foregroundStyle(SPTheme.muted)
                                    Text(model.resolvedNextBillingDate.formatted(date: .numeric, time: .omitted))
                                        .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                                        .foregroundStyle(SPTheme.sageDeep)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            } else {
                                editorField("下次扣费日") {
                                    DatePicker("", selection: $model.nextBillingDate, displayedComponents: .date).labelsHidden()
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("图标（内置常用服务图标）").font(.system(size: 11)).foregroundStyle(SPTheme.secondary)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(SubscriptionIconChoice.library) { choice in
                                        let active = model.iconKey == choice.symbol
                                        Button { model.iconKey = choice.symbol } label: {
                                            VStack(spacing: 2) {
                                                Image(systemName: choice.symbol).font(.system(size: 13))
                                                Text(choice.label).font(.system(size: 9))
                                            }
                                            .foregroundStyle(active ? SPTheme.surface : SPTheme.secondary)
                                            .frame(width: 40, height: 36)
                                            .background(active ? SPTheme.sage : SPTheme.bg, in: RoundedRectangle(cornerRadius: 8))
                                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(active ? SPTheme.sage : SPTheme.border))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                    .spCard(padding: 15)

                    VStack(alignment: .leading, spacing: 10) {
                        Button { model.showOptional.toggle() } label: {
                            HStack(spacing: 8) {
                                Text("更多信息（全部非必填：渠道 / 登录账号 / 备注 / 拼车分摊）")
                                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(SPTheme.text)
                                Spacer()
                                if model.splitMode != .none && !model.showOptional {
                                    SPTag(text: model.splitMode.title, fg: SPTheme.sageDeep, bg: SPTheme.sageTint)
                                }
                                Image(systemName: model.showOptional ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 11)).foregroundStyle(SPTheme.secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if model.showOptional {
                            HStack(spacing: 10) {
                                editorField("订阅方式（渠道）") {
                                    Picker("", selection: Binding(
                                        get: { model.channel?.rawValue ?? "" },
                                        set: { model.channel = SubscriptionChannel(rawValue: $0) }
                                    )) {
                                        Text("不填写").tag("")
                                        ForEach(SubscriptionChannel.allCases) { c in Text(c.title).tag(c.rawValue) }
                                    }.labelsHidden()
                                }
                                if model.channel == .other {
                                    editorField("自定义渠道名") {
                                        TextField("例如：Steam / 代购", text: $model.customChannelName).textFieldStyle(.roundedBorder)
                                    }
                                }
                            }

                            VStack(alignment: .leading, spacing: 9) {
                                HStack {
                                    Text("拼车分摊")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(SPTheme.text)
                                    Spacer()
                                    SPSegmentedControl(
                                        selection: $model.splitModeIndex,
                                        titles: ["不拆分", "按人数均分", "自定义实付"],
                                        horizontalPadding: 10
                                    )
                                }

                                if model.splitMode == .none && model.channel == .sharedGroup {
                                    Text("已选拼车渠道：若上方填的是车队总价，可切换到「按人数均分」或「自定义实付」；若上方已填个人实付则保持「不拆分」。")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(SPTheme.muted)
                                } else if model.splitMode == .equal {
                                    HStack {
                                        Stepper("拼车人数：\(model.splitCount) 人", value: $model.splitCount, in: 2...20)
                                            .font(.system(size: 12))
                                            .foregroundStyle(SPTheme.text)
                                        Spacer()
                                        if let share = model.previewEffectiveAmount {
                                            let shareStr = ExchangeRateSnapshot.format(amount: share, currencyCode: model.resolvedCurrencyCode)
                                            SPTag(text: "人均 \(shareStr)", fg: SPTheme.sageDeep, bg: SPTheme.sageTint)
                                        }
                                    }
                                    if let total = model.parsedTotalAmount, let share = model.previewEffectiveAmount {
                                        let totalStr = ExchangeRateSnapshot.format(amount: total, currencyCode: model.resolvedCurrencyCode)
                                        let shareStr = ExchangeRateSnapshot.format(amount: share, currencyCode: model.resolvedCurrencyCode)
                                        let suffix = convertedPreviewSuffix(amount: share, currencyCode: model.resolvedCurrencyCode)
                                        Text("总价 \(totalStr) ÷ \(model.splitCount) 人 = 个人实付 \(shareStr) · \(suffix)")
                                            .font(.system(size: 10.5).monospacedDigit())
                                            .foregroundStyle(SPTheme.sageDeep)
                                    }
                                } else if model.splitMode == .custom {
                                    HStack(spacing: 10) {
                                        editorField("个人实付金额（必填）") {
                                            TextField("例如：35.00", text: $model.customSplitAmountText).textFieldStyle(.roundedBorder)
                                        }
                                        editorField("实付币种") {
                                            Picker("", selection: $model.customSplitCurrencyCode) {
                                                Text("同订阅币种 (\(model.resolvedCurrencyCode))").tag("")
                                                ForEach(CurrencyOption.common) { opt in
                                                    Text("\(opt.code) \(opt.name)").tag(opt.code)
                                                }
                                            }.labelsHidden()
                                        }.frame(width: 150)
                                    }
                                    Stepper("拼车总人数（记录用）：\(model.splitCount) 人", value: $model.splitCount, in: 1...20)
                                        .font(.system(size: 12))
                                        .foregroundStyle(SPTheme.text)
                                    if let preview = customSplitPreviewText {
                                        Text(preview)
                                            .font(.system(size: 10.5).monospacedDigit())
                                            .foregroundStyle(SPTheme.sageDeep)
                                    }
                                }
                            }
                            .padding(11)
                            .background(SPTheme.bg, in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(SPTheme.border))

                            HStack(spacing: 10) {
                                editorField("登录方式") {
                                    Picker("", selection: Binding(
                                        get: { model.loginMethod?.rawValue ?? "" },
                                        set: { model.loginMethod = SubscriptionLoginMethod(rawValue: $0) }
                                    )) {
                                        Text("不填写").tag("")
                                        ForEach(SubscriptionLoginMethod.allCases) { m in Text(m.title).tag(m.rawValue) }
                                    }.labelsHidden()
                                }
                                editorField("登录账号（支持隐私隐藏）") {
                                    TextField("邮箱 / 用户名", text: $model.loginAccount).textFieldStyle(.roundedBorder)
                                }
                            }

                            editorField("备注（将直接显示在卡片上）") {
                                TextField("例如：绑卡尾号、土区礼品卡、退订注意事项", text: $model.note).textFieldStyle(.roundedBorder)
                            }

                            editorField("支付方式") {
                                TextField("Visa / 支付宝 / Apple Pay", text: $model.paymentMethod).textFieldStyle(.roundedBorder)
                            }

                            editorField("退订 / 管理链接") {
                                TextField("https://...", text: $model.manageURL).textFieldStyle(.roundedBorder)
                            }

                            HStack(spacing: 18) {
                                Toggle("自动续费", isOn: $model.autoRenew)
                                Toggle("试用期（Trial）", isOn: $model.isTrial)
                                Spacer()
                                HStack(spacing: 4) {
                                    Text("提前提醒").font(.system(size: 11)).foregroundStyle(SPTheme.secondary)
                                    Picker("", selection: $model.reminderDaysBefore) {
                                        Text("当天").tag(0)
                                        Text("1天").tag(1)
                                        Text("2天").tag(2)
                                        Text("3天").tag(3)
                                        Text("5天").tag(5)
                                        Text("7天").tag(7)
                                    }.labelsHidden().frame(width: 72)
                                }
                            }
                            .font(.system(size: 12)).foregroundStyle(SPTheme.text)
                        }
                    }
                    .spCard(padding: 15)
                }
                .padding(18)
            }
        }
        .frame(width: 520, height: 590)
        .background(SPTheme.bg)
        .preferredColorScheme(.light)
    }

    private func editorField<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 11)).foregroundStyle(SPTheme.secondary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
