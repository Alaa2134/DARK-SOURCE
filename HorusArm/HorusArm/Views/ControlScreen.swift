//
//  ControlScreen.swift
//  HORUS ARM
//
//  The control surface. Landscape is the primary layout: sticks or sliders on
//  the flanks, the arm and the action row down the middle, nothing else
//  competing for space. Portrait keeps the same pieces in a single column.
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
    @State private var showsDiagnostics = false

    var body: some View {
        GeometryReader { proxy in
            let isLandscape = proxy.size.width > proxy.size.height

            ZStack {
                HorusPalette.backgroundGradient.ignoresSafeArea()

                if isLandscape {
                    landscape(size: proxy.size)
                } else {
                    portrait(size: proxy.size)
                }
            }
        }
        .sheet(isPresented: $showsPresets) { presetsSheet }
        .sheet(isPresented: $showsAbout) { aboutSheet }
        .sheet(isPresented: $showsDiagnostics) { diagnosticsSheet }
    }

    // MARK: - Landscape

    private func landscape(size: CGSize) -> some View {
        // Flanks take a fixed share of the width; the arm gets the rest.
        let flankWidth = max(min(size.width * 0.28, 260), 180)
        let stickSize = min(flankWidth - HorusSpacing.sm, size.height * 0.52)

        return VStack(spacing: HorusSpacing.xs) {
            TopBar(onPresets: { showsPresets = true },
                   onDiagnostics: { showsDiagnostics = true },
                   onAbout: { showsAbout = true })

            ConnectionBanner()

            HStack(alignment: .top, spacing: HorusSpacing.sm) {
                flank(.left, width: flankWidth, stickSize: stickSize)

                VStack(spacing: HorusSpacing.xs) {
                    modePicker

                    ArmSilhouetteView(pose: controller.pose,
                                      isLive: controller.canControl,
                                      height: nil)

                    SpeedControlCard()

                    ActionBarView()
                }
                .frame(maxWidth: .infinity)

                flank(.right, width: flankWidth, stickSize: stickSize)
            }
            .frame(maxHeight: .infinity)
        }
        .padding(.horizontal, HorusSpacing.sm)
        .padding(.vertical, HorusSpacing.xs)
    }

    /// One side column: a joystick in Dual mode, two sliders in Precision mode.
    @ViewBuilder
    private func flank(_ side: JoystickSide, width: CGFloat, stickSize: CGFloat) -> some View {
        VStack(spacing: HorusSpacing.xs) {
            switch controller.controlMode {
            case .dual:
                JoystickPad(side: side, size: stickSize)
                Spacer(minLength: 0)
            case .precision:
                PrecisionColumn(axes: side == .left ? [.base, .shoulder] : [.elbow, .gripper])
                Spacer(minLength: 0)
            }
        }
        .frame(width: width)
    }

    // MARK: - Portrait

    private func portrait(size: CGSize) -> some View {
        let stickSize = min((size.width - HorusSpacing.md * 3) / 2, 190)

        return VStack(spacing: HorusSpacing.xs) {
            TopBar(onPresets: { showsPresets = true },
                   onDiagnostics: { showsDiagnostics = true },
                   onAbout: { showsAbout = true })

            ConnectionBanner()

            ScrollView {
                VStack(spacing: HorusSpacing.sm) {
                    ArmSilhouetteView(pose: controller.pose,
                                      isLive: controller.canControl,
                                      height: max(size.height * 0.20, 130))

                    modePicker

                    modeContent(stickSize: stickSize)

                    SpeedControlCard()

                    ActionBarView(isCompact: true)
                }
                .padding(.bottom, HorusSpacing.md)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, HorusSpacing.md)
        .padding(.top, HorusSpacing.xs)
    }

    @ViewBuilder
    private func modeContent(stickSize: CGFloat) -> some View {
        switch controller.controlMode {
        case .precision:
            PrecisionControlsView()
        case .dual:
            DualControlView(size: stickSize)
        }
    }

    // MARK: - Shared pieces

    private var modePicker: some View {
        HorusSegmentedControl(items: ControlMode.allCases,
                              selection: $controller.controlMode,
                              title: { localization.t($0.localizationKey) },
                              symbolName: { $0.symbolName })
    }

    // MARK: - Sheets

    private var presetsSheet: some View {
        PresetsView()
            .environmentObject(presets)
            .environmentObject(controller)
            .environmentObject(localization)
            .environment(\.layoutDirection, localization.language.layoutDirection)
            .preferredColorScheme(.dark)
    }

    private var aboutSheet: some View {
        AboutView()
            .environmentObject(localization)
            .environment(\.layoutDirection, localization.language.layoutDirection)
            .preferredColorScheme(.dark)
    }

    private var diagnosticsSheet: some View {
        DiagnosticsView()
            .environmentObject(ble)
            .environmentObject(controller)
            .environmentObject(localization)
            .environment(\.layoutDirection, localization.language.layoutDirection)
            .preferredColorScheme(.dark)
    }
}
