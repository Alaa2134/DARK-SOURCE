//
//  DualControlView.swift
//  HORUS ARM
//
//  Dual Control: two velocity joysticks driving the same shared four-axis
//  state used by Precision mode.
//
//  Left stick  — horizontal: Base,    vertical: Shoulder
//  Right stick — horizontal: Gripper, vertical: Elbow
//

import SwiftUI

/// One wired-up joystick. The layout decides where it goes and how big it is.
struct JoystickPad: View {
    let side: JoystickSide
    var size: CGFloat = 178

    @EnvironmentObject private var controller: ArmController
    @EnvironmentObject private var loc: LocalizationManager

    var body: some View {
        VStack(spacing: HorusSpacing.xs) {
            JoystickView(side: side,
                         horizontalLabel: loc.t(side.horizontalAxis.localizationKey),
                         verticalLabel: loc.t(side.verticalAxis.localizationKey),
                         hint: loc.t("joystick_hint"),
                         isEnabled: controller.canControl,
                         padSize: size,
                         onChange: { controller.updateJoystick(side, vector: $0) },
                         onRelease: { controller.releaseJoystick(side) },
                         onNudge: { axis, delta in
                             controller.setAxis(axis, to: controller.pose[axis] + delta)
                         })

            HStack(spacing: HorusSpacing.xs) {
                axisReadout(side.verticalAxis)
                axisReadout(side.horizontalAxis)
            }
            .frame(width: size)
        }
        // A physical control: it never mirrors, so "left" always means left.
        .environment(\.layoutDirection, .leftToRight)
    }

    private func axisReadout(_ axis: ArmAxis) -> some View {
        VStack(spacing: 0) {
            Text(loc.t(axis.localizationKey))
                .font(.caption2)
                .foregroundStyle(HorusPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(loc.degrees(controller.pose[axis]))
                .font(HorusTypography.readoutSmall)
                .foregroundStyle(HorusPalette.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .background {
            RoundedRectangle(cornerRadius: HorusRadius.chip, style: .continuous)
                .fill(HorusPalette.obsidian.opacity(0.55))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc.t(axis.localizationKey))
        .accessibilityValue(loc.degrees(controller.pose[axis]))
    }
}

/// Portrait arrangement: both sticks side by side.
struct DualControlView: View {
    var size: CGFloat = 168

    var body: some View {
        HStack(spacing: HorusSpacing.md) {
            JoystickPad(side: .left, size: size)
            JoystickPad(side: .right, size: size)
        }
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .leftToRight)
    }
}
