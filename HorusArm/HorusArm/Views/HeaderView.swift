//
//  HeaderView.swift
//  HORUS ARM
//
//  A single compact bar: mark, wordmark, live status and the sheet buttons.
//  Deliberately terse — the control surface owns the screen.
//

import SwiftUI

struct TopBar: View {
    @EnvironmentObject private var ble: BLEManager
    @EnvironmentObject private var loc: LocalizationManager

    let onPresets: () -> Void
    let onDiagnostics: () -> Void
    let onAbout: () -> Void

    var body: some View {
        HStack(spacing: HorusSpacing.sm) {
            HorusMarkView(size: 34, showsEnergyEdge: ble.state.isConnected)

            Text(verbatim: "HORUS ARM")
                .font(HorusTypography.wordmark(19))
                .tracking(2)
                .foregroundStyle(HorusPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .layoutPriority(1)

            Spacer(minLength: HorusSpacing.xs)

            statusButton

            iconButton(systemName: "square.stack.3d.up.fill",
                       label: loc.t("presets"),
                       action: onPresets)

            iconButton(systemName: "waveform.path.ecg",
                       label: loc.t("diagnostics"),
                       action: onDiagnostics)

            iconButton(systemName: "globe",
                       label: loc.t("action_language"),
                       badge: loc.language.shortCode) {
                Haptics.selectionChanged()
                loc.toggleLanguage()
            }

            iconButton(systemName: "info.circle",
                       label: loc.t("about"),
                       action: onAbout)
        }
    }

    /// Tapping the chip connects when idle and reconnects when live.
    private var statusButton: some View {
        Button {
            if ble.state.isConnected || ble.state.isBusy {
                ble.reconnect()
            } else {
                ble.connect()
            }
        } label: {
            StatusChip(title: loc.t(ble.state.localizationKey),
                       tint: ConnectionStyle.tint(for: ble.state),
                       isPulsing: ble.state.isBusy)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(loc.t(ble.state.localizationKey))
        .accessibilityHint(loc.t("action_connect"))
    }

    private func iconButton(systemName: String,
                            label: String,
                            badge: String? = nil,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(HorusPalette.slate)
                    .overlay { Circle().strokeBorder(HorusPalette.hairline, lineWidth: 0.8) }
                if let badge {
                    Text(verbatim: badge)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(HorusPalette.gold)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                } else {
                    Image(systemName: systemName)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(HorusPalette.gold)
                }
            }
            .frame(width: 36, height: 36)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Shared mapping from link state to the indicator colour.
enum ConnectionStyle {
    static func tint(for state: BLEConnectionState) -> Color {
        switch state {
        case .connected:
            return HorusPalette.success
        case .scanning, .connecting, .unknown:
            return HorusPalette.warning
        case .disconnected, .poweredOff, .unauthorized, .unsupported:
            return HorusPalette.emergency
        }
    }
}
