//
//  ConnectionCard.swift
//  HORUS ARM
//
//  A slim banner that only appears when something needs the operator's
//  attention: the link is down, or a command could not be delivered. When the
//  arm is connected and healthy it takes no space at all.
//

import SwiftUI

struct ConnectionBanner: View {
    @EnvironmentObject private var ble: BLEManager
    @EnvironmentObject private var controller: ArmController
    @EnvironmentObject private var loc: LocalizationManager

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let failure = ble.lastFailure {
                banner(text: loc.t(failure.localizationKey),
                       systemImage: "exclamationmark.triangle.fill",
                       tint: HorusPalette.warning,
                       showsConnect: !ble.state.isConnected && !ble.state.isBusy)
            } else if !controller.canControl {
                banner(text: loc.t("arm_frozen"),
                       systemImage: "snowflake",
                       tint: HorusPalette.cyan,
                       showsConnect: !ble.state.isBusy)
            }
        }
        .horusAnimation(.easeInOut(duration: 0.2), value: ble.state, reduceMotion: reduceMotion)
    }

    private func banner(text: String,
                        systemImage: String,
                        tint: Color,
                        showsConnect: Bool) -> some View {
        HStack(spacing: HorusSpacing.xs) {
            Image(systemName: systemImage)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(tint)

            Text(text)
                .font(.footnote)
                .foregroundStyle(HorusPalette.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: HorusSpacing.xs)

            if showsConnect {
                Button(loc.t("action_connect")) {
                    ble.connect()
                }
                .font(.footnote.weight(.bold))
                .foregroundStyle(HorusPalette.obsidian)
                .padding(.horizontal, HorusSpacing.sm)
                .padding(.vertical, 6)
                .background {
                    Capsule(style: .continuous).fill(HorusPalette.gold)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(loc.t("action_connect"))
            }
        }
        .padding(.horizontal, HorusSpacing.sm)
        .padding(.vertical, HorusSpacing.xs)
        .background {
            RoundedRectangle(cornerRadius: HorusRadius.chip, style: .continuous)
                .fill(tint.opacity(0.13))
                .overlay {
                    RoundedRectangle(cornerRadius: HorusRadius.chip, style: .continuous)
                        .strokeBorder(tint.opacity(0.3), lineWidth: 0.8)
                }
        }
        .accessibilityElement(children: .combine)
    }
}
