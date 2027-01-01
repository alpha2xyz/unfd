import AppKit
import ApplicationServices

/// Calls `onFocusChange` when the cursor moves to another field, or the same field shows another chat.
/// Main signal: an Accessibility observer on the front app (same pattern as Input Source Pro); every
/// notification is handled, even for the same element, because leaving and coming back must re-check.
/// Fallback: a 0.4 s check of a cheap "place" (element + window title + WhatsApp chat name) for apps whose
/// observer stays silent, such as a chat change inside WhatsApp that keeps the same composer field.
/// Spotlight takes the keyboard without becoming the front app, so its own focus is checked first while it is open.
final class FocusWatcher {
    var onFocusChange: (AXUIElement, NSRunningApplication) -> Void = { _, _ in }

    private var observer: AXObserver?
    private var observedPID: pid_t = 0
    private var lastElement: AXUIElement?
    private var lastPlace = ""
    private var whatsAppHeader: AXUIElement?
    private var timer: Timer?
    private var activationToken: NSObjectProtocol?
    private var spotlightObserver: AXObserver?
    private var spotlightApp: NSRunningApplication?
    private var spotlightOpen = false
    private var spotlightRetryAfter = Date.distantPast

    func start() {
        guard AXIsProcessTrusted(), timer == nil else { return }
        activationToken = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.attachToFrontApp() }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check(force: false) }
        }
        attachToFrontApp()
    }

    func stop() {
        timer?.invalidate(); timer = nil
        if let activationToken { NSWorkspace.shared.notificationCenter.removeObserver(activationToken) }
        activationToken = nil
        detach()
        detachSpotlight()
    }

    func recheck() { check(force: true) }

    private func attachToFrontApp() {
        guard let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier != getpid() else { return }
        if app.processIdentifier != observedPID {
            detach()
            AX.enableManualAccessibility(pid: app.processIdentifier)
            var created: AXObserver?
            let callback: AXObserverCallback = { _, _, _, refcon in
                guard let refcon else { return }
                let watcher = Unmanaged<FocusWatcher>.fromOpaque(refcon).takeUnretainedValue()
                MainActor.assumeIsolated { watcher.check(force: true) }
            }
            if AXObserverCreate(app.processIdentifier, callback, &created) == .success, let created {
                let appElement = AXUIElementCreateApplication(app.processIdentifier)
                let refcon = Unmanaged.passUnretained(self).toOpaque()
                for name in [kAXFocusedUIElementChangedNotification, kAXFocusedWindowChangedNotification] {
                    AXObserverAddNotification(created, appElement, name as CFString, refcon)
                }
                CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .defaultMode)
                observer = created
                observedPID = app.processIdentifier
            }
        }
        check(force: true)
    }

    private func detach() {
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        }
        observer = nil
        observedPID = 0
        whatsAppHeader = nil
    }

    private func check(force: Bool) {
        guard AXIsProcessTrusted() else { return }
        let target: (AXUIElement, NSRunningApplication)
        if let spotlight = spotlightFocus() {
            target = spotlight
        } else {
            guard let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier != getpid() else { return }
            // A terminal that reports no focused element (no Accessibility tree) still is a place to type: use the app itself.
            let isTerminal = FieldInfo.terminals.contains(app.bundleIdentifier ?? "")
            guard let element = AX.focusedElement(pid: app.processIdentifier)
                    ?? (isTerminal ? AXUIElementCreateApplication(app.processIdentifier) : nil) else { return }
            target = (element, app)
        }
        let (element, app) = target
        let place = place(of: element, app: app)
        if !force, let lastElement, CFEqual(lastElement, element), place == lastPlace { return }
        lastElement = element
        lastPlace = place
        onFocusChange(element, app)
    }

    /// Spotlight's search field while its panel is open. Probed live 2026-11-28 (macOS 27.2.1): the panel's process
    /// (`com.apple.campo`) no longer sends AXApplicationShown / AXApplicationHidden. It sends
    /// AXFocusedUIElementChanged (many, on open and close) and AXWindowCreated on open. While open its focused element
    /// is a text field; after Escape the focused read fails and it has no windows. So on each of those events "open"
    /// is re-derived (a window exists and the focus is a text field); between events, while open, the one focused-element
    /// read each check also closes it when the read fails. While closed this costs nothing per check.
    private func spotlightFocus() -> (AXUIElement, NSRunningApplication)? {
        if spotlightApp?.isTerminated ?? true {
            detachSpotlight()
            // Retry at most every 5 s, whether the process is missing or the observer could not be made.
            guard Date() >= spotlightRetryAfter else { return nil }
            spotlightRetryAfter = Date().addingTimeInterval(5)
            guard let app = FieldInfo.spotlightApps.lazy
                    .compactMap({ NSRunningApplication.runningApplications(withBundleIdentifier: $0).first }).first else { return nil }
            attachSpotlight(app)
        }
        guard spotlightOpen, let app = spotlightApp else { return nil }
        guard let element = AX.focusedElement(pid: app.processIdentifier),
              FieldInfo.textRoles.contains(AX.string(element, kAXRoleAttribute)) else {
            spotlightOpen = false
            return nil
        }
        return (element, app)
    }

    /// True when the process has a window and its focused element is a text field.
    private func spotlightIsOpen(_ app: NSRunningApplication) -> Bool {
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, 0.25)
        let windows = (AX.value(appElement, kAXWindowsAttribute) as? [AXUIElement]) ?? []
        guard !windows.isEmpty, let element = AX.focusedElement(pid: app.processIdentifier) else { return false }
        return FieldInfo.textRoles.contains(AX.string(element, kAXRoleAttribute))
    }

    private func attachSpotlight(_ app: NSRunningApplication) {
        var created: AXObserver?
        let callback: AXObserverCallback = { _, _, notification, refcon in
            guard let refcon else { return }
            let watcher = Unmanaged<FocusWatcher>.fromOpaque(refcon).takeUnretainedValue()
            let name = notification as String
            MainActor.assumeIsolated {
                guard let app = watcher.spotlightApp else { return }
                if name == kAXApplicationHiddenNotification { watcher.spotlightOpen = false }
                else { watcher.spotlightOpen = watcher.spotlightIsOpen(app) }
                watcher.check(force: true)
            }
        }
        guard AXObserverCreate(app.processIdentifier, callback, &created) == .success, let created else { return }
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        var added = 0
        for name in [kAXApplicationShownNotification, kAXApplicationHiddenNotification,
                     kAXFocusedUIElementChangedNotification, kAXWindowCreatedNotification] {
            if AXObserverAddNotification(created, appElement, name as CFString, refcon) == .success { added += 1 }
        }
        guard added > 0 else { return }   // spotlightApp stays nil, so the next check (5 s later) tries again
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .defaultMode)
        spotlightObserver = created
        spotlightApp = app
        spotlightOpen = spotlightIsOpen(app)   // it may already be open when unfd starts
    }

    private func detachSpotlight() {
        if let spotlightObserver {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(spotlightObserver), .defaultMode)
        }
        spotlightObserver = nil
        spotlightApp = nil
        spotlightOpen = false
    }

    /// Window title, plus the chat name in WhatsApp (its window title never changes).
    private func place(of element: AXUIElement, app: NSRunningApplication) -> String {
        let window = AX.element(element, kAXWindowAttribute)
        var place = "\(app.processIdentifier)|" + (window.map { AX.string($0, kAXTitleAttribute) } ?? "")
        if app.bundleIdentifier == "net.whatsapp.WhatsApp", let window {
            if whatsAppHeader == nil || AX.string(whatsAppHeader!, kAXIdentifierAttribute).isEmpty {
                whatsAppHeader = ContextReader.findWhatsAppHeader(window)
            }
            if let header = whatsAppHeader { place += "|" + AX.string(header, kAXDescriptionAttribute) }
        }
        return place
    }
}
