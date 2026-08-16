//
//  DualControlView.swift
//  HORUS ARM
//
//  Dual Control mode: two velocity joysticks driving the same shared four-axis
//  state used by Precision mode.
//
//  Left stick  — horizontal: Base,   vertical: Shoulder
//  Right stick — horizontal: Gripper, vertical: Elbow
//

import SwiftUI

struct DualControlView: View {
    @EnvironmentObject private var controller: ArmController
    @EnvironmentObject private var loc: LocalizationManager

    var body: some View {
        VStack(spacing: HorusSpacing.sm) {
            HorusCard(accent: HorusPalette.cyan) {
                HorusSectionHeader(title: loc.t("mode_dual"),
                                   subtitle: loc.t("dual_hint"),
                                   systemImage: "dpad.fill")

                readouts

                // Physical stick layout never mirrors: left stays left.
                HStack(spacing: HorusSpacing.md) {
                    JoystickView(side: .left,
                                 horizontalLabel: loc.t("axis_base"),
                                 verticalLabel: loc.t("axis_shoulder"),
                                 hint: loc.t("joystick_hint"),
                                 isEnabled: controller.canControl,
                                 onChange: { controller.updateJoystick(.left, vector: $0) },
                                 onRelease: { controller.releaseJoystick(.left) },
                                 onNudge: nudge)

                    JoystickView(side: .right,
                                 horizontalLabel: loc.t("axis_gripper"),
                                 verticalLabel: loc.t("axis_elbow"),
                                 hint: loc.t("joystick_hint"),
                                 isEnabled: controller.canControl,
                                 onChange: { controller.updateJoystick(.right, vector: $0) },
                                 onRelease: { controller.releaseJoystick(.right) },
                                 onNudge: nudge)
                }
                .frame(maxWidth: .infinity)
                .environment(\.layoutDirection, .leftToRight)
                .padding(.top, HorusSpacing.xxs)
            }
        }
    }

    private var readouts: some View {
        HStack(spacing: HorusSpacing.xs) {
            ForEach(ArmAxis.allCases) { axis in
                VStack(spacing: 2) {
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
                .padding(.vertical, HorusSpacing.xs)
                .background {
                    RoundedRectangle(cornerRadius: HorusRadius.chip, style: .continuous)
                        .fill(HorusPalette.obsidian.opacity(0.55))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(loc.t(axis.localizationKey))
                .accessibilityValue(loc.degrees(controller.pose[axis]))
            }
        }
    }

    private func nudge(_ axis: ArmAxis, _ delta: Int) {
        controller.setAxis(axis, to: controller.pose[axis] + delta)
    }
}
