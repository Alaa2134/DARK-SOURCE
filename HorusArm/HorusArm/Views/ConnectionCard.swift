//
//  ConnectionCard.swift
//  HORUS ARM
//
//  Link state, connect / disconnect / reconnect, signal quality and the
//  plain-language explanation of anything that went wrong.
//

import SwiftUI

struct ConnectionCard: View {
    @EnvironmentObject private var ble: BLEManager
    @EnvironmentObject private var controller: ArmController
    @EnvironmentObject private var loc: LocalizationManager

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HorusCard(accent: ConnectionStyle.tint(for: ble.state),
                  isHighlighted: ble.state.isConnected) {

            HStack(alignment: .top, spacing: HorusSpacing.sm) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.t(ble.state.localizationKey))
                        .font(HorusTypography.cardTitle)
                        .foregroundStyle(HorusPalette.textPrimary)

                    Text(deviceLine)
                        .font(HorusTypography.caption)
                        .foregroundStyle(HorusPalette.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .accessibilityElement(children: .combine)

                Spacer(minLength: 0)

                if ble.state.isConnected {
                    signalBadge
                }
            }

            if !controller.canControl {
                frozenBanner
            }

            if let failure = ble.lastFailure {
                failureBanner(failure)
            }

            controlRow
        }
        .horusAnimation(.easeInOut(duration: 0.25), value: ble.state, reduceMotion: reduceMotion)
    }

    // MARK: - Pieces

    private var deviceLine: String {
        if let name = ble.peripheralName, ble.state.isConnected || ble.state == .connecting {
            return loc.ltr(name)
        }
        return loc.ltr(BLEManager.targetPeripheralName)
    }

    private var signalBadge: some View {
        HStack(spacing: HorusSpacing.xs) {
            SignalBars(level: ble.signalQuality.bars, tint: HorusPalette.success)
            VStack(alignment: .leading, spacing: 0) {
                Text(loc.t(ble.signalQuality.localizationKey))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(HorusPalette.textPrimary)
                if let rssi = ble.rssi {
                    Text(loc.ltr("\(rssi) dBm"))
                        .font(.caption2)
                        .foregroundStyle(HorusPalette.textSecondary)
                }
            }
        }
        .padding(.horizontal, HorusSpacing.xs)
        .padding(.vertical, 4)
        .background {
            Capsule(style: .continuous).fill(HorusPalette.success.opacity(0.12))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc.t("signal_label"))
        .accessibilityValue(loc.t(ble.signalQuality.localizationKey))
    }

    private var frozenBanner: some View {
        HStack(spacing: HorusSpacing.xs) {
            Image(systemName: "snowflake")
                .foregroundStyle(HorusPalette.cyan)
            Text(loc.t("arm_frozen"))
                .font(.footnote.weight(.medium))
                .foregroundStyle(HorusPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(HorusSpacing.xs)
        .background {
            RoundedRectangle(cornerRadius: HorusRadius.chip, style: .continuous)
                .fill(HorusPalette.cyanSoft)
        }
        .accessibilityElement(children: .combine)
    }

    private func failureBanner(_ failure: BLEFailure) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: HorusSpacing.xs) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(HorusPalette.warning)
                Text(loc.t(failure.localizationKey))
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(HorusPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            if let detail = failure.detail, !detail.isEmpty {
                Text(loc.ltr(detail))
                    .font(.caption2)
                    .foregroundStyle(HorusPalette.textSecondary)
                    .lineLimit(3)
            }
        }
        .padding(HorusSpacing.xs)
        .background {
            RoundedRectangle(cornerRadius: HorusRadius.chip, style: .continuous)
                .fill(HorusPalette.warning.opacity(0.12))
        }
        .accessibilityElement(children: .combine)
    }

    private var controlRow: some View {
        HStack(spacing: HorusSpacing.xs) {
            if ble.state.isConnected || ble.state.isBusy {
                Button(loc.t("action_disconnect")) {
                    ble.disconnect()
                }
                .buttonStyle(HorusActionButtonStyle(tint: HorusPalette.textSecondary))
                .accessibilityLabel(loc.t("action_disconnect"))

                Button(loc.t("action_reconnect")) {
                    ble.reconnect()
                }
                .buttonStyle(HorusActionButtonStyle(tint: HorusPalette.cyan))
                .accessibilityLabel(loc.t("action_reconnect"))
            } else {
                Button(loc.t("action_connect")) {
                    ble.connect()
                }
                .buttonStyle(HorusActionButtonStyle(tint: HorusPalette.gold, isProminent: true))
                .disabled(ble.state == .unsupported)
                .accessibilityLabel(loc.t("action_connect"))
            }
        }
    }
}
