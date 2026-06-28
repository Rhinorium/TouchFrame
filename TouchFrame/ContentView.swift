//
//  ContentView.swift
//  TouchFrame
//
//  Created by James on 28/6/26.
//

import AppKit
import SwiftUI

struct ContentView: View {
    @ObservedObject var gestureMonitor: GestureMonitor
    @ObservedObject var loginItemController: LoginItemController
    @AppStorage("hasSeenTutorial") private var hasSeenTutorial = false
    @State private var isTutorialPresented = false
    @State private var selectedSection: AppSection = .general

    var body: some View {
        ZStack {
            appBackground

            HStack(spacing: 0) {
                AppSidebar(selection: $selectedSection, gestureMonitor: gestureMonitor)
                    .frame(width: 310)

                Rectangle()
                    .fill(Color.white.opacity(0.07))
                    .frame(width: 1)

                AppSectionPane(
                    section: selectedSection,
                    gestureMonitor: gestureMonitor,
                    loginItemController: loginItemController
                ) {
                    isTutorialPresented = true
                }
            }
        }
        .frame(minWidth: 1040, idealWidth: 1120, minHeight: 700, idealHeight: 760)
        .preferredColorScheme(.dark)
        .background(WindowAppearanceConfigurator(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled))
        .onAppear(perform: showTutorialIfNeeded)
        .sheet(isPresented: $isTutorialPresented, onDismiss: {
            hasSeenTutorial = true
        }) {
            TutorialView {
                hasSeenTutorial = true
                isTutorialPresented = false
            }
        }
    }

    @ViewBuilder
    private var appBackground: some View {
        if gestureMonitor.isLiquidGlassEnabled {
            LiquidGlassBackground()
                .ignoresSafeArea()
        } else {
            LinearGradient(
                colors: [
                    Color(red: 0.038, green: 0.039, blue: 0.044),
                    Color(red: 0.055, green: 0.053, blue: 0.061)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
                .ignoresSafeArea()
        }
    }

    private func showTutorialIfNeeded() {
        guard !hasSeenTutorial else { return }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            guard NSApp.isActive else { return }
            guard NSApp.windows.contains(where: { window in
                window.isVisible && !window.isKind(of: NSPanel.self)
            }) else { return }

            isTutorialPresented = true
        }
    }
}

private enum AppSection: String, CaseIterable {
    case general = "General"
    case gestures = "Gestures"
    case sensitivity = "Sensitivity"
    case motion = "Motion"
    case appearance = "Appearance"
    case advanced = "Advanced"
    case tutorial = "Tutorial"

    var symbol: String {
        switch self {
        case .general:
            "gearshape.fill"
        case .gestures:
            "hand.draw.fill"
        case .sensitivity:
            "slider.horizontal.3"
        case .motion:
            "rectangle.2.swap"
        case .appearance:
            "sparkles"
        case .advanced:
            "wrench.and.screwdriver.fill"
        case .tutorial:
            "play.rectangle.fill"
        }
    }
}

private struct AppSidebar: View {
    @Binding var selection: AppSection
    @ObservedObject var gestureMonitor: GestureMonitor

    private let primarySections: [AppSection] = [.general, .gestures, .sensitivity, .motion, .appearance, .advanced]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
                .frame(height: 54)

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17, weight: .medium))

                Text("Search settings...")
                    .font(.system(size: 17, weight: .medium))

                Spacer()
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
            }

            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.blue.opacity(0.95), Color.purple.opacity(0.75)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    Image(systemName: "rectangle.on.rectangle.angled")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 2) {
                    Text("TouchFrame")
                        .font(.system(size: 18, weight: .semibold))

                    Text("Touchpad window control")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 6)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(primarySections, id: \.self) { section in
                    SidebarRow(section: section, isSelected: selection == section) {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.88)) {
                            selection = section
                        }
                    }
                }
            }

            Divider()
                .overlay(Color.white.opacity(0.08))

            SidebarRow(section: .tutorial, isSelected: selection == .tutorial) {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.88)) {
                    selection = .tutorial
                }
            }

            Spacer()

            HStack {
                Label("Enabled", systemImage: gestureMonitor.isEnabled ? "checkmark.circle.fill" : "pause.circle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(gestureMonitor.isEnabled ? .green : .secondary)

                Spacer()

                Toggle("Enabled", isOn: $gestureMonitor.isEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            .padding(12)
            .background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 20)
        .background {
            Color.white.opacity(0.045)
                .overlay(alignment: .topTrailing) {
                    LinearGradient(
                        colors: [Color.white.opacity(0.08), Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(width: 1)
                }
        }
    }
}

private struct SidebarRow: View {
    let section: AppSection
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: section.symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(isSelected ? .white : .secondary)
                    .frame(width: 28, height: 28)
                    .background(
                        (isSelected ? Color.white.opacity(0.16) : Color.white.opacity(0.07)),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )

                Text(section.rawValue)
                    .font(.system(size: 17, weight: .semibold))

                Spacer()
            }
            .foregroundStyle(isSelected ? .primary : .secondary)
            .padding(.horizontal, 10)
            .frame(height: 44)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.white.opacity(0.13))
                }
            }
        }
        .buttonStyle(.plain)
    }
}

private struct AppSectionPane: View {
    let section: AppSection
    @ObservedObject var gestureMonitor: GestureMonitor
    @ObservedObject var loginItemController: LoginItemController
    let onPlayTutorial: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: section.symbol)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 34, height: 34)
                    .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                Text(section.rawValue)
                    .font(.system(size: 24, weight: .semibold))

                Spacer()

                if section != .tutorial {
                    Toggle("Enabled", isOn: $gestureMonitor.isEnabled)
                        .toggleStyle(.switch)
                }
            }
            .padding(.top, 30)

            ScrollView {
                Group {
                    switch section {
                    case .general:
                        GeneralSettingsPane(
                            gestureMonitor: gestureMonitor,
                            loginItemController: loginItemController,
                            onPlayTutorial: onPlayTutorial
                        )
                    case .gestures:
                        GestureDashboard(gestureMonitor: gestureMonitor)
                    case .sensitivity:
                        SensitivitySettingsPane(gestureMonitor: gestureMonitor)
                    case .motion:
                        MotionSettingsPane(gestureMonitor: gestureMonitor)
                    case .appearance:
                        AppearanceSettingsPane(gestureMonitor: gestureMonitor)
                    case .advanced:
                        AdvancedSettingsPane(gestureMonitor: gestureMonitor)
                    case .tutorial:
                        TutorialSettingsPane(onPlayTutorial: onPlayTutorial)
                    }
                }
                .padding(.bottom, 30)
            }
            .scrollIndicators(.visible)
        }
        .padding(.horizontal, 24)
    }
}

private struct GeneralSettingsPane: View {
    @ObservedObject var gestureMonitor: GestureMonitor
    @ObservedObject var loginItemController: LoginItemController
    let onPlayTutorial: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(spacing: 0) {
                SettingToggleRow(
                    title: "Enable gesture control",
                    subtitle: "Listen for gestures only when the pointer is over a window title bar.",
                    isOn: $gestureMonitor.isEnabled
                )
                .padding(.vertical, 2)

                Divider().overlay(Color.white.opacity(0.07))

                SettingToggleRow(
                    title: "Open at Login",
                    subtitle: "Start TouchFrame automatically when you sign in.",
                    isOn: $loginItemController.isEnabled
                )
                .padding(.vertical, 14)

                if let errorMessage = loginItemController.errorMessage {
                    Text(errorMessage)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 12)
                }

                Divider().overlay(Color.white.opacity(0.07))

                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Accessibility")
                            .font(.system(size: 15, weight: .semibold))

                        Text(gestureMonitor.accessibilityStatus.title)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button {
                        gestureMonitor.openAccessibilitySettings()
                    } label: {
                        Label("Privacy Settings", systemImage: "lock.shield")
                    }
                    .disabled(gestureMonitor.isAccessibilityTrusted)
                }
                .padding(.top, 14)
            }
            .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)

            HStack(spacing: 14) {
                StatusTile(
                    title: "Pointer",
                    value: gestureMonitor.pointerStatus,
                    symbol: "cursorarrow.motionlines",
                    color: .blue,
                    usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled
                )

                StatusTile(
                    title: "Preview",
                    value: gestureMonitor.previewStatus,
                    symbol: "cursorarrow.click.2",
                    color: .purple,
                    usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled
                )
            }

            VStack(alignment: .leading, spacing: 13) {
                SectionHeader(title: "Live Signal", symbol: "dot.radiowaves.left.and.right")

                Text(gestureMonitor.pinchStatus)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                Divider().overlay(Color.white.opacity(0.07))

                Text(gestureMonitor.lastAction)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
            }
            .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)

            Button {
                onPlayTutorial()
            } label: {
                Label("Replay Tutorial", systemImage: "play.rectangle")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

private struct SensitivitySettingsPane: View {
    @ObservedObject var gestureMonitor: GestureMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    SectionHeader(title: "Thresholds", symbol: "slider.horizontal.3")

                    Spacer()

                    Button {
                        gestureMonitor.resetGestureTuning()
                    } label: {
                        Label("Reset", systemImage: "arrow.counterclockwise")
                    }
                }

                SettingSlider(
                    title: "Pinch threshold",
                    valueText: String(format: "%.3f", gestureMonitor.pinchThreshold),
                    value: $gestureMonitor.pinchThreshold,
                    range: GestureMonitor.minimumPinchThreshold...GestureMonitor.maximumPinchThreshold,
                    minimumLabel: "Light",
                    maximumLabel: "Firm"
                )

                SettingSlider(
                    title: "Swipe threshold",
                    valueText: String(format: "%.0f", gestureMonitor.swipeThreshold),
                    value: $gestureMonitor.swipeThreshold,
                    range: GestureMonitor.minimumSwipeThreshold...GestureMonitor.maximumSwipeThreshold,
                    minimumLabel: "Short",
                    maximumLabel: "Long"
                )

                SettingSlider(
                    title: "Action cooldown",
                    valueText: String(format: "%.2fs", gestureMonitor.actionCooldown),
                    value: $gestureMonitor.actionCooldown,
                    range: GestureMonitor.minimumActionCooldown...GestureMonitor.maximumActionCooldown,
                    minimumLabel: "Fast",
                    maximumLabel: "Calm"
                )
            }
            .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)

            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Direction", symbol: "arrow.left.and.right")

                SettingToggleRow(
                    title: "Reverse vertical swipes",
                    subtitle: "Swap minimize and maximize direction.",
                    isOn: $gestureMonitor.isVerticalSwipeReversed
                )

                SettingToggleRow(
                    title: "Reverse horizontal swipes",
                    subtitle: "Swap left and right half snapping.",
                    isOn: $gestureMonitor.isHorizontalSwipeReversed
                )
            }
            .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)
        }
    }
}

private struct MotionSettingsPane: View {
    @ObservedObject var gestureMonitor: GestureMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Feedback", symbol: "waveform.path.ecg")

                SettingToggleRow(
                    title: "Trackpad haptics",
                    subtitle: "Pulse once when two fingers are detected, then again after a successful action.",
                    isOn: $gestureMonitor.isHapticFeedbackEnabled
                )

                SettingToggleRow(
                    title: "Animated window movement",
                    subtitle: "Use the drag-then-expand motion for maximize and half-screen snap.",
                    isOn: $gestureMonitor.isWindowAnimationEnabled
                )
            }
            .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)

            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Commit Model", symbol: "hand.tap")

                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "cursorarrow.click.badge.clock")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 36, height: 36)
                        .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                    VStack(alignment: .leading, spacing: 5) {
                        Text("Preview first, release to act")
                            .font(.system(size: 15, weight: .semibold))

                        Text("Two-finger gestures now choose a pending action while your fingers are down. The window changes only after you lift your fingers.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)
        }
    }
}

private struct AppearanceSettingsPane: View {
    @ObservedObject var gestureMonitor: GestureMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 0) {
                SettingToggleRow(
                    title: "Liquid glass",
                    subtitle: "Use the translucent glass window treatment. Off by default for stability.",
                    isOn: $gestureMonitor.isLiquidGlassEnabled
                )
                .padding(.bottom, 12)

                Divider().overlay(Color.white.opacity(0.07))

                HStack(spacing: 16) {
                    WindowModeCard(title: "Dark Compact", isSelected: !gestureMonitor.isLiquidGlassEnabled, colors: [.gray.opacity(0.25), .black.opacity(0.7)])
                    WindowModeCard(title: "Liquid Glass", isSelected: gestureMonitor.isLiquidGlassEnabled, colors: [.blue.opacity(0.9), .purple.opacity(0.7)])
                }
                .padding(.top, 16)
            }
            .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)
        }
    }
}

private struct AdvancedSettingsPane: View {
    @ObservedObject var gestureMonitor: GestureMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Actions", symbol: "wand.and.sparkles")

                SettingToggleRow(title: "Pinch in closes windows", subtitle: "Close the title-bar window after release.", isOn: $gestureMonitor.isCloseEnabled)
                SettingToggleRow(title: "Swipe down minimizes", subtitle: "Hide the title-bar window to the Dock after release.", isOn: $gestureMonitor.isMinimizeEnabled)
                SettingToggleRow(title: "Swipe up maximizes", subtitle: "Fill the current desktop without entering fullscreen.", isOn: $gestureMonitor.isMaximizeEnabled)
                SettingToggleRow(title: "Swipe left/right snaps", subtitle: "Move the window to the left or right half of the screen.", isOn: $gestureMonitor.isSnapEnabled)
                SettingToggleRow(title: "Pinch out fullscreen", subtitle: "Enter or exit native fullscreen where supported.", isOn: $gestureMonitor.isFullscreenEnabled)
            }
            .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)

            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Diagnostics", symbol: "stethoscope")

                Text(gestureMonitor.previewStatus)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                Text(gestureMonitor.pinchStatus)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)
        }
    }
}

private struct TutorialSettingsPane: View {
    let onPlayTutorial: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "Quick Start", symbol: "play.rectangle")

                Text("Replay the interactive gesture tutorial anytime.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)

                Button {
                    onPlayTutorial()
                } label: {
                    Label("Play Tutorial", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .appCard(usesLiquidGlass: false)

            VStack(alignment: .leading, spacing: 11) {
                GestureRuleRow(symbol: "hand.raised.fill", gesture: "Two fingers down", action: "Preview")
                GestureRuleRow(symbol: "cursorarrow.click.2", gesture: "Adjust motion", action: "Choose action")
                GestureRuleRow(symbol: "hand.tap.fill", gesture: "Lift fingers", action: "Commit")
            }
            .appCard(usesLiquidGlass: false)
        }
    }
}

private struct WindowModeCard: View {
    let title: String
    let isSelected: Bool
    let colors: [Color]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: colors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(alignment: .bottomTrailing) {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color.black.opacity(0.33))
                        .frame(width: 80, height: 20)
                        .padding(12)
                }
                .frame(height: 112)

            HStack {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))

                Spacer()

                if isSelected {
                    Text("Selected")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.12), in: Capsule())
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private enum AppTab: String, CaseIterable {
    case gestures = "Gestures"
    case settings = "Settings"

    var symbol: String {
        switch self {
        case .gestures:
            "hand.draw"
        case .settings:
            "slider.horizontal.3"
        }
    }
}

private struct AppTabPicker: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 3) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                        selection = tab
                    }
                } label: {
                    Label(tab.rawValue, systemImage: tab.symbol)
                        .labelStyle(.titleAndIcon)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .frame(minWidth: 116)
                        .background {
                            if selection == tab {
                                Capsule()
                                    .fill(.regularMaterial)
                                    .overlay {
                                        Capsule()
                                            .strokeBorder(.white.opacity(0.28), lineWidth: 1)
                                    }
                            }
                        }
                }
                .buttonStyle(.plain)
                .foregroundStyle(selection == tab ? .primary : .secondary)
            }
        }
        .padding(4)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay {
            Capsule()
                .strokeBorder(.white.opacity(0.20), lineWidth: 1)
        }
    }
}

private struct GestureDashboard: View {
    @ObservedObject var gestureMonitor: GestureMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                StatusTile(
                    title: "Access",
                    value: gestureMonitor.accessibilityStatus.title,
                    symbol: gestureMonitor.accessibilityStatus.symbol,
                    color: gestureMonitor.accessibilityStatus.color,
                    usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled
                )

                StatusTile(
                    title: "Pointer",
                    value: gestureMonitor.pointerStatus,
                    symbol: "cursorarrow.motionlines",
                    color: .blue,
                    usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled
                )
            }

            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "Gesture Map", symbol: "sparkle.magnifyingglass")

                    VStack(spacing: 11) {
                        GestureRuleRow(symbol: "arrow.down.right.and.arrow.up.left", gesture: "Pinch in", action: "Close")
                        GestureRuleRow(symbol: "arrow.down", gesture: "Swipe down", action: "Minimize")
                        GestureRuleRow(symbol: "arrow.up", gesture: "Swipe up", action: "Maximize")
                        GestureRuleRow(symbol: "arrow.left.and.right", gesture: "Swipe left/right", action: "Snap half")
                        GestureRuleRow(symbol: "arrow.up.left.and.arrow.down.right", gesture: "Pinch out", action: "Fullscreen")
                    }
                }
                .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)

                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Signal", systemImage: "waveform.path.ecg")
                            .font(.headline)

                        Text(gestureMonitor.pinchStatus)
                            .font(.system(.body, design: .monospaced))
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(.secondary)

                        Divider()

                        Text(gestureMonitor.previewStatus)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1)
                            .foregroundStyle(.primary)

                        Divider()

                        Text(gestureMonitor.lastAction)
                            .font(.caption)
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .foregroundStyle(.secondary)
                    }
                    .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)

                    Button {
                        gestureMonitor.openAccessibilitySettings()
                    } label: {
                        Label("Privacy Settings", systemImage: "lock.shield")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(gestureMonitor.isAccessibilityTrusted)
                }
                .frame(width: 360)
            }
        }
        .padding(.top, 10)
    }
}

private struct SettingsDashboard: View {
    @ObservedObject var gestureMonitor: GestureMonitor
    let onPlayTutorial: () -> Void

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [
                GridItem(.flexible(minimum: 360), spacing: 14),
                GridItem(.flexible(minimum: 360), spacing: 14)
            ], alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 14) {
                    setupSection
                    sensitivitySection
                    motionSection
                }

                VStack(alignment: .leading, spacing: 14) {
                    actionSection
                    directionSection
                    feedbackSection
                    signalSection
                }
            }
            .padding(.top, 10)
            .padding(.trailing, 2)
        }
    }

    private var setupSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Setup", symbol: "sparkles")

            SettingToggleRow(
                title: "Liquid glass",
                subtitle: "Use the glassy translucent window style.",
                isOn: $gestureMonitor.isLiquidGlassEnabled
            )

            Button {
                onPlayTutorial()
            } label: {
                Label("Play Tutorial", systemImage: "play.rectangle")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)
    }

    private var sensitivitySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                SectionHeader(title: "Sensitivity", symbol: "slider.horizontal.3")

                Spacer()

                Button {
                    gestureMonitor.resetGestureTuning()
                } label: {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                }
            }

            SettingSlider(
                title: "Pinch threshold",
                valueText: pinchThresholdText,
                value: $gestureMonitor.pinchThreshold,
                range: GestureMonitor.minimumPinchThreshold...GestureMonitor.maximumPinchThreshold,
                minimumLabel: "Light",
                maximumLabel: "Firm"
            )

            SettingSlider(
                title: "Swipe threshold",
                valueText: swipeThresholdText,
                value: $gestureMonitor.swipeThreshold,
                range: GestureMonitor.minimumSwipeThreshold...GestureMonitor.maximumSwipeThreshold,
                minimumLabel: "Short",
                maximumLabel: "Long"
            )

            SettingSlider(
                title: "Action cooldown",
                valueText: cooldownText,
                value: $gestureMonitor.actionCooldown,
                range: GestureMonitor.minimumActionCooldown...GestureMonitor.maximumActionCooldown,
                minimumLabel: "Fast",
                maximumLabel: "Calm"
            )
        }
        .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)
    }

    private var motionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Motion", symbol: "rectangle.2.swap")

            SettingToggleRow(
                title: "Animated window movement",
                subtitle: "Drag-then-expand windows into snapped and maximized positions.",
                isOn: $gestureMonitor.isWindowAnimationEnabled
            )

            SettingToggleRow(
                title: "Trackpad haptics",
                subtitle: "Vibrate the trackpad after a successful action.",
                isOn: $gestureMonitor.isHapticFeedbackEnabled
            )
        }
        .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)
    }

    private var actionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Actions", symbol: "wand.and.sparkles")

            SettingToggleRow(title: "Pinch in closes windows", subtitle: "Close the title-bar window.", isOn: $gestureMonitor.isCloseEnabled)
            SettingToggleRow(title: "Swipe down minimizes", subtitle: "Hide the title-bar window to the Dock.", isOn: $gestureMonitor.isMinimizeEnabled)
            SettingToggleRow(title: "Swipe up maximizes", subtitle: "Fill the visible desktop without entering fullscreen.", isOn: $gestureMonitor.isMaximizeEnabled)
            SettingToggleRow(title: "Swipe left/right snaps", subtitle: "Move the window to the left or right half of the screen.", isOn: $gestureMonitor.isSnapEnabled)
            SettingToggleRow(title: "Pinch out fullscreen", subtitle: "Enter or exit native fullscreen where supported.", isOn: $gestureMonitor.isFullscreenEnabled)
        }
        .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)
    }

    private var directionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Directions", symbol: "arrow.left.and.right")

            SettingToggleRow(
                title: "Reverse vertical swipes",
                subtitle: "Swap swipe-up and swipe-down actions.",
                isOn: $gestureMonitor.isVerticalSwipeReversed
            )

            SettingToggleRow(
                title: "Reverse horizontal swipes",
                subtitle: "Swap left-half and right-half snapping.",
                isOn: $gestureMonitor.isHorizontalSwipeReversed
            )
        }
        .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)
    }

    private var feedbackSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Reset", symbol: "arrow.counterclockwise")

            Button {
                gestureMonitor.resetGestureTuning()
            } label: {
                Label("Reset Sensitivity to Defaults", systemImage: "slider.horizontal.3")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)
    }

    private var signalSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Live Signal", symbol: "dot.radiowaves.left.and.right")

            Text(gestureMonitor.pinchStatus)
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .appCard(usesLiquidGlass: gestureMonitor.isLiquidGlassEnabled)
    }

    private var pinchThresholdText: String {
        String(format: "%.3f", gestureMonitor.pinchThreshold)
    }

    private var swipeThresholdText: String {
        String(format: "%.0f", gestureMonitor.swipeThreshold)
    }

    private var cooldownText: String {
        String(format: "%.2fs", gestureMonitor.actionCooldown)
    }
}

private struct StatusTile: View {
    let title: String
    let value: String
    let symbol: String
    let color: Color
    let usesLiquidGlass: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 32, height: 32)
                .foregroundStyle(color)
                .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(value)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()
        }
        .appCard(usesLiquidGlass: usesLiquidGlass)
    }
}

private struct SectionHeader: View {
    let title: String
    let symbol: String

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.headline)
    }
}

private struct SettingSlider: View {
    let title: String
    let valueText: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let minimumLabel: String
    let maximumLabel: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.medium))

                Spacer()

                Text(valueText)
                    .font(.system(.subheadline, design: .monospaced).weight(.medium))
                    .foregroundStyle(.secondary)
            }

            Slider(value: $value, in: range) {
                Text(title)
            } minimumValueLabel: {
                Text(minimumLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } maximumValueLabel: {
                Text(maximumLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct SettingToggleRow: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .toggleStyle(.switch)
    }
}

private struct GestureRuleRow: View {
    let symbol: String
    let gesture: String
    let action: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .frame(width: 32, height: 32)
                .foregroundStyle(Color.accentColor)
                .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            Text(gesture)
                .frame(width: 130, alignment: .leading)

            Image(systemName: "arrow.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)

            Text(action)
                .fontWeight(.medium)

            Spacer()
        }
        .padding(.vertical, 5)
    }
}

private struct AppCardModifier: ViewModifier {
    let usesLiquidGlass: Bool

    func body(content: Content) -> some View {
        if usesLiquidGlass {
            content
                .padding(14)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .background {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.10),
                                    Color.accentColor.opacity(0.05),
                                    Color.black.opacity(0.08)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.36), .white.opacity(0.08), Color.accentColor.opacity(0.20)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
                .shadow(color: .black.opacity(0.18), radius: 18, y: 10)
        } else {
            content
                .padding(14)
                .background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.14), radius: 16, y: 10)
        }
    }
}

private extension View {
    func appCard(usesLiquidGlass: Bool) -> some View {
        modifier(AppCardModifier(usesLiquidGlass: usesLiquidGlass))
    }
}

private struct LiquidGlassBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = .hudWindow
        nsView.blendingMode = .behindWindow
        nsView.state = .active
    }
}

private struct WindowAppearanceConfigurator: NSViewRepresentable {
    let usesLiquidGlass: Bool
    private static var configuredWindows = Set<ObjectIdentifier>()
    private static let initialContentSize = NSSize(width: 1120, height: 760)

    func makeNSView(context: Context) -> NSView {
        let view = NSView()

        DispatchQueue.main.async {
            configure(window: view.window)
        }

        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            configure(window: nsView.window)
        }
    }

    private func configure(window: NSWindow?) {
        guard let window else { return }
        let windowID = ObjectIdentifier(window)

        if !Self.configuredWindows.contains(windowID) {
            Self.configuredWindows.insert(windowID)
            window.setContentSize(Self.initialContentSize)
            window.center()
        }

        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.styleMask.insert(.fullSizeContentView)

        if usesLiquidGlass {
            window.isOpaque = false
            window.backgroundColor = .clear
        } else {
            window.isOpaque = true
            window.backgroundColor = NSColor(calibratedRed: 0.038, green: 0.039, blue: 0.044, alpha: 1)
        }
    }
}

private struct TutorialView: View {
    let onFinish: () -> Void
    @State private var stepIndex = 0

    private let steps: [TutorialStep] = [
        TutorialStep(symbol: "cursorarrow.motionlines", title: "Stay on the title bar", body: "Move the pointer to the top bar of the window you want to control.", kind: .pointer),
        TutorialStep(symbol: "arrow.down.right.and.arrow.up.left", title: "Pinch for close and fullscreen", body: "Pinch in to close. Pinch out to enter fullscreen when the app supports it.", kind: .pinch),
        TutorialStep(symbol: "arrow.up.arrow.down", title: "Swipe vertically", body: "Swipe down to minimize. Swipe up to maximize without entering fullscreen.", kind: .vertical),
        TutorialStep(symbol: "arrow.left.and.right", title: "Swipe horizontally", body: "Swipe left or right to snap the window to half of the screen.", kind: .horizontal),
        TutorialStep(symbol: "hand.tap", title: "Feel the confirmation", body: "Successful actions can trigger a quick trackpad haptic pulse.", kind: .haptic)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Quick Tutorial")
                    .font(.title2.weight(.semibold))

                Spacer()

                Text("\(stepIndex + 1) of \(steps.count)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            TutorialDemo(kind: steps[stepIndex].kind)
                .frame(height: 210)

            VStack(alignment: .leading, spacing: 7) {
                Label(steps[stepIndex].title, systemImage: steps[stepIndex].symbol)
                    .font(.headline)

                Text(steps[stepIndex].body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                ForEach(steps.indices, id: \.self) { index in
                    Circle()
                        .fill(index == stepIndex ? Color.accentColor : Color.secondary.opacity(0.28))
                        .frame(width: 7, height: 7)
                }

                Spacer()

                Button("Back") {
                    stepIndex = max(0, stepIndex - 1)
                }
                .disabled(stepIndex == 0)

                Button(stepIndex == steps.count - 1 ? "Done" : "Next") {
                    if stepIndex == steps.count - 1 {
                        onFinish()
                    } else {
                        stepIndex += 1
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 560)
    }
}

private struct TutorialStep {
    let symbol: String
    let title: String
    let body: String
    let kind: TutorialDemo.Kind
}

private struct TutorialDemo: View {
    enum Kind: Hashable {
        case pointer
        case pinch
        case vertical
        case horizontal
        case haptic
    }

    let kind: Kind
    @State private var animates = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color(nsColor: .separatorColor).opacity(0.65), lineWidth: 1)
                }

            demoWindow
                .frame(width: windowWidth, height: windowHeight)
                .offset(x: windowOffset.width, y: windowOffset.height)
                .scaleEffect(windowScale)
                .opacity(windowOpacity)

            fingers
                .offset(x: fingerOffset.width, y: fingerOffset.height)
                .scaleEffect(fingerScale)
        }
        .clipped()
        .onAppear {
            restartAnimation()
        }
        .onChange(of: kind) {
            restartAnimation()
        }
        .id(kind)
    }

    private func restartAnimation() {
        animates = false

        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: 1.05).repeatForever(autoreverses: true)) {
                animates = true
            }
        }
    }

    private var demoWindow: some View {
        VStack(spacing: 0) {
            HStack(spacing: 5) {
                Circle().fill(.red.opacity(0.85)).frame(width: 7, height: 7)
                Circle().fill(.yellow.opacity(0.85)).frame(width: 7, height: 7)
                Circle().fill(.green.opacity(0.85)).frame(width: 7, height: 7)
                Spacer()
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(Color.secondary.opacity(0.18))

            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(Color.accentColor.opacity(0.16))
                .padding(12)
        }
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.secondary.opacity(0.32), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.14), radius: 10, y: 5)
    }

    private var fingers: some View {
        HStack(spacing: 9) {
            Capsule()
                .fill(Color.primary.opacity(0.74))
                .frame(width: 18, height: 46)

            Capsule()
                .fill(Color.primary.opacity(0.74))
                .frame(width: 18, height: 46)
        }
        .overlay(alignment: .bottom) {
            if kind == .haptic {
                Circle()
                    .stroke(Color.accentColor.opacity(animates ? 0.0 : 0.85), lineWidth: 3)
                    .frame(width: animates ? 96 : 28, height: animates ? 96 : 28)
                    .offset(y: 18)
            }
        }
    }

    private var windowWidth: CGFloat {
        switch kind {
        case .horizontal:
            animates ? 185 : 145
        case .vertical:
            animates ? 245 : 150
        case .pinch:
            animates ? 235 : 155
        default:
            175
        }
    }

    private var windowHeight: CGFloat {
        switch kind {
        case .horizontal:
            animates ? 140 : 118
        case .vertical:
            animates ? 150 : 112
        case .pinch:
            animates ? 145 : 112
        default:
            118
        }
    }

    private var windowOffset: CGSize {
        switch kind {
        case .horizontal:
            CGSize(width: animates ? 95 : 0, height: 10)
        case .vertical:
            CGSize(width: 0, height: animates ? -20 : 15)
        case .pinch:
            CGSize(width: 0, height: 10)
        default:
            CGSize(width: 0, height: 10)
        }
    }

    private var windowScale: CGFloat {
        kind == .haptic && animates ? 1.03 : 1
    }

    private var windowOpacity: Double {
        kind == .pinch && !animates ? 0.82 : 1
    }

    private var fingerOffset: CGSize {
        switch kind {
        case .pointer:
            CGSize(width: animates ? 42 : -50, height: -58)
        case .pinch:
            CGSize(width: 0, height: animates ? -58 : 52)
        case .vertical:
            CGSize(width: 0, height: animates ? -70 : 55)
        case .horizontal:
            CGSize(width: animates ? 92 : -70, height: 62)
        case .haptic:
            CGSize(width: 0, height: 60)
        }
    }

    private var fingerScale: CGFloat {
        kind == .pinch && animates ? 1.28 : 1
    }
}

#Preview {
    ContentView(
        gestureMonitor: GestureMonitor(),
        loginItemController: LoginItemController()
    )
}
