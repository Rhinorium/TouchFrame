//
//  MultitouchTrackpadMonitor.swift
//  TouchFrame
//
//  Created by James on 28/6/26.
//

import CoreGraphics
import Foundation

enum MultitouchGesturePhase {
    case began
    case changed
    case ended
}

struct MultitouchGestureEvent {
    let phase: MultitouchGesturePhase
    let pinchDelta: CGFloat
    let centroidDelta: CGSize
    let distance: CGFloat
    let centroid: CGPoint
}

final class MultitouchTrackpadMonitor {
    var onGesture: ((MultitouchGestureEvent) -> Void)?

    private typealias ContactFrameCallback = @convention(c) (Int32, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
    private typealias DeviceCreateList = @convention(c) () -> Unmanaged<CFArray>?
    private typealias RegisterContactFrameCallback = @convention(c) (UnsafeMutableRawPointer, ContactFrameCallback?) -> Void
    private typealias UnregisterContactFrameCallback = @convention(c) (UnsafeMutableRawPointer, ContactFrameCallback?) -> Void
    private typealias DeviceStart = @convention(c) (UnsafeMutableRawPointer, Int32) -> Int32
    private typealias DeviceStop = @convention(c) (UnsafeMutableRawPointer) -> Void

    private static weak var activeMonitor: MultitouchTrackpadMonitor?

    private var frameworkHandle: UnsafeMutableRawPointer?
    private var devices: [UnsafeMutableRawPointer] = []
    private var lastDistance: CGFloat?
    private var lastCentroid: CGPoint?
    private var isGestureActive = false

    private var createDeviceList: DeviceCreateList?
    private var registerCallback: RegisterContactFrameCallback?
    private var unregisterCallback: UnregisterContactFrameCallback?
    private var startDevice: DeviceStart?
    private var stopDevice: DeviceStop?

    private let fingerStride = 80
    private let normalizedXOffset = 32
    private let normalizedYOffset = 36

    var isRunning: Bool {
        !devices.isEmpty
    }

    @discardableResult
    func start() -> Bool {
        guard loadFramework() else { return false }
        guard let createDeviceList, let registerCallback, let startDevice else { return false }

        let deviceList = createDeviceList()?.takeRetainedValue() as? [AnyObject] ?? []
        guard !deviceList.isEmpty else { return false }

        Self.activeMonitor = self

        for device in deviceList {
            let devicePointer = Unmanaged.passUnretained(device).toOpaque()
            registerCallback(devicePointer, Self.contactFrameCallback)
            _ = startDevice(devicePointer, 0)
            devices.append(devicePointer)
        }

        return !devices.isEmpty
    }

    func stop() {
        guard !devices.isEmpty else { return }

        for device in devices {
            unregisterCallback?(device, Self.contactFrameCallback)
            stopDevice?(device)
        }

        devices.removeAll()
        resetGesture()

        if Self.activeMonitor === self {
            Self.activeMonitor = nil
        }
    }

    private func loadFramework() -> Bool {
        if frameworkHandle != nil { return true }

        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let handle = dlopen(path, RTLD_NOW) else { return false }

        frameworkHandle = handle
        createDeviceList = loadSymbol("MTDeviceCreateList", from: handle)
        registerCallback = loadSymbol("MTRegisterContactFrameCallback", from: handle)
        unregisterCallback = loadSymbol("MTUnregisterContactFrameCallback", from: handle)
        startDevice = loadSymbol("MTDeviceStart", from: handle)
        stopDevice = loadSymbol("MTDeviceStop", from: handle)

        return createDeviceList != nil && registerCallback != nil && startDevice != nil
    }

    private func loadSymbol<T>(_ name: String, from handle: UnsafeMutableRawPointer) -> T? {
        guard let symbol = dlsym(handle, name) else { return nil }
        return unsafeBitCast(symbol, to: T.self)
    }

    private static let contactFrameCallback: ContactFrameCallback = { _, fingers, fingerCount, _, _ in
        MultitouchTrackpadMonitor.activeMonitor?.handleContactFrame(fingers: fingers, fingerCount: Int(fingerCount))
        return 0
    }

    private func handleContactFrame(fingers: UnsafeMutableRawPointer?, fingerCount: Int) {
        guard fingerCount >= 2, let fingers else {
            if isGestureActive {
                onGesture?(MultitouchGestureEvent(
                    phase: .ended,
                    pinchDelta: 0,
                    centroidDelta: .zero,
                    distance: lastDistance ?? 0,
                    centroid: lastCentroid ?? .zero
                ))
            }

            resetGesture()
            return
        }

        let points = (0..<fingerCount).map { index in
            normalizedPoint(at: index, in: fingers)
        }

        let distance = widestDistance(in: points)
        let centroid = centroid(in: points)

        guard isGestureActive else {
            isGestureActive = true
            lastDistance = distance
            lastCentroid = centroid
            onGesture?(MultitouchGestureEvent(
                phase: .began,
                pinchDelta: 0,
                centroidDelta: .zero,
                distance: distance,
                centroid: centroid
            ))
            return
        }

        let pinchDelta = distance - (lastDistance ?? distance)
        let centroidDelta = CGSize(
            width: centroid.x - (lastCentroid?.x ?? centroid.x),
            height: centroid.y - (lastCentroid?.y ?? centroid.y)
        )

        lastDistance = distance
        lastCentroid = centroid

        guard abs(pinchDelta) > 0.0005 || abs(centroidDelta.width) > 0.0005 || abs(centroidDelta.height) > 0.0005 else {
            return
        }

        onGesture?(MultitouchGestureEvent(
            phase: .changed,
            pinchDelta: pinchDelta,
            centroidDelta: centroidDelta,
            distance: distance,
            centroid: centroid
        ))
    }

    private func resetGesture() {
        lastDistance = nil
        lastCentroid = nil
        isGestureActive = false
    }

    private func normalizedPoint(at index: Int, in fingers: UnsafeMutableRawPointer) -> CGPoint {
        let finger = fingers.advanced(by: fingerStride * index)
        let x = finger.advanced(by: normalizedXOffset).assumingMemoryBound(to: Float.self).pointee
        let y = finger.advanced(by: normalizedYOffset).assumingMemoryBound(to: Float.self).pointee

        return CGPoint(x: CGFloat(x), y: CGFloat(y))
    }

    private func centroid(in points: [CGPoint]) -> CGPoint {
        guard !points.isEmpty else { return .zero }

        let total = points.reduce(CGPoint.zero) { partialResult, point in
            CGPoint(x: partialResult.x + point.x, y: partialResult.y + point.y)
        }

        return CGPoint(x: total.x / CGFloat(points.count), y: total.y / CGFloat(points.count))
    }

    private func widestDistance(in points: [CGPoint]) -> CGFloat {
        var widestDistance: CGFloat = 0

        for firstIndex in points.indices {
            for secondIndex in points.indices where secondIndex > firstIndex {
                let first = points[firstIndex]
                let second = points[secondIndex]
                let distance = hypot(first.x - second.x, first.y - second.y)
                widestDistance = max(widestDistance, distance)
            }
        }

        return widestDistance
    }

    deinit {
        stop()
    }
}
