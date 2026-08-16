//
//  HeaderView.swift
//  HORUS ARM
//
//  Brand block and live connection chip.
//

import SwiftUI

struct HeaderView: View {
    @EnvironmentObject private var ble: BLEManager
    @EnvironmentObject private var loc: LocalizationManager

    let onPresets: () -> Void
    let onAbout: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: HorusSpacing.sm) {
            HStack(spacing: HorusSpacing.sm) {
                HorusMarkView(size: 46, showsEnergyEdge: ble.state.isConnected)

                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: "HORUS ARM")
                        .font(HorusTypography.wordmark(23))
                        .tracking(2)
                        .foregroundStyle(HorusPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(verbatim: "EEZYbotARM MK2")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(HorusPalette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .accessibilityElement(children: .combine)

                Spacer(minLength: HorusSpacing.xs)

                HStack(spacing: HorusSpacing.xs) {
                    iconButton(systemName: "globe",
                               label: loc.t("action_language"),
                               badge: loc.language.shortCode) {
                        Haptics.selectionChanged()
                        loc.toggleLanguage()
                    }

                    iconButton(systemName: "square.stack.3d.up.fill",
                               label: loc.t("presets"),
                               badge: nil,
                               action: onPresets)

                    iconButton(systemName: "info.circle",
                               label: loc.t("about"),
                               badge: nil,
                               action: onAbout)
                }
            }

            HStack(spacing: HorusSpacing.sm) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: "HORUS ROBOTICS")
                        .font(.caption2.weight(.bold))
                        .tracking(1.6)
                        .foregroundStyle(HorusPalette.gold)
                    Text(loc.t("tagline"))
                        .font(.caption2)
                        .foregroundStyle(HorusPalette.textSecondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityElement(children: .combine)

                Spacer(minLength: HorusSpacing.xs)

                StatusChip(title: loc.t(ble.state.localizationKey),
                           tint: ConnectionStyle.tint(for: ble.state),
                           isPulsing: ble.state.isBusy)
            }
        }
    }

    @ViewBuilder
    private func iconButton(systemName: String,
                            label: String,
                            badge: String?,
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
                        .padding(.horizontal, 2)
                } else {
                    Image(systemName: systemName)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(HorusPalette.gold)
                }
            }
            .frame(width: 38, height: 38)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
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
