//
//  HorusTheme.swift
//  HORUS ARM
//
//  The HORUS design tokens: colour, spacing, radius, typography, shadow and
//  glow. Every screen is built from these so the product reads as one system.
//

import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}

enum HorusPalette {
    /// Primary background — Obsidian Navy.
    static let obsidian = Color(hex: 0x07111F)
    /// Elevated surface — Deep Slate.
    static let slate = Color(hex: 0x101D2C)
    /// HORUS Gold.
    static let gold = Color(hex: 0xD4AF37)
    /// Energy Cyan.
    static let cyan = Color(hex: 0x00D9FF)
    /// Success Green.
    static let success = Color(hex: 0x35D07F)
    /// Warning Amber.
    static let warning = Color(hex: 0xFFB020)
    /// Emergency Red.
    static let emergency = Color(hex: 0xFF3B30)
    /// Primary text.
    static let textPrimary = Color(hex: 0xF5F7FA)
    /// Secondary text.
    static let textSecondary = Color(hex: 0x95A4B8)

    static let hairline = Color(hex: 0xF5F7FA, opacity: 0.09)
    static let goldSoft = Color(hex: 0xD4AF37, opacity: 0.16)
    static let cyanSoft = Color(hex: 0x00D9FF, opacity: 0.14)
    static let surfaceTop = Color(hex: 0x14243A)
    static let surfaceBottom = Color(hex: 0x0B1727)
    static let trackIdle = Color(hex: 0x1C2E44)

    /// The app-wide backdrop: obsidian with a restrained navy lift at the top.
    static var backgroundGradient: LinearGradient {
        LinearGradient(colors: [Color(hex: 0x0A1729), obsidian, Color(hex: 0x050D18)],
                       startPoint: .top,
                       endPoint: .bottom)
    }

    static var goldGradient: LinearGradient {
        LinearGradient(colors: [Color(hex: 0xE8C766), gold, Color(hex: 0xB8912B)],
                       startPoint: .topLeading,
                       endPoint: .bottomTrailing)
    }

    static var cardGradient: LinearGradient {
        LinearGradient(colors: [surfaceTop, surfaceBottom],
                       startPoint: .topLeading,
                       endPoint: .bottomTrailing)
    }
}

enum HorusSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 22
    static let xl: CGFloat = 30
    static let xxl: CGFloat = 40
}

enum HorusRadius {
    static let chip: CGFloat = 11
    static let control: CGFloat = 16
    static let card: CGFloat = 22
    static let sheet: CGFloat = 28
}

enum HorusTypography {
    /// The HORUS ARM wordmark.
    static func wordmark(_ size: CGFloat = 26) -> Font {
        .system(size: size, weight: .heavy, design: .default)
    }

    /// Section and card titles.
    static var cardTitle: Font { .system(.headline, design: .default).weight(.semibold) }
    /// Supporting lines under a title.
    static var caption: Font { .system(.caption, design: .default) }
    /// Large numeric readouts; monospaced digits stop values jittering.
    static var readout: Font { .system(.title2, design: .rounded).weight(.semibold).monospacedDigit() }
    /// Small numeric readouts.
    static var readoutSmall: Font { .system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit() }
    /// Protocol text in the diagnostics panel.
    static var mono: Font { .system(.footnote, design: .monospaced) }
    /// Button titles.
    static var button: Font { .system(.headline, design: .default).weight(.semibold) }
}

enum HorusShadow {
    static let cardColor = Color.black.opacity(0.45)
    static let cardRadius: CGFloat = 18
    static let cardY: CGFloat = 10
}

// MARK: - Modifiers

/// A glass-like elevated surface. Falls back to a solid fill when the user has
/// asked for reduced transparency.
struct HorusCardBackground: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var accent: Color = HorusPalette.hairline
    var cornerRadius: CGFloat = HorusRadius.card
    var isHighlighted: Bool = false

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(reduceTransparency
                          ? AnyShapeStyle(HorusPalette.slate)
                          : AnyShapeStyle(HorusPalette.cardGradient))
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(isHighlighted ? accent.opacity(0.55) : HorusPalette.hairline,
                                          lineWidth: isHighlighted ? 1.2 : 0.8)
                    }
                    .shadow(color: HorusShadow.cardColor,
                            radius: HorusShadow.cardRadius,
                            x: 0,
                            y: HorusShadow.cardY)
            }
    }
}

/// A soft coloured glow used to mark an active control. Suppressed when the
/// user reduces transparency so contrast stays predictable.
struct HorusGlow: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var color: Color
    var radius: CGFloat
    var isActive: Bool

    func body(content: Content) -> some View {
        content
            .shadow(color: (isActive && !reduceTransparency) ? color.opacity(0.45) : .clear,
                    radius: isActive ? radius : 0)
    }
}

extension View {
    func horusCard(cornerRadius: CGFloat = HorusRadius.card,
                   accent: Color = HorusPalette.gold,
                   isHighlighted: Bool = false) -> some View {
        modifier(HorusCardBackground(accent: accent,
                                     cornerRadius: cornerRadius,
                                     isHighlighted: isHighlighted))
    }

    func horusGlow(_ color: Color, radius: CGFloat = 12, isActive: Bool = true) -> some View {
        modifier(HorusGlow(color: color, radius: radius, isActive: isActive))
    }

    /// Applies an animation only when Reduce Motion is off.
    func horusAnimation<V: Equatable>(_ animation: Animation?, value: V, reduceMotion: Bool) -> some View {
        self.animation(reduceMotion ? nil : animation, value: value)
    }
}
