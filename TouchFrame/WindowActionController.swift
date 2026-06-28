//
//  WindowActionController.swift
//  TouchFrame
//
//  Created by James on 28/6/26.
//

import AppKit
import ApplicationServices

enum WindowAction {
    case close
    case minimize
    case fullscreen
    case maximize
    case snapLeft
    case snapRight

    var disabledSummary: String {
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
            "Snap left"
        case .snapRight:
            "Snap right"
        }
    }
}

struct WindowActionResult {
    let verb: String
    let succeeded: Bool
    let method: String?

    var summary: String {
        if succeeded {
            if let method {
                return "\(verb) via \(method)"
            }

            return verb
        }

        return "Could not \(verb.lowercased())"
    }
}

final class WindowActionController {
    private let fullScreenAttribute = "AXFullScreen"
    private var animationTokens: [pid_t: UUID] = [:]
    private let animationFrameInterval: TimeInterval = 1.0 / 120.0

    func perform(_ action: WindowAction, on window: AXUIElement, animated: Bool) -> WindowActionResult {
        let app = focus(window)

        switch action {
        case .close:
            if pressButton(kAXCloseButtonAttribute, in: window) {
                return WindowActionResult(verb: "Closed", succeeded: true, method: nil)
            }

            if let app, pressMenuItem(titled: ["Close Window", "Close"], in: app) {
                return WindowActionResult(verb: "Closed", succeeded: true, method: "menu")
            }

            let succeeded = sendShortcut(keyCode: 13, flags: .maskCommand)
            return WindowActionResult(verb: "Closed", succeeded: succeeded, method: succeeded ? "shortcut" : nil)

        case .minimize:
            if pressButton(kAXMinimizeButtonAttribute, in: window) {
                return WindowActionResult(verb: "Minimized", succeeded: true, method: nil)
            }

            if let app, pressMenuItem(titled: ["Minimize"], in: app) {
                return WindowActionResult(verb: "Minimized", succeeded: true, method: "menu")
            }

            let succeeded = sendShortcut(keyCode: 46, flags: .maskCommand)
            return WindowActionResult(verb: "Minimized", succeeded: succeeded, method: succeeded ? "shortcut" : nil)

        case .fullscreen:
            if toggleFullScreenAttribute(in: window) {
                return WindowActionResult(verb: "Fullscreen toggled", succeeded: true, method: nil)
            }

            if pressButton(kAXFullScreenButtonAttribute, in: window) {
                return WindowActionResult(verb: "Fullscreen toggled", succeeded: true, method: nil)
            }

            if pressButton(kAXZoomButtonAttribute, in: window) {
                return WindowActionResult(verb: "Fullscreen toggled", succeeded: true, method: "zoom button")
            }

            if let app, pressMenuItem(titled: ["Enter Full Screen", "Exit Full Screen", "Zoom"], in: app) {
                return WindowActionResult(verb: "Fullscreen toggled", succeeded: true, method: "menu")
            }

            let succeeded = sendShortcut(keyCode: 3, flags: [.maskCommand, .maskControl])
            return WindowActionResult(verb: "Fullscreen toggled", succeeded: succeeded, method: succeeded ? "shortcut" : nil)

        case .maximize:
            let succeeded = place(window, in: .maximize, animated: animated)
            return WindowActionResult(verb: "Maximized", succeeded: succeeded, method: nil)

        case .snapLeft:
            let succeeded = place(window, in: .leftHalf, animated: animated)
            return WindowActionResult(verb: "Snapped left", succeeded: succeeded, method: nil)

        case .snapRight:
            let succeeded = place(window, in: .rightHalf, animated: animated)
            return WindowActionResult(verb: "Snapped right", succeeded: succeeded, method: nil)
        }
    }

    private func focus(_ window: AXUIElement) -> AXUIElement? {
        var processIdentifier = pid_t()

        if AXUIElementGetPid(window, &processIdentifier) == .success {
            let app = AXUIElementCreateApplication(processIdentifier)
            AXUIElementSetAttributeValue(app, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
            AXUIElementSetAttributeValue(app, kAXFocusedWindowAttribute as CFString, window)
            AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
            AXUIElementSetAttributeValue(window, kAXFocusedAttribute as CFString, kCFBooleanTrue)
            NSRunningApplication(processIdentifier: processIdentifier)?.activate(options: [])
            AXUIElementPerformAction(window, kAXRaiseAction as CFString)
            return app
        }

        AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        return nil
    }

    private func toggleFullScreenAttribute(in window: AXUIElement) -> Bool {
        var value: CFTypeRef?
        var isFullScreen = false

        if
            AXUIElementCopyAttributeValue(window, fullScreenAttribute as CFString, &value) == .success,
            let value,
            CFGetTypeID(value) == CFBooleanGetTypeID()
        {
            isFullScreen = CFBooleanGetValue((value as! CFBoolean))
        }

        let nextValue = NSNumber(value: !isFullScreen)
        return AXUIElementSetAttributeValue(window, fullScreenAttribute as CFString, nextValue) == .success
    }

    private enum Placement {
        case maximize
        case leftHalf
        case rightHalf
    }

    private func place(_ window: AXUIElement, in placement: Placement, animated: Bool) -> Bool {
        guard let visibleFrame = visibleFrameForWindow(window) else { return false }
        let startingFrame = frame(of: window)

        let targetFrame: CGRect

        switch placement {
        case .maximize:
            targetFrame = visibleFrame
        case .leftHalf:
            targetFrame = CGRect(
                x: visibleFrame.minX,
                y: visibleFrame.minY,
                width: floor(visibleFrame.width / 2),
                height: visibleFrame.height
            )
        case .rightHalf:
            let width = floor(visibleFrame.width / 2)
            targetFrame = CGRect(
                x: visibleFrame.maxX - width,
                y: visibleFrame.minY,
                width: width,
                height: visibleFrame.height
            )
        }

        if animated, let startingFrame {
            animate(window, from: startingFrame, to: targetFrame, placement: placement)
            return true
        }

        return setFrame(targetFrame, for: window)
    }

    private func visibleFrameForWindow(_ window: AXUIElement) -> CGRect? {
        guard
            let origin = pointAttribute(kAXPositionAttribute, from: window),
            let size = sizeAttribute(kAXSizeAttribute, from: window)
        else {
            return NSScreen.main.map { axVisibleFrame(for: $0) }
        }

        let center = CGPoint(x: origin.x + (size.width / 2), y: origin.y + (size.height / 2))
        let visibleFrames = NSScreen.screens.map { axVisibleFrame(for: $0) }

        return visibleFrames.first { $0.contains(center) } ?? visibleFrames.first
    }

    private func axVisibleFrame(for screen: NSScreen) -> CGRect {
        let screenUnion = NSScreen.screens.reduce(CGRect.null) { partialResult, screen in
            partialResult.union(screen.frame)
        }
        let visibleFrame = screen.visibleFrame

        return CGRect(
            x: visibleFrame.minX,
            y: screenUnion.maxY - visibleFrame.maxY,
            width: visibleFrame.width,
            height: visibleFrame.height
        )
    }

    private func setFrame(_ frame: CGRect, for window: AXUIElement) -> Bool {
        assert(Thread.isMainThread)

        var origin = frame.origin
        var size = frame.size

        guard
            let originValue = AXValueCreate(.cgPoint, &origin),
            let sizeValue = AXValueCreate(.cgSize, &size)
        else {
            return false
        }

        let positionResult = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, originValue)
        let sizeResult = AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)

        return positionResult == .success && sizeResult == .success
    }

    private func frame(of window: AXUIElement) -> CGRect? {
        guard
            let origin = pointAttribute(kAXPositionAttribute, from: window),
            let size = sizeAttribute(kAXSizeAttribute, from: window)
        else {
            return nil
        }

        return CGRect(origin: origin, size: size)
    }

    private func animate(_ window: AXUIElement, from startingFrame: CGRect, to targetFrame: CGRect, placement: Placement) {
        let pullFrame = pullFrame(from: startingFrame, toward: targetFrame, placement: placement)
        let frames = interpolatedFrames(from: startingFrame, to: pullFrame, steps: 8)
            + interpolatedFrames(from: pullFrame, to: targetFrame, steps: 22)

        var processIdentifier = pid_t()
        AXUIElementGetPid(window, &processIdentifier)

        let token = UUID()
        animationTokens[processIdentifier] = token
        animate(window, frames: frames, index: 0, token: token, processIdentifier: processIdentifier)
    }

    private func animate(_ window: AXUIElement, frames: [CGRect], index: Int, token: UUID, processIdentifier: pid_t) {
        guard index < frames.count else {
            if animationTokens[processIdentifier] == token {
                animationTokens[processIdentifier] = nil
            }
            return
        }

        guard animationTokens[processIdentifier] == token else { return }

        _ = setFrame(frames[index], for: window)

        DispatchQueue.main.asyncAfter(deadline: .now() + animationFrameInterval) { [weak self] in
            self?.animate(window, frames: frames, index: index + 1, token: token, processIdentifier: processIdentifier)
        }
    }

    private func pullFrame(from startingFrame: CGRect, toward targetFrame: CGRect, placement: Placement) -> CGRect {
        switch placement {
        case .leftHalf, .rightHalf:
            let directionalPull = (targetFrame.midX - startingFrame.midX) * 0.28
            return startingFrame.offsetBy(dx: directionalPull, dy: 0)
        case .maximize:
            return CGRect(
                x: startingFrame.midX - (startingFrame.width * 0.54),
                y: startingFrame.midY - (startingFrame.height * 0.54),
                width: startingFrame.width * 1.08,
                height: startingFrame.height * 1.08
            )
        }
    }

    private func interpolatedFrames(from start: CGRect, to end: CGRect, steps: Int) -> [CGRect] {
        guard steps > 0 else { return [] }

        return (1...steps).map { step in
            let progress = easeOut(Double(step) / Double(steps))
            return CGRect(
                x: interpolate(start.minX, end.minX, progress: progress),
                y: interpolate(start.minY, end.minY, progress: progress),
                width: interpolate(start.width, end.width, progress: progress),
                height: interpolate(start.height, end.height, progress: progress)
            )
        }
    }

    private func easeOut(_ progress: Double) -> Double {
        let eased = 1 - pow(1 - progress, 3)
        return min(1, max(0, eased))
    }

    private func interpolate(_ start: CGFloat, _ end: CGFloat, progress: Double) -> CGFloat {
        start + ((end - start) * CGFloat(progress))
    }

    @discardableResult
    private func pressButton(_ attribute: String, in window: AXUIElement) -> Bool {
        var value: CFTypeRef?
        guard
            AXUIElementCopyAttributeValue(window, attribute as CFString, &value) == .success,
            let value,
            CFGetTypeID(value) == AXUIElementGetTypeID()
        else {
            return false
        }

        let button = value as! AXUIElement
        return AXUIElementPerformAction(button, kAXPressAction as CFString) == .success
    }

    private func pressMenuItem(titled titles: [String], in app: AXUIElement) -> Bool {
        guard
            let menuBar = elementAttribute(kAXMenuBarAttribute, from: app),
            let menuItem = findMenuItem(titled: titles, in: menuBar)
        else {
            return false
        }

        return AXUIElementPerformAction(menuItem, kAXPressAction as CFString) == .success
    }

    private func findMenuItem(titled titles: [String], in element: AXUIElement) -> AXUIElement? {
        if
            stringAttribute(kAXRoleAttribute, from: element) == kAXMenuItemRole as String,
            let title = stringAttribute(kAXTitleAttribute, from: element),
            titles.contains(title),
            isEnabled(element)
        {
            return element
        }

        for child in children(of: element) {
            if let match = findMenuItem(titled: titles, in: child) {
                return match
            }
        }

        return nil
    }

    private func isEnabled(_ element: AXUIElement) -> Bool {
        var value: CFTypeRef?

        guard
            AXUIElementCopyAttributeValue(element, kAXEnabledAttribute as CFString, &value) == .success,
            let value,
            CFGetTypeID(value) == CFBooleanGetTypeID()
        else {
            return true
        }

        return CFBooleanGetValue((value as! CFBoolean))
    }

    private func children(of element: AXUIElement) -> [AXUIElement] {
        var value: CFTypeRef?

        guard
            AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &value) == .success,
            let value,
            CFGetTypeID(value) == CFArrayGetTypeID()
        else {
            return []
        }

        return (value as! [AXUIElement])
    }

    private func stringAttribute(_ attribute: String, from element: AXUIElement) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as? String
    }

    private func elementAttribute(_ attribute: String, from element: AXUIElement) -> AXUIElement? {
        var value: CFTypeRef?
        guard
            AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
            let value,
            CFGetTypeID(value) == AXUIElementGetTypeID()
        else {
            return nil
        }

        return (value as! AXUIElement)
    }

    private func pointAttribute(_ attribute: String, from element: AXUIElement) -> CGPoint? {
        var value: CFTypeRef?
        guard
            AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
            let value,
            CFGetTypeID(value) == AXValueGetTypeID()
        else {
            return nil
        }

        let axValue = value as! AXValue
        var point = CGPoint.zero
        guard AXValueGetValue(axValue, .cgPoint, &point) else { return nil }
        return point
    }

    private func sizeAttribute(_ attribute: String, from element: AXUIElement) -> CGSize? {
        var value: CFTypeRef?
        guard
            AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
            let value,
            CFGetTypeID(value) == AXValueGetTypeID()
        else {
            return nil
        }

        let axValue = value as! AXValue
        var size = CGSize.zero
        guard AXValueGetValue(axValue, .cgSize, &size) else { return nil }
        return size
    }

    private func sendShortcut(keyCode: CGKeyCode, flags: CGEventFlags) -> Bool {
        guard
            let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true),
            let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false)
        else {
            return false
        }

        keyDown.flags = flags
        keyUp.flags = flags
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
        return true
    }
}
