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
    private var cancellable: AnyCancellable?
    private var clickMonitor: Any?
    private var pendingSingleClick: DispatchWorkItem?
    private var lastLeftClickAt: Date = .distantPast

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApp.appearance = NSAppearance(named: .aqua)
        UNUserNotificationCenter.current().delegate = self

        setupStatusItem()
        setupPopover()

        cancellable = store.objectWillChange
            .debounce(for: .milliseconds(50), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.updateStatusButton() }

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

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.target = self
            button.action = #selector(handleStatusClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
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
        popover.behavior = .transient
        popover.delegate = self
        popover.appearance = NSAppearance(named: .aqua)
        let hosting = NSHostingView(
            rootView: SubPulsePopoverView(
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
        )
        let vc = NSViewController()
        vc.view = hosting
        popover.contentViewController = vc
        popover.contentSize = NSSize(width: 326, height: 470)
    }

    @objc private func handleStatusClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePopover(sender)
            return
        }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            pendingSingleClick?.cancel()
            if popover.isShown { popover.performClose(nil) }
            showContextMenu(from: sender)
            return
        }

        // Left-click: distinguish double-click (open full dashboard) vs single-click (toggle popover)
        let now = Date()
        if event.clickCount >= 2 || now.timeIntervalSince(lastLeftClickAt) < 0.28 {
            pendingSingleClick?.cancel()
            lastLeftClickAt = .distantPast
            if popover.isShown { popover.performClose(nil) }
            store.showSettings = false
            showDashboard(tab: 0)
            return
        }

        lastLeftClickAt = now
        pendingSingleClick?.cancel()
        let work = DispatchWorkItem { [weak self, weak sender] in
            guard let self, let sender else { return }
            self.togglePopover(sender)
        }
        pendingSingleClick = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22, execute: work)
    }

    private func togglePopover(_ sender: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            if let view = popover.contentViewController?.view {
                let fitting = view.fittingSize
                popover.contentSize = NSSize(width: 326, height: min(580, max(320, fitting.height)))
            }
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKeyAndOrderFront(nil)
            startOutsideClickMonitor()
        }
    }

    private func startOutsideClickMonitor() {
        stopOutsideClickMonitor()
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                if self?.popover.isShown == true { self?.popover.performClose(nil) }
            }
        }
    }

    private func stopOutsideClickMonitor() {
        if let m = clickMonitor { NSEvent.removeMonitor(m); clickMonitor = nil }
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
        if let tab { store.selectedTab = tab }
        if let win = dashboardWindow {
            NSApp.activate(ignoringOtherApps: true)
            win.makeKeyAndOrderFront(nil)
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
        win.contentViewController = hosting
        win.center()
        win.isReleasedWhenClosed = false
        dashboardWindow = win
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }
}
