//
//  RootView.swift
//  HORUS ARM
//
//  Hosts the launch sequence, the control screen, and the app lifecycle hooks
//  that freeze motion when the app leaves the foreground.
//

import SwiftUI

struct RootView: View {
    @EnvironmentObject private var ble: BLEManager
    @EnvironmentObject private var controller: ArmController
    @EnvironmentObject private var localization: LocalizationManager

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isLaunching = true

    var body: some View {
        ZStack {
            ControlScreen()
                .opacity(isLaunching ? 0 : 1)

            if isLaunching {
                LaunchView {
                    if reduceMotion {
                        isLaunching = false
                    } else {
                        withAnimation(.easeOut(duration: 0.35)) { isLaunching = false }
                    }
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .background(HorusPalette.obsidian.ignoresSafeArea())
        .onAppear {
            Haptics.prepare()
            // Creating the central manager is what prompts for Bluetooth
            // permission, so it happens as the UI appears — never before.
            ble.start()
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                controller.enterForeground()
            case .inactive, .background:
                controller.enterBackground()
            @unknown default:
                controller.enterBackground()
            }
        }
    }
}
