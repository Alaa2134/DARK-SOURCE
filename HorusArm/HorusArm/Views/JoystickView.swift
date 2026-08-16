//
//  JoystickView.swift
//  HORUS ARM
//
//  A native SwiftUI velocity joystick built on DragGesture — no third-party
//  packages. Deflection sets a rate of change; releasing returns the knob to
//  centre and leaves the arm exactly where it is.
//

import SwiftUI

struct JoystickView: View {
    let side: JoystickSide
    let horizontalLabel: String
    let verticalLabel: String
    /// Spoken instruction for VoiceOver users.
    let hint: String
    let isEnabled: Bool
    /// Diameter of the pad. The layout sizes this to the space available.
    var padSize: CGFloat = 178

    /// Called continuously with the normalized stick vector (y positive up).
    let onChange: (JoystickVector) -> Void
    /// Called when the finger lifts.
    let onRelease: () -> Void
    /// VoiceOver fallback: nudge an axis by a fixed number of degrees.
    let onNudge: (ArmAxis, Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var knobOffset: CGSize = .zero
    @State private var isDragging = false

    private var knobSize: CGFloat { padSize * 0.36 }

    private var travelRadius: CGFloat { (padSize - knobSize) / 2 }

    var body: some View {
        ZStack {
            base
            crosshair
            edgeLabels
            knob
        }
        .frame(width: padSize, height: padSize)
        // The pad is a physical control: its geometry stays the same in both
        // layout directions so "left" always means left.
        .environment(\.layoutDirection, .leftToRight)
        .contentShape(Circle())
        .highPriorityGesture(dragGesture, including: isEnabled ? .all : .subviews)
        .opacity(isEnabled ? 1 : 0.45)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityHint(hint)
        .accessibilityAdjustableAction { direction in
            guard isEnabled else { return }
            switch direction {
            case .increment: onNudge(side.verticalAxis, 5)
            case .decrement: onNudge(side.verticalAxis, -5)
            @unknown default: break
            }
        }
    }

    // MARK: - Gesture

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard isEnabled else { return }
                isDragging = true
                let offset = clampedOffset(for: value.location)
                knobOffset = offset
                onChange(Joystick.vector(translationX: Double(offset.width),
                                         translationY: Double(offset.height),
                                         radius: Double(travelRadius)))
            }
            .onEnded { _ in
                isDragging = false
                if reduceMotion {
                    knobOffset = .zero
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.65)) {
                        knobOffset = .zero
                    }
                }
                onRelease()
            }
    }

    /// Converts a touch point in the pad into a knob offset clamped to the
    /// travel circle. Touching anywhere deflects immediately, like a real stick.
    private func clampedOffset(for location: CGPoint) -> CGSize {
        let dx = location.x - padSize / 2
        let dy = location.y - padSize / 2
        let magnitude = (dx * dx + dy * dy).squareRoot()
        guard magnitude > travelRadius, magnitude > 0 else {
            return CGSize(width: dx, height: dy)
        }
        let scale = travelRadius / magnitude
        return CGSize(width: dx * scale, height: dy * scale)
    }

    // MARK: - Visuals

    private var base: some View {
        ZStack {
            Circle()
                .fill(HorusPalette.cardGradient)
                .overlay { Circle().strokeBorder(HorusPalette.hairline, lineWidth: 1) }

            Circle()
                .strokeBorder(HorusPalette.gold.opacity(isDragging ? 0.45 : 0.18), lineWidth: 1)
                .padding(14)

            // Dead-zone ring: inside this radius nothing moves.
            Circle()
                .strokeBorder(HorusPalette.textSecondary.opacity(0.22),
                              style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                .frame(width: travelRadius * 2 * CGFloat(Joystick.deadZone),
                       height: travelRadius * 2 * CGFloat(Joystick.deadZone))
        }
        .horusGlow(HorusPalette.cyan, radius: 16, isActive: isDragging)
    }

    private var crosshair: some View {
        ZStack {
            Rectangle()
                .fill(HorusPalette.hairline)
                .frame(width: padSize - 40, height: 1)
            Rectangle()
                .fill(HorusPalette.hairline)
                .frame(width: 1, height: padSize - 40)
        }
        .accessibilityHidden(true)
    }

    private var edgeLabels: some View {
        VStack {
            Text(verticalLabel)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(HorusPalette.textSecondary)
            Spacer()
            Text(horizontalLabel)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(HorusPalette.textSecondary)
        }
        .padding(.vertical, 10)
        .frame(width: padSize, height: padSize)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityHidden(true)
    }

    private var knob: some View {
        ZStack {
            Circle()
                .fill(HorusPalette.goldGradient)
            Circle()
                .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
            Image(systemName: "circle.grid.cross.fill")
                .font(.system(size: knobSize * 0.3, weight: .bold))
                .foregroundStyle(HorusPalette.obsidian.opacity(0.55))
        }
        .frame(width: knobSize, height: knobSize)
        .offset(knobOffset)
        .horusGlow(HorusPalette.gold, radius: isDragging ? 18 : 8, isActive: true)
        .scaleEffect(isDragging && !reduceMotion ? 1.05 : 1.0)
        .horusAnimation(.spring(response: 0.2, dampingFraction: 0.7), value: isDragging, reduceMotion: reduceMotion)
        .accessibilityHidden(true)
    }

    private var accessibilityTitle: String {
        "\(verticalLabel) / \(horizontalLabel)"
    }
}
