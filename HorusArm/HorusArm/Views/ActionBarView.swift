//
//  ActionBarView.swift
//  HORUS ARM
//
//  Home, gripper quick-toggle and the emergency STOP.
//

import SwiftUI

struct ActionBarView: View {
    @EnvironmentObject private var controller: ArmController
    @EnvironmentObject private var loc: LocalizationManager

    @State private var showsHomeConfirmation = false

    var body: some View {
        VStack(spacing: HorusSpacing.sm) {
            HStack(spacing: HorusSpacing.xs) {
                Button {
                    if controller.needsHomeConfirmation {
                        showsHomeConfirmation = true
                    } else {
                        controller.home()
                    }
                } label: {
                    Label(loc.t("action_home"), systemImage: "house.fill")
                }
                .buttonStyle(HorusActionButtonStyle(tint: HorusPalette.gold))
                .disabled(!controller.canControl)
                .accessibilityLabel(loc.t("action_home"))
                .accessibilityHint(loc.t("action_home_hint"))

                Button {
                    controller.toggleGripper()
                } label: {
                    Label(gripperTitle, systemImage: gripperSymbol)
                }
                .buttonStyle(HorusActionButtonStyle(tint: HorusPalette.cyan))
                .disabled(!controller.canControl)
                .accessibilityLabel(gripperTitle)
                .accessibilityValue(loc.degrees(controller.pose.gripper))
            }

            EmergencyStopButton(title: loc.t("action_stop")) {
                controller.emergencyStop()
            }
            .accessibilityLabel(loc.t("action_stop"))
            .accessibilityHint(loc.t("action_stop_hint"))
        }
        .confirmationDialog(loc.t("confirm_home_title"),
                            isPresented: $showsHomeConfirmation,
                            titleVisibility: .visible) {
            Button(loc.t("action_home"), role: .destructive) {
                controller.home()
            }
            Button(loc.t("action_cancel"), role: .cancel) { }
        } message: {
            Text(loc.t("confirm_home_message"))
        }
    }

    private var gripperTitle: String {
        controller.pose.isGripperClosed ? loc.t("gripper_open") : loc.t("gripper_close")
    }

    private var gripperSymbol: String {
        controller.pose.isGripperClosed ? "hand.point.up.braille.fill" : "hand.raised.fingers.spread.fill"
    }
}
