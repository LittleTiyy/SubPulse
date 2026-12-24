import AppKit
import Combine
import SubPulseCore
import SwiftUI
import UserNotifications

@main
struct SubPulsePureApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    var body: some Scene { Settings { EmptyView() } }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, UNUserNotificationCenterDelegate {
    private let store = SubPulseStore()
    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private var dashboardWindow: NSWindow?
    private var cancellables: Set<AnyCancellable> = []
    private var notificationObservers: [(NotificationCenter, NSObjectProtocol)] = []
    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?
    private var pendingSingleClick: DispatchWorkItem?
    private var lastLeftClickAt: Date = .distantPast

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApp.appearance = NSAppearance(named: .aqua)
        UNUserNotificationCenter.current().delegate = self

        setupStatusItem()
        setupPopover()

        Publishers.MergeMany(
            store.$subscriptions.map { _ in () }.eraseToAnyPublisher(),
            store.$displayCurrency.map { _ in () }.eraseToAnyPublisher(),
            store.$exchangeRates.map { _ in () }.eraseToAnyPublisher(),
            store.$privacyMode.map { _ in () }.eraseToAnyPublisher(),
            store.$showAmountInMenuBar.map { _ in () }.eraseToAnyPublisher(),
            store.$currentDate.map { _ in () }.eraseToAnyPublisher()
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] in self?.updateStatusButton() }
        .store(in: &cancellables)

        notificationObservers.append((
            NotificationCenter.default,
            NotificationCenter.default.addObserver(
                forName: .NSCalendarDayChanged,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.handleEnvironmentRefresh()
                }
            }
        ))
        notificationObservers.append((
            NSWorkspace.shared.notificationCenter,
            NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.handleEnvironmentRefresh()
                }
            }
        ))

        updateStatusButton()
        Task {
            await store.refreshRatesIfStale()
            store.scheduleReminderSync()
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        Task { @MainActor in
            self.store.showSettings = false
            self.showDashboard(tab: 0)
        }
        completionHandler()
    }

    func applicationDidResignActive(_ notification: Notification) {
        if popover.isShown { popover.performClose(nil) }
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopOutsideClickMonitor()
        for (center, token) in notificationObservers {
            center.removeObserver(token)
        }
        notificationObservers.removeAll()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func handleEnvironmentRefresh() {
        store.refreshNow()
        updateStatusButton()
        Task {
            await store.refreshRatesIfStale()
            store.scheduleReminderSync()
        }
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.target = self
            button.action = #selector(handleStatusClick(_:))
            button.sendAction(on: [.leftMouseDown, .rightMouseUp])
        }
        statusItem = item
    }

    private func updateStatusButton() {
        guard let button = statusItem?.button else { return }
        let img = NSImage(systemSymbolName: "waveform.path.ecg.rectangle", accessibilityDescription: "SubPulse")
            ?? NSImage(systemSymbolName: "creditcard", accessibilityDescription: "SubPulse")
        img?.isTemplate = true
        button.image = img
        if store.showAmountInMenuBar {
            let monthly = store.analytics().monthlyEquivalentTotal
            button.title = " " + store.formatDisplay(monthly)
            button.imagePosition = .imageLeading
        } else {
            button.title = ""
            button.imagePosition = .imageOnly
        }
    }

    private func setupPopover() {
        popover.behavior = .applicationDefined
        popover.delegate = self
        popover.appearance = NSAppearance(named: .aqua)
        popover.contentSize = NSSize(width: 326, height: 470)
    }

    private func makePopoverController() -> NSHostingController<SubPulsePopoverView> {
        let rootView = SubPulsePopoverView(
            store: store,
            onOpenDashboard: { [weak self] tab in
                self?.popover.performClose(nil)
                self?.store.showSettings = false
                self?.showDashboard(tab: tab)
            },
            onQuickAdd: { [weak self] in
                self?.popover.performClose(nil)
                self?.store.showSettings = false
                self?.showDashboard(tab: 0)
                self?.store.openNewEditor()
            },
            onOpenSettings: { [weak self] in
                self?.popover.performClose(nil)
                self?.store.showSettings = true
                self?.showDashboard(tab: nil)
            }
        )
        let hc = NSHostingController(rootView: rootView)
        hc.sizingOptions = [.preferredContentSize]
        return hc
    }

    @objc private func handleStatusClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePopover(sender)
            return
        }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            pendingSingleClick?.cancel()
            pendingSingleClick = nil
            lastLeftClickAt = .distantPast
            if popover.isShown { popover.performClose(nil) }
            showContextMenu(from: sender)
            return
        }

        // Left-click: use native clickCount AND system doubleClickInterval fallback
        let now = Date()
        let doubleClickWindow = max(0.45, NSEvent.doubleClickInterval)
        let isDoubleClick = event.clickCount >= 2 || now.timeIntervalSince(lastLeftClickAt) <= doubleClickWindow

        if isDoubleClick {
            pendingSingleClick?.cancel()
            pendingSingleClick = nil
            lastLeftClickAt = .distantPast
            sender.highlight(false)
            if popover.isShown { popover.performClose(nil) }
            store.showSettings = false
            showDashboard(tab: 0)
            return
        }

        lastLeftClickAt = now
        pendingSingleClick?.cancel()
        let singleClickDelay = min(0.28, doubleClickWindow * 0.6)
        let work = DispatchWorkItem { [weak self, weak sender] in
            guard let self, let sender else { return }
            self.pendingSingleClick = nil
            self.togglePopover(sender)
        }
        pendingSingleClick = work
        DispatchQueue.main.asyncAfter(deadline: .now() + singleClickDelay, execute: work)
    }

    private func togglePopover(_ sender: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            store.refreshNow()
            let hc = makePopoverController()
            popover.contentViewController = hc
            hc.view.frame = NSRect(x: 0, y: 0, width: 326, height: 470)
            hc.view.layoutSubtreeIfNeeded()
            let fitting = hc.view.fittingSize
            popover.contentSize = NSSize(width: 326, height: min(580, max(320, fitting.height)))
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKeyAndOrderFront(nil)
            startOutsideClickMonitor()
            Task { await store.refreshRatesIfStale() }
        }
    }

    private func startOutsideClickMonitor() {
        stopOutsideClickMonitor()
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.popover.isShown else { return }
                if let buttonWindow = self.statusItem?.button?.window,
                   buttonWindow.frame.contains(NSEvent.mouseLocation) {
                    return
                }
                self.popover.performClose(nil)
            }
        }
        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self, self.popover.isShown else { return event }
            let popoverWindow = self.popover.contentViewController?.view.window
            let buttonWindow = self.statusItem?.button?.window
            if let eventWindow = event.window,
               eventWindow !== popoverWindow,
               eventWindow !== buttonWindow {
                self.popover.performClose(nil)
            }
            return event
        }
    }

    private func stopOutsideClickMonitor() {
        if let m = globalClickMonitor { NSEvent.removeMonitor(m); globalClickMonitor = nil }
        if let m = localClickMonitor { NSEvent.removeMonitor(m); localClickMonitor = nil }
    }

    func popoverDidClose(_ notification: Notification) { stopOutsideClickMonitor() }

    private func showContextMenu(from sender: NSStatusBarButton) {
        let menu = NSMenu()
        let openFull = NSMenuItem(title: "打开完整看板", action: #selector(menuOpenDashboard), keyEquivalent: "")
        openFull.target = self; menu.addItem(openFull)

        let quickAdd = NSMenuItem(title: "添加订阅…", action: #selector(menuQuickAdd), keyEquivalent: "n")
        quickAdd.target = self; menu.addItem(quickAdd)

        menu.addItem(.separator())

        let fxItem = NSMenuItem(title: "更新汇率", action: #selector(menuRefreshFX), keyEquivalent: "r")
        fxItem.target = self; menu.addItem(fxItem)

        let privItem = NSMenuItem(title: store.privacyMode ? "关闭隐私模式" : "开启隐私模式", action: #selector(menuTogglePrivacy), keyEquivalent: "")
        privItem.target = self; menu.addItem(privItem)

        let setItem = NSMenuItem(title: "设置…", action: #selector(menuOpenSettings), keyEquivalent: ",")
        setItem.target = self; menu.addItem(setItem)

        menu.addItem(.separator())
        let quitItem = NSMenuItem(title: "退出 SubPulse", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self; menu.addItem(quitItem)

        if let item = statusItem {
            item.menu = menu
            sender.performClick(nil)
            item.menu = nil
        }
    }

    @objc private func menuOpenDashboard() { store.showSettings = false; showDashboard(tab: 0) }
    @objc private func menuQuickAdd() { store.showSettings = false; showDashboard(tab: 0); store.openNewEditor() }
    @objc private func menuOpenSettings() { store.showSettings = true; showDashboard(tab: nil) }
    @objc private func menuRefreshFX() { Task { await store.refreshRatesIfStale(force: true) } }
    @objc private func menuTogglePrivacy() { store.privacyMode.toggle() }
    @objc private func menuQuit() { NSApplication.shared.terminate(nil) }

    private func showDashboard(tab: Int?) {
        store.refreshNow()
        Task { await store.refreshRatesIfStale() }
        if let tab { store.selectedTab = tab }
        if let win = dashboardWindow {
            activateAndShow(win)
            return
        }
        let hosting = NSHostingController(rootView: SubPulseDashboardView(store: store))
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 940, height: 680),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        win.title = "SubPulse"
        win.titleVisibility = .visible
        win.titlebarAppearsTransparent = true
        win.appearance = NSAppearance(named: .aqua)
        win.backgroundColor = NSColor(red: 244/255, green: 241/255, blue: 234/255, alpha: 1)
        win.minSize = NSSize(width: 780, height: 560)
        win.collectionBehavior.insert(.moveToActiveSpace)
        win.contentViewController = hosting
        win.center()
        win.isReleasedWhenClosed = false
        dashboardWindow = win
        activateAndShow(win)
    }

    private func activateAndShow(_ win: NSWindow) {
        if win.isMiniaturized { win.deminiaturize(nil) }
        NSRunningApplication.current.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
        win.orderFrontRegardless()
    }
}
