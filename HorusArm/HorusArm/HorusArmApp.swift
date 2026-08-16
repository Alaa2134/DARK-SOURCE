//
//  HorusArmApp.swift
//  HORUS ARM
//
//  HORUS Robotics student project — EEZYbotARM MK2 controller.
//

import SwiftUI

@main
struct HorusArmApp: App {
    @StateObject private var ble: BLEManager
    @StateObject private var controller: ArmController
    @StateObject private var localization = LocalizationManager()
    @StateObject private var presets = PresetStore()

    init() {
        // The controller needs the very same manager instance the UI observes.
        let manager = BLEManager()
        _ble = StateObject(wrappedValue: manager)
        _controller = StateObject(wrappedValue: ArmController(ble: manager))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(ble)
                .environmentObject(controller)
                .environmentObject(localization)
                .environmentObject(presets)
                .environment(\.layoutDirection, localization.language.layoutDirection)
                .environment(\.locale, localization.language.locale)
                .preferredColorScheme(.dark)
                .tint(HorusPalette.gold)
        }
    }
}
