//
//  ControlScreen.swift
//  HORUS ARM
//
//  The main control surface: brand header, link state, live arm silhouette,
//  the two control modes, speed, actions and diagnostics.
//

import SwiftUI

struct ControlScreen: View {
    @EnvironmentObject private var ble: BLEManager
    @EnvironmentObject private var controller: ArmController
    @EnvironmentObject private var localization: LocalizationManager
    @EnvironmentObject private var presets: PresetStore

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showsPresets = false
    @State private var showsAbout = false

    var body: some View {
        ZStack {
            HorusPalette.backgroundGradient.ignoresSafeArea()

            ScrollView {
                VStack(spacing: HorusSpacing.md) {
                    HeaderView(onPresets: { showsPresets = true },
                               onAbout: { showsAbout = true })
                        .padding(.top, HorusSpacing.xs)

                    ConnectionCard()

                    statusCard

                    HorusSegmentedControl(items: ControlMode.allCases,
                                          selection: $controller.controlMode,
                                          title: { localization.t($0.localizationKey) },
                                          symbolName: { $0.symbolName })

                    modeContent

                    SpeedControlCard()

                    ActionBarView()

                    presetShortcut

                    DiagnosticsSection()

                    footer
                }
                .padding(.horizontal, HorusSpacing.md)
                .padding(.bottom, HorusSpacing.xl)
            }
        }
        .sheet(isPresented: $showsPresets) {
            PresetsView()
                .environmentObject(presets)
                .environmentObject(controller)
                .environmentObject(localization)
                .environment(\.layoutDirection, localization.language.layoutDirection)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showsAbout) {
            AboutView()
                .environmentObject(localization)
                .environment(\.layoutDirection, localization.language.layoutDirection)
                .preferredColorScheme(.dark)
        }
    }

    // MARK: - Pieces

    private var statusCard: some View {
        HorusCard(accent: HorusPalette.gold, isHighlighted: false) {
            HorusSectionHeader(title: localization.t("arm_state"),
                               subtitle: localization.t("arm_state_subtitle"),
                               systemImage: "figure.arms.open")

            ArmSilhouetteView(pose: controller.pose, isLive: controller.canControl)

            ResponsePanel()
        }
    }

    @ViewBuilder
    private var modeContent: some View {
        Group {
            switch controller.controlMode {
            case .precision:
                PrecisionControlsView()
            case .dual:
                DualControlView()
            }
        }
        .transition(reduceMotion ? .identity : .opacity.combined(with: .scale(scale: 0.99)))
        .horusAnimation(.easeInOut(duration: 0.22), value: controller.controlMode, reduceMotion: reduceMotion)
    }

    private var presetShortcut: some View {
        Button {
            showsPresets = true
        } label: {
            Label(localization.t("presets"), systemImage: "square.stack.3d.up.fill")
        }
        .buttonStyle(HorusActionButtonStyle(tint: HorusPalette.textSecondary))
        .accessibilityHint(localization.t("presets_hint"))
    }

    private var footer: some View {
        VStack(spacing: 2) {
            Text(verbatim: "HORUS ROBOTICS · EEZYbotARM MK2")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(HorusPalette.textSecondary)
            Text(localization.t("safe_mode_note"))
                .font(.caption2)
                .foregroundStyle(HorusPalette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, HorusSpacing.xs)
        .accessibilityElement(children: .combine)
    }
}
