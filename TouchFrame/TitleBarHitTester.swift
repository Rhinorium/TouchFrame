//
//  TitleBarHitTester.swift
//  TouchFrame
//
//  Created by James on 28/6/26.
//

import AppKit
import ApplicationServices

struct TitleBarHit {
    let window: AXUIElement
    let appName: String
    let windowTitle: String?

    var displayName: String {
        if let windowTitle, !windowTitle.isEmpty {
            return "\(appName) - \(windowTitle)"
        }

        return appName
    }
}

final class TitleBarHitTester {
    private let systemWideElement = AXUIElementCreateSystemWide()
    private let titleBarRole = "AXTitleBar"
    private let titleBarHeight: CGFloat = 44
    private let maxAncestorDepth = 12

    func titleBarHitUnderPointer() -> TitleBarHit? {
        guard let pointer = CGEvent(source: nil)?.location else { return nil }

        var hoveredElement: AXUIElement?
        let copyResult = AXUIElementCopyElementAtPosition(
            systemWideElement,
            Float(pointer.x),
            Float(pointer.y),
            &hoveredElement
        )

        guard copyResult == .success, let hoveredElement else { return nil }
        guard let window = windowElement(containing: hoveredElement) else { return nil }
        guard isTitleBarElement(hoveredElement) || isPoint(pointer, inTopBarOf: window) else { return nil }

        return TitleBarHit(
            window: window,
            appName: appName(for: window) ?? "Window",
            windowTitle: stringAttribute(kAXTitleAttribute, from: window)
        )
    }

    private func windowElement(containing element: AXUIElement) -> AXUIElement? {
        if stringAttribute(kAXRoleAttribute, from: element) == kAXWindowRole as String {
            return element
        }

        if let window = elementAttribute(kAXWindowAttribute, from: element) {
            return window
        }

        var current = element

        for _ in 0..<maxAncestorDepth {
            guard let parent = elementAttribute(kAXParentAttribute, from: current) else { break }

            if stringAttribute(kAXRoleAttribute, from: parent) == kAXWindowRole as String {
                return parent
            }

            current = parent
        }

        return nil
    }

    private func isTitleBarElement(_ element: AXUIElement) -> Bool {
        var current = element

        for _ in 0..<maxAncestorDepth {
            let role = stringAttribute(kAXRoleAttribute, from: current)

            if role == titleBarRole {
                return true
            }

            guard let parent = elementAttribute(kAXParentAttribute, from: current) else { break }
            current = parent
        }

        return false
    }

    private func isPoint(_ point: CGPoint, inTopBarOf window: AXUIElement) -> Bool {
        guard
            let origin = pointAttribute(kAXPositionAttribute, from: window),
            let size = sizeAttribute(kAXSizeAttribute, from: window)
        else {
            return false
        }

        let windowFrame = CGRect(origin: origin, size: size)
        let topBarFrame = CGRect(
            x: windowFrame.minX,
            y: windowFrame.minY,
            width: windowFrame.width,
            height: min(titleBarHeight, windowFrame.height)
        )

        return topBarFrame.insetBy(dx: -2, dy: -2).contains(point)
    }

    private func appName(for element: AXUIElement) -> String? {
        var processIdentifier = pid_t()

        guard AXUIElementGetPid(element, &processIdentifier) == .success else {
            return nil
        }

        return NSRunningApplication(processIdentifier: processIdentifier)?.localizedName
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
}
