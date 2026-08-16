//
//  HorusComponents.swift
//  HORUS ARM
//
//  The reusable pieces of the HORUS design system: cards, status chips, arc
//  gauges, buttons, the segmented control and the signal meter.
//

import SwiftUI

// MARK: - Card

struct HorusCard<Content: View>: View {
    var accent: Color = HorusPalette.gold
    var isHighlighted: Bool = false
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: HorusSpacing.sm) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(HorusSpacing.md)
        .horusCard(accent: accent, isHighlighted: isHighlighted)
    }
}

// MARK: - Section header

struct HorusSectionHeader: View {
    let title: String
    var subtitle: String?
    var systemImage: String?

    var body: some View {
        HStack(spacing: HorusSpacing.xs) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(HorusPalette.gold)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(HorusTypography.cardTitle)
                    .foregroundStyle(HorusPalette.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(HorusTypography.caption)
                        .foregroundStyle(HorusPalette.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Status chip

struct StatusChip: View {
    let title: String
    let tint: Color
    var isPulsing: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        HStack(spacing: HorusSpacing.xs) {
            Circle()
                .fill(tint)
                .frame(width: 9, height: 9)
                .overlay {
                    Circle()
                        .stroke(tint.opacity(0.55), lineWidth: 5)
                        .scaleEffect(pulse ? 1.9 : 1.0)
                        .opacity(pulse ? 0 : 0.9)
                }
                .horusGlow(tint, radius: 6, isActive: true)

            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(HorusPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, HorusSpacing.sm)
        .padding(.vertical, HorusSpacing.xs)
        .background {
            Capsule(style: .continuous)
                .fill(tint.opacity(0.14))
                .overlay {
                    Capsule(style: .continuous).strokeBorder(tint.opacity(0.4), lineWidth: 0.8)
                }
        }
        .onAppear { startPulseIfNeeded() }
        .onChange(of: isPulsing) { _, _ in startPulseIfNeeded() }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }

    private func startPulseIfNeeded() {
        guard isPulsing, !reduceMotion else {
            pulse = false
            return
        }
        withAnimation(.easeOut(duration: 1.1).repeatForever(autoreverses: false)) {
            pulse = true
        }
    }
}

// MARK: - Arc gauge

/// A compact 270° arc used beside every axis slider.
struct ArcGauge: View {
    /// 0...1 position inside the axis range.
    var progress: Double
    var tint: Color = HorusPalette.cyan
    var lineWidth: CGFloat = 6
    var isActive: Bool = true

    private let sweep = 0.75

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: sweep)
                .stroke(HorusPalette.trackIdle,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))

            Circle()
                .trim(from: 0, to: sweep * min(max(progress, 0), 1))
                .stroke(
                    AngularGradient(colors: [tint.opacity(0.55), tint],
                                    center: .center,
                                    angle: .degrees(0)),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .horusGlow(tint, radius: 7, isActive: isActive)
        }
        .rotationEffect(.degrees(135))
        .accessibilityHidden(true)
    }
}

// MARK: - Signal bars

struct SignalBars: View {
    /// 0...4 filled bars.
    var level: Int
    var tint: Color

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(1...4, id: \.self) { index in
                Capsule(style: .continuous)
                    .fill(index <= level ? tint : HorusPalette.trackIdle)
                    .frame(width: 3, height: 4 + CGFloat(index) * 3)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Buttons

struct HorusActionButtonStyle: ButtonStyle {
    var tint: Color = HorusPalette.gold
    var isProminent: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        ActionButtonBody(configuration: configuration, tint: tint, isProminent: isProminent)
    }

    /// Deliberately not named `Body`: that would match `ButtonStyle`'s
    /// associated type requirement and could not stay private.
    private struct ActionButtonBody: View {
        let configuration: ButtonStyle.Configuration
        let tint: Color
        let isProminent: Bool

        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .font(HorusTypography.button)
                .foregroundStyle(foreground)
                .frame(maxWidth: .infinity)
                .padding(.vertical, HorusSpacing.sm + 2)
                .padding(.horizontal, HorusSpacing.md)
                .background {
                    RoundedRectangle(cornerRadius: HorusRadius.control, style: .continuous)
                        .fill(background)
                        .overlay {
                            RoundedRectangle(cornerRadius: HorusRadius.control, style: .continuous)
                                .strokeBorder(tint.opacity(isEnabled ? 0.55 : 0.18), lineWidth: 1)
                        }
                }
                .horusGlow(tint, radius: 14, isActive: isEnabled && isProminent)
                .opacity(isEnabled ? 1 : 0.45)
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
                .animation(pressAnimation, value: configuration.isPressed)
                .contentShape(RoundedRectangle(cornerRadius: HorusRadius.control, style: .continuous))
        }

        private var pressAnimation: Animation? {
            guard !reduceMotion else { return nil }
            return Animation.spring(response: 0.24, dampingFraction: 0.7)
        }

        private var foreground: Color {
            guard isEnabled else { return HorusPalette.textSecondary }
            return isProminent ? HorusPalette.obsidian : HorusPalette.textPrimary
        }

        private var background: AnyShapeStyle {
            if isProminent {
                return AnyShapeStyle(tint.opacity(configuration.isPressed ? 0.82 : 1))
            }
            return AnyShapeStyle(tint.opacity(configuration.isPressed ? 0.28 : 0.14))
        }
    }
}

/// The emergency STOP button: unmistakable, always the largest target.
struct EmergencyStopButton: View {
    let title: String
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPressed = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: HorusSpacing.xs) {
                Image(systemName: "hand.raised.fill")
                    .font(.title3.weight(.bold))
                Text(title)
                    .font(.title3.weight(.heavy))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .foregroundStyle(HorusPalette.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, HorusSpacing.md + 2)
            .background {
                RoundedRectangle(cornerRadius: HorusRadius.control, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0xFF564D), HorusPalette.emergency],
                                         startPoint: .top,
                                         endPoint: .bottom))
                    .overlay {
                        RoundedRectangle(cornerRadius: HorusRadius.control, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                    }
            }
            .horusGlow(HorusPalette.emergency, radius: 18, isActive: true)
            .scaleEffect(isPressed && !reduceMotion ? 0.975 : 1)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in isPressed = true }
                .onEnded { _ in isPressed = false }
        )
        .horusAnimation(.spring(response: 0.2, dampingFraction: 0.7), value: isPressed, reduceMotion: reduceMotion)
    }
}

// MARK: - Segmented control

struct HorusSegmentedControl<Item: Identifiable & Hashable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String
    let symbolName: (Item) -> String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var indicator

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items) { item in
                let isSelected = item == selection
                Button {
                    guard !isSelected else { return }
                    if reduceMotion {
                        selection = item
                    } else {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                            selection = item
                        }
                    }
                } label: {
                    HStack(spacing: HorusSpacing.xs) {
                        Image(systemName: symbolName(item))
                            .font(.footnote.weight(.semibold))
                        Text(title(item))
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(isSelected ? HorusPalette.obsidian : HorusPalette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, HorusSpacing.sm)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: HorusRadius.chip, style: .continuous)
                                .fill(HorusPalette.goldGradient)
                                .matchedGeometryEffect(id: "segment", in: indicator)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title(item))
                .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(4)
        .background {
            RoundedRectangle(cornerRadius: HorusRadius.chip + 4, style: .continuous)
                .fill(HorusPalette.slate)
                .overlay {
                    RoundedRectangle(cornerRadius: HorusRadius.chip + 4, style: .continuous)
                        .strokeBorder(HorusPalette.hairline, lineWidth: 0.8)
                }
        }
    }
}

// MARK: - Key / value row

struct HorusInfoRow: View {
    let label: String
    let value: String
    var valueIsMonospaced: Bool = true
    var tint: Color = HorusPalette.textPrimary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: HorusSpacing.sm) {
            Text(label)
                .font(.footnote)
                .foregroundStyle(HorusPalette.textSecondary)
            Spacer(minLength: HorusSpacing.xs)
            Text(value)
                .font(valueIsMonospaced ? HorusTypography.mono : .footnote)
                .foregroundStyle(tint)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .accessibilityElement(children: .combine)
    }
}
