//
//  GestureMonitor.swift
//  TouchFrame
//
//  Created by James on 28/6/26.
//

import AppKit
import Combine
import SwiftUI

@MainActor
final class GestureMonitor: ObservableObject {
    struct AccessibilityStatus {
        let title: String
        let symbol: String
        let color: Color
    }

    @Published var isEnabled = true
    @Published var pinchThreshold: Double {
        didSet {
            UserDefaults.standard.set(pinchThreshold, forKey: Self.pinchThresholdKey)
        }
    }
    @Published var swipeThreshold: Double {
        didSet {
            UserDefaults.standard.set(swipeThreshold, forKey: Self.swipeThresholdKey)
        }
    }
    @Published var actionCooldown: Double {
        didSet {
            UserDefaults.standard.set(actionCooldown, forKey: Self.actionCooldownKey)
        }
    }
    @Published var isLiquidGlassEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isLiquidGlassEnabled, forKey: Self.liquidGlassKey)
        }
    }
    @Published var isHapticFeedbackEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isHapticFeedbackEnabled, forKey: Self.hapticFeedbackKey)
        }
    }
    @Published var isWindowAnimationEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isWindowAnimationEnabled, forKey: Self.windowAnimationKey)
        }
    }
    @Published var isCloseEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isCloseEnabled, forKey: Self.closeEnabledKey)
        }
    }
    @Published var isMinimizeEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isMinimizeEnabled, forKey: Self.minimizeEnabledKey)
        }
    }
    @Published var isFullscreenEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isFullscreenEnabled, forKey: Self.fullscreenEnabledKey)
        }
    }
    @Published var isMaximizeEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isMaximizeEnabled, forKey: Self.maximizeEnabledKey)
        }
    }
    @Published var isSnapEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isSnapEnabled, forKey: Self.snapEnabledKey)
        }
    }
    @Published var isVerticalSwipeReversed: Bool {
        didSet {
            UserDefaults.standard.set(isVerticalSwipeReversed, forKey: Self.verticalSwipeReversedKey)
        }
    }
    @Published var isHorizontalSwipeReversed: Bool {
        didSet {
            UserDefaults.standard.set(isHorizontalSwipeReversed, forKey: Self.horizontalSwipeReversedKey)
        }
    }
    @Published private(set) var isAccessibilityTrusted = AXIsProcessTrusted()
    @Published private(set) var lastAction = "Waiting for title bar gesture"
    @Published private(set) var pointerStatus = "Pointer outside title bar"
    @Published private(set) var pinchStatus = "No pinch signal yet"
    @Published private(set) var previewStatus = "No pending action"

    private let hitTester = TitleBarHitTester()
    private let actionController = WindowActionController()
    private let multitouchMonitor = MultitouchTrackpadMonitor()

    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var trustRefreshTimer: Timer?
    private var magnificationTotal: CGFloat = 0
    private var touchPinchTotal: CGFloat = 0
    private var multitouchPinchTotal: CGFloat = 0
    private var lastTouchDistance: CGFloat?
    private var verticalSwipeTotal: CGFloat = 0
    private var horizontalSwipeTotal: CGFloat = 0
    private var pendingAction: WindowAction?
    private var pendingHit: TitleBarHit?
    private var didPulseForActiveGesture = false
    private var cooldownUntil = Date.distantPast
    private var lastSignalUpdate = Date.distantPast

    private static let pinchThresholdKey = "pinchThreshold"
    private static let swipeThresholdKey = "swipeThreshold"
    private static let actionCooldownKey = "actionCooldown"
    private static let liquidGlassKey = "liquidGlassEnabled"
    private static let hapticFeedbackKey = "hapticFeedbackEnabled"
    private static let windowAnimationKey = "windowAnimationEnabled"
    private static let closeEnabledKey = "closeEnabled"
    private static let minimizeEnabledKey = "minimizeEnabled"
    private static let fullscreenEnabledKey = "fullscreenEnabled"
    private static let maximizeEnabledKey = "maximizeEnabled"
    private static let snapEnabledKey = "snapEnabled"
    private static let verticalSwipeReversedKey = "verticalSwipeReversed"
    private static let horizontalSwipeReversedKey = "horizontalSwipeReversed"
    static let defaultPinchThreshold = 0.150
    static let minimumPinchThreshold = 0.005
    static let maximumPinchThreshold = 0.2
    static let defaultSwipeThreshold = 80.0
    static let minimumSwipeThreshold = 30.0
    static let maximumSwipeThreshold = 220.0
    static let defaultActionCooldown = 0.70
    static let minimumActionCooldown = 0.25
    static let maximumActionCooldown = 1.5
    private static let signalUpdateInterval: TimeInterval = 0.06
    private static let normalizedSwipeScale: CGFloat = 900

    init() {
        let storedThreshold = UserDefaults.standard.double(forKey: Self.pinchThresholdKey)
        if storedThreshold > 0 {
            pinchThreshold = Self.clampedPinchThreshold(storedThreshold)
        } else {
            pinchThreshold = Self.defaultPinchThreshold
        }

        let storedSwipeThreshold = UserDefaults.standard.double(forKey: Self.swipeThresholdKey)
        if storedSwipeThreshold > 0 {
            swipeThreshold = Self.clampedSwipeThreshold(storedSwipeThreshold)
        } else {
            swipeThreshold = Self.defaultSwipeThreshold
        }

        let storedActionCooldown = UserDefaults.standard.double(forKey: Self.actionCooldownKey)
        if storedActionCooldown > 0 {
            actionCooldown = Self.clampedActionCooldown(storedActionCooldown)
        } else {
            actionCooldown = Self.defaultActionCooldown
        }

        isLiquidGlassEnabled = Self.storedBool(for: Self.liquidGlassKey, defaultValue: false)
        isHapticFeedbackEnabled = Self.storedBool(for: Self.hapticFeedbackKey, defaultValue: true)
        isWindowAnimationEnabled = Self.storedBool(for: Self.windowAnimationKey, defaultValue: true)
        isCloseEnabled = Self.storedBool(for: Self.closeEnabledKey, defaultValue: true)
        isMinimizeEnabled = Self.storedBool(for: Self.minimizeEnabledKey, defaultValue: true)
        isFullscreenEnabled = Self.storedBool(for: Self.fullscreenEnabledKey, defaultValue: true)
        isMaximizeEnabled = Self.storedBool(for: Self.maximizeEnabledKey, defaultValue: true)
        isSnapEnabled = Self.storedBool(for: Self.snapEnabledKey, defaultValue: true)
        isVerticalSwipeReversed = Self.storedBool(for: Self.verticalSwipeReversedKey, defaultValue: false)
        isHorizontalSwipeReversed = Self.storedBool(for: Self.horizontalSwipeReversedKey, defaultValue: false)
    }

    var accessibilityStatus: AccessibilityStatus {
        if isAccessibilityTrusted {
            AccessibilityStatus(title: "Accessibility granted", symbol: "checkmark.circle.fill", color: .green)
        } else {
            AccessibilityStatus(title: "Accessibility required", symbol: "exclamationmark.triangle.fill", color: .orange)
        }
    }

    func start() {
        refreshAccessibilityTrust(promptIfNeeded: true)
        guard globalMonitor == nil, localMonitor == nil else { return }

        multitouchMonitor.onGesture = { [weak self] event in
            Task { @MainActor in
                self?.handleMultitouchGesture(event)
            }
        }
        if multitouchMonitor.start() {
            pinchStatus = "Two-finger preview monitor active"
        }

        let mask: NSEvent.EventTypeMask = [.gesture, .magnify, .swipe, .scrollWheel]

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            Task { @MainActor in
                self?.handle(event)
            }
        }

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.handle(event)
            return event
        }

        trustRefreshTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refreshAccessibilityTrust(promptIfNeeded: false)
            }
        }
    }

    func stop() {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
        }

        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
        }

        trustRefreshTimer?.invalidate()
        trustRefreshTimer = nil
        multitouchMonitor.stop()
        globalMonitor = nil
        localMonitor = nil
        resetPreview()
    }

    func openAccessibilitySettings() {
        refreshAccessibilityTrust(promptIfNeeded: true)

        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func resetPinchThreshold() {
        pinchThreshold = Self.clampedPinchThreshold(Self.defaultPinchThreshold)
    }

    func resetGestureTuning() {
        pinchThreshold = Self.clampedPinchThreshold(Self.defaultPinchThreshold)
        swipeThreshold = Self.clampedSwipeThreshold(Self.defaultSwipeThreshold)
        actionCooldown = Self.clampedActionCooldown(Self.defaultActionCooldown)
    }

    private static func clampedPinchThreshold(_ value: Double) -> Double {
        min(max(value, minimumPinchThreshold), maximumPinchThreshold)
    }

    private static func clampedSwipeThreshold(_ value: Double) -> Double {
        min(max(value, minimumSwipeThreshold), maximumSwipeThreshold)
    }

    private static func clampedActionCooldown(_ value: Double) -> Double {
        min(max(value, minimumActionCooldown), maximumActionCooldown)
    }

    private static func storedBool(for key: String, defaultValue: Bool) -> Bool {
        guard UserDefaults.standard.object(forKey: key) != nil else { return defaultValue }
        return UserDefaults.standard.bool(forKey: key)
    }

    private func refreshAccessibilityTrust(promptIfNeeded: Bool) {
        let nextValue: Bool

        if promptIfNeeded {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            nextValue = AXIsProcessTrustedWithOptions(options)
        } else {
            nextValue = AXIsProcessTrusted()
        }

        if isAccessibilityTrusted != nextValue {
            isAccessibilityTrusted = nextValue
        }
    }

    private func handle(_ event: NSEvent) {
        guard isEnabled else {
            pointerStatus = "Gesture control paused"
            resetPreview()
            return
        }

        guard isAccessibilityTrusted else {
            pointerStatus = "Waiting for Accessibility access"
            resetPreview()
            return
        }

        guard !multitouchMonitor.isRunning else {
            return
        }

        guard let hit = hitTester.titleBarHitUnderPointer() else {
            pointerStatus = "Pointer outside title bar"
            resetEndedGestureIfNeeded(event)
            return
        }

        pointerStatus = hit.displayName

        switch event.type {
        case .gesture:
            handleTouchGesture(event, hit: hit)
        case .magnify:
            handleMagnify(event, hit: hit)
        case .swipe:
            handleSwipe(event, hit: hit)
        case .scrollWheel:
            handleScroll(event, hit: hit)
        default:
            break
        }
    }

    private func handleMagnify(_ event: NSEvent, hit: TitleBarHit) {
        if event.phase.contains(.began) {
            magnificationTotal = 0
        }

        magnificationTotal += event.magnification
        let threshold = CGFloat(pinchThreshold)
        updatePinchStatus(String(
            format: "Pinch %.4f / total %.4f / threshold %.4f",
            Double(event.magnification),
            Double(magnificationTotal),
            pinchThreshold
        ))

        if magnificationTotal <= -threshold {
            perform(.close, on: hit)
            magnificationTotal = 0
        } else if magnificationTotal >= threshold {
            perform(.fullscreen, on: hit)
            magnificationTotal = 0
        }

        resetEndedGestureIfNeeded(event)
    }

    private func handleTouchGesture(_ event: NSEvent, hit: TitleBarHit) {
        let activeTouches = Array(event.touches(matching: .any, in: nil).filter { touch in
            touch.phase != .ended && touch.phase != .cancelled
        })

        guard let distance = widestDistance(in: activeTouches) else {
            lastTouchDistance = nil
            return
        }

        if event.phase.contains(.began) {
            lastTouchDistance = distance
            touchPinchTotal = 0
            return
        }

        guard let lastTouchDistance else {
            self.lastTouchDistance = distance
            return
        }

        let delta = distance - lastTouchDistance
        self.lastTouchDistance = distance
        touchPinchTotal += delta

        let threshold = CGFloat(pinchThreshold)
        updatePinchStatus(String(
            format: "Touch pinch %.4f / total %.4f / threshold %.4f",
            Double(delta),
            Double(touchPinchTotal),
            pinchThreshold
        ))

        if touchPinchTotal <= -threshold {
            perform(.close, on: hit)
            touchPinchTotal = 0
        } else if touchPinchTotal >= threshold {
            perform(.fullscreen, on: hit)
            touchPinchTotal = 0
        }

        resetEndedGestureIfNeeded(event)
    }

    private func handleMultitouchGesture(_ event: MultitouchGestureEvent) {
        guard isEnabled else {
            resetPreview()
            return
        }

        guard isAccessibilityTrusted else {
            pointerStatus = "Waiting for Accessibility access"
            resetPreview()
            return
        }

        switch event.phase {
        case .began:
            beginPreviewGesture()
        case .changed:
            updatePreviewGesture(with: event)
        case .ended:
            commitPreviewGesture()
        }
    }

    private func beginPreviewGesture() {
        guard let hit = hitTester.titleBarHitUnderPointer() else {
            pointerStatus = "Pointer outside title bar"
            resetPreview()
            return
        }

        pendingHit = hit
        pendingAction = nil
        pointerStatus = hit.displayName
        previewStatus = "Two fingers detected"
        resetGestureTotals()

        if isHapticFeedbackEnabled && !didPulseForActiveGesture {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            didPulseForActiveGesture = true
        }

        GestureCursorController.shared.show(.holding)
    }

    private func updatePreviewGesture(with event: MultitouchGestureEvent) {
        guard let hit = pendingHit else {
            pointerStatus = "Pointer outside title bar"
            return
        }

        pointerStatus = hit.displayName
        let normalizedPinchDelta = -event.pinchDelta
        multitouchPinchTotal += normalizedPinchDelta
        horizontalSwipeTotal += (isHorizontalSwipeReversed ? -event.centroidDelta.width : event.centroidDelta.width) * Self.normalizedSwipeScale
        verticalSwipeTotal += (isVerticalSwipeReversed ? -event.centroidDelta.height : event.centroidDelta.height) * Self.normalizedSwipeScale

        let threshold = CGFloat(pinchThreshold)
        updatePinchStatus(String(
            format: "Preview pinch %.4f / h %.1f / v %.1f",
            Double(normalizedPinchDelta),
            Double(horizontalSwipeTotal),
            Double(verticalSwipeTotal)
        ))

        let nextAction = previewAction(pinchThreshold: threshold, swipeThreshold: CGFloat(swipeThreshold))
        pendingAction = nextAction
        previewStatus = nextAction.map { "Release to \($0.previewTitle)" } ?? "Move farther to choose an action"
        GestureCursorController.shared.show(nextAction?.cursorKind ?? .holding)
    }

    private func previewAction(pinchThreshold: CGFloat, swipeThreshold: CGFloat) -> WindowAction? {
        let candidates: [(WindowAction, CGFloat)] = [
            (.close, isCloseEnabled ? max(0, -multitouchPinchTotal / pinchThreshold) : 0),
            (.fullscreen, isFullscreenEnabled ? max(0, multitouchPinchTotal / pinchThreshold) : 0),
            (.minimize, isMinimizeEnabled ? max(0, -verticalSwipeTotal / swipeThreshold) : 0),
            (.maximize, isMaximizeEnabled ? max(0, verticalSwipeTotal / swipeThreshold) : 0),
            (.snapRight, isSnapEnabled ? max(0, horizontalSwipeTotal / swipeThreshold) : 0),
            (.snapLeft, isSnapEnabled ? max(0, -horizontalSwipeTotal / swipeThreshold) : 0)
        ]

        guard let winner = candidates.max(by: { $0.1 < $1.1 }), winner.1 >= 1 else {
            return nil
        }

        return winner.0
    }

    private func commitPreviewGesture() {
        guard let action = pendingAction, let hit = pendingHit else {
            resetPreview()
            previewStatus = "No action selected"
            return
        }

        perform(action, on: hit)
        resetPreview()
        previewStatus = "Committed \(action.previewTitle)"
    }

    private func resetPreview() {
        pendingAction = nil
        pendingHit = nil
        didPulseForActiveGesture = false
        previewStatus = "No pending action"
        GestureCursorController.shared.reset()
        resetGestureTotals()
    }

    private func handleSwipe(_ event: NSEvent, hit: TitleBarHit) {
        let verticalDelta = isVerticalSwipeReversed ? -event.deltaY : event.deltaY
        let horizontalDelta = isHorizontalSwipeReversed ? -event.deltaX : event.deltaX

        if isMinimizeEnabled && verticalDelta > 0.6 {
            perform(.minimize, on: hit)
        } else if isMaximizeEnabled && verticalDelta < -0.6 {
            perform(.maximize, on: hit)
        }

        if isSnapEnabled && horizontalDelta > 0.6 {
            perform(.snapRight, on: hit)
        } else if isSnapEnabled && horizontalDelta < -0.6 {
            perform(.snapLeft, on: hit)
        }
    }

    private func handleScroll(_ event: NSEvent, hit: TitleBarHit) {
        if event.phase.contains(.began) {
            verticalSwipeTotal = 0
            horizontalSwipeTotal = 0
        }

        let horizontalDelta = isHorizontalSwipeReversed ? -event.scrollingDeltaX : event.scrollingDeltaX
        let verticalDelta = isVerticalSwipeReversed ? -event.scrollingDeltaY : event.scrollingDeltaY
        let threshold = CGFloat(swipeThreshold)

        if abs(horizontalDelta) > abs(verticalDelta) {
            horizontalSwipeTotal += horizontalDelta
        } else {
            verticalSwipeTotal += verticalDelta
        }

        if isMinimizeEnabled && verticalSwipeTotal >= threshold {
            perform(.minimize, on: hit)
            verticalSwipeTotal = 0
        } else if isMaximizeEnabled && verticalSwipeTotal <= -threshold {
            perform(.maximize, on: hit)
            verticalSwipeTotal = 0
        }

        if isSnapEnabled && horizontalSwipeTotal >= threshold {
            perform(.snapRight, on: hit)
            horizontalSwipeTotal = 0
        } else if isSnapEnabled && horizontalSwipeTotal <= -threshold {
            perform(.snapLeft, on: hit)
            horizontalSwipeTotal = 0
        }

        resetEndedGestureIfNeeded(event)
    }

    private func perform(_ action: WindowAction, on hit: TitleBarHit) {
        guard Date() >= cooldownUntil else { return }
        guard isActionEnabled(action) else {
            lastAction = "\(action.disabledSummary) disabled"
            return
        }

        let result = actionController.perform(action, on: hit.window, animated: isWindowAnimationEnabled)
        cooldownUntil = Date().addingTimeInterval(actionCooldown)
        lastAction = "\(result.summary) \(hit.displayName)"

        if result.succeeded && isHapticFeedbackEnabled {
            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        }
    }

    private func resetEndedGestureIfNeeded(_ event: NSEvent) {
        if event.phase.contains(.ended) || event.phase.contains(.cancelled) || event.momentumPhase.contains(.ended) {
            resetGestureTotals()
        }
    }

    private func resetGestureTotals() {
        magnificationTotal = 0
        touchPinchTotal = 0
        multitouchPinchTotal = 0
        lastTouchDistance = nil
        verticalSwipeTotal = 0
        horizontalSwipeTotal = 0
    }

    private func isActionEnabled(_ action: WindowAction) -> Bool {
        switch action {
        case .close:
            isCloseEnabled
        case .minimize:
            isMinimizeEnabled
        case .fullscreen:
            isFullscreenEnabled
        case .maximize:
            isMaximizeEnabled
        case .snapLeft, .snapRight:
            isSnapEnabled
        }
    }

    private func updatePinchStatus(_ status: String) {
        let now = Date()
        guard now.timeIntervalSince(lastSignalUpdate) >= Self.signalUpdateInterval else { return }
        lastSignalUpdate = now
        pinchStatus = status
    }

private func widestDistance(in touches: [NSTouch]) -> CGFloat? {
        guard touches.count >= 2 else { return nil }

        var widestDistance: CGFloat = 0

        for firstIndex in touches.indices {
            for secondIndex in touches.indices where secondIndex > firstIndex {
                let first = touches[firstIndex].normalizedPosition
                let second = touches[secondIndex].normalizedPosition
                let distance = hypot(first.x - second.x, first.y - second.y)
                widestDistance = max(widestDistance, distance)
            }
        }

        return widestDistance
    }
}

private enum GestureCursorKind: Hashable {
    case holding
    case close
    case fullscreen
    case minimize
    case maximize
    case snapLeft
    case snapRight
}

private extension WindowAction {
    var previewTitle: String {
        switch self {
        case .close:
            "Close"
        case .minimize:
            "Minimize"
        case .fullscreen:
            "Fullscreen"
        case .maximize:
            "Maximize"
        case .snapLeft:
            "Snap Left"
        case .snapRight:
            "Snap Right"
        }
    }

    var cursorKind: GestureCursorKind {
        switch self {
        case .close:
            .close
        case .minimize:
            .minimize
        case .fullscreen:
            .fullscreen
        case .maximize:
            .maximize
        case .snapLeft:
            .snapLeft
        case .snapRight:
            .snapRight
        }
    }
}

private extension GestureCursorKind {
    var symbolName: String {
        switch self {
        case .holding:
            "hand.raised.fill"
        case .close:
            "xmark"
        case .fullscreen:
            "arrow.up.left.and.arrow.down.right"
        case .minimize:
            "minus"
        case .maximize:
            "rectangle.inset.filled"
        case .snapLeft:
            "rectangle.leadinghalf.inset.filled"
        case .snapRight:
            "rectangle.trailinghalf.inset.filled"
        }
    }

    var baseColor: NSColor {
        switch self {
        case .holding:
            NSColor.systemBlue
        case .close:
            NSColor.systemRed
        case .minimize:
            NSColor.systemYellow
        case .fullscreen:
            NSColor.systemGreen
        case .maximize:
            NSColor.systemBlue
        case .snapLeft:
            NSColor.systemPurple
        case .snapRight:
            NSColor.systemIndigo
        }
    }

    var fallbackCursor: NSCursor {
        switch self {
        case .holding:
            .openHand
        case .close:
            .crosshair
        case .fullscreen, .minimize, .maximize:
            .resizeUpDown
        case .snapLeft, .snapRight:
            .resizeLeftRight
        }
    }
}

@MainActor
private final class GestureCursorController {
    static let shared = GestureCursorController()

    private var currentKind: GestureCursorKind?
    private var cache: [GestureCursorKind: NSCursor] = [:]
    private lazy var indicatorWindow = GestureIndicatorWindow()

    private init() {}

    func show(_ kind: GestureCursorKind) {
        if currentKind != kind {
            currentKind = kind
            cursor(for: kind).set()
        }

        indicatorWindow.show(kind: kind, near: NSEvent.mouseLocation)
    }

    func reset() {
        guard currentKind != nil else { return }
        currentKind = nil
        indicatorWindow.hide()
        NSCursor.arrow.set()
    }

    private func cursor(for kind: GestureCursorKind) -> NSCursor {
        if let cached = cache[kind] {
            return cached
        }

        let cursor = makeCursor(for: kind)
        cache[kind] = cursor
        return cursor
    }

    private func makeCursor(for kind: GestureCursorKind) -> NSCursor {
        guard let symbol = NSImage(systemSymbolName: kind.symbolName, accessibilityDescription: nil) else {
            return kind.fallbackCursor
        }

        let size = NSSize(width: 42, height: 42)
        let image = NSImage(size: size)
        image.lockFocus()

        let baseRect = NSRect(x: 2, y: 2, width: 38, height: 38)
        let shadow = NSShadow()
        shadow.shadowColor = .black.withAlphaComponent(0.28)
        shadow.shadowBlurRadius = 7
        shadow.shadowOffset = NSSize(width: 0, height: -2)
        shadow.set()

        kind.baseColor.setFill()
        NSBezierPath(roundedRect: baseRect, xRadius: 11, yRadius: 11).fill()

        if let configuredSymbol = symbol.withSymbolConfiguration(.init(pointSize: 22, weight: .heavy)) {
            configuredSymbol.isTemplate = true
            NSColor.white.set()
            configuredSymbol.draw(
                in: NSRect(x: 10, y: 10, width: 22, height: 22),
                from: .zero,
                operation: .sourceOver,
                fraction: 1
            )
        }

        image.unlockFocus()
        return NSCursor(image: image, hotSpot: NSPoint(x: 21, y: 21))
    }
}

@MainActor
private final class GestureIndicatorWindow: NSPanel {
    private let indicatorView = GestureIndicatorView(frame: NSRect(x: 0, y: 0, width: 58, height: 58))

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 58, height: 58),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isFloatingPanel = true
        backgroundColor = .clear
        ignoresMouseEvents = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .transient, .ignoresCycle]
        contentView = indicatorView
    }

    func show(kind: GestureCursorKind, near mouseLocation: NSPoint) {
        indicatorView.kind = kind
        setFrameOrigin(origin(near: mouseLocation))

        if !isVisible {
            alphaValue = 0
            orderFrontRegardless()
            animator().alphaValue = 1
        }
    }

    func hide() {
        orderOut(nil)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    private func origin(near mouseLocation: NSPoint) -> NSPoint {
        let screen = NSScreen.screens.first { screen in
            screen.frame.contains(mouseLocation)
        } ?? NSScreen.main

        let visibleFrame = screen?.visibleFrame ?? NSScreen.screens.first?.visibleFrame ?? .zero
        let badgeSize = frame.size
        let padding: CGFloat = 10
        let preferredOrigins = [
            NSPoint(x: mouseLocation.x + 18, y: mouseLocation.y + 14),
            NSPoint(x: mouseLocation.x + 18, y: mouseLocation.y - badgeSize.height - 14),
            NSPoint(x: mouseLocation.x - badgeSize.width - 18, y: mouseLocation.y - badgeSize.height - 14),
            NSPoint(x: mouseLocation.x - badgeSize.width - 18, y: mouseLocation.y + 14)
        ]

        if let origin = preferredOrigins.first(where: { proposedOrigin in
            visibleFrame.insetBy(dx: padding, dy: padding).contains(NSPoint(
                x: proposedOrigin.x + badgeSize.width / 2,
                y: proposedOrigin.y + badgeSize.height / 2
            ))
        }) {
            return origin
        }

        return NSPoint(
            x: min(max(mouseLocation.x + 18, visibleFrame.minX + padding), visibleFrame.maxX - badgeSize.width - padding),
            y: min(max(mouseLocation.y - badgeSize.height - 14, visibleFrame.minY + padding), visibleFrame.maxY - badgeSize.height - padding)
        )
    }
}

private final class GestureIndicatorView: NSView {
    var kind: GestureCursorKind = .holding {
        didSet {
            needsDisplay = true
        }
    }

    override var isFlipped: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let badgeRect = bounds.insetBy(dx: 5, dy: 5)

        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = .black.withAlphaComponent(0.34)
        shadow.shadowBlurRadius = 14
        shadow.shadowOffset = NSSize(width: 0, height: -4)
        shadow.set()

        kind.baseColor.setFill()
        NSBezierPath(roundedRect: badgeRect, xRadius: 14, yRadius: 14).fill()
        NSGraphicsContext.restoreGraphicsState()

        NSColor.white.withAlphaComponent(0.22).setStroke()
        let highlightPath = NSBezierPath(roundedRect: badgeRect.insetBy(dx: 1, dy: 1), xRadius: 13, yRadius: 13)
        highlightPath.lineWidth = 1.2
        highlightPath.stroke()

        guard let symbol = NSImage(systemSymbolName: kind.symbolName, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 28, weight: .heavy))
        else {
            return
        }

        symbol.isTemplate = true
        NSColor.white.set()
        symbol.draw(
            in: badgeRect.insetBy(dx: 13, dy: 13),
            from: .zero,
            operation: .sourceOver,
            fraction: 1
        )
    }
}
