//
//  DiagnosticsView.swift
//  HORUS ARM
//
//  The always-visible response strip plus the collapsible engineering panel:
//  peripheral identity, RSSI, last line in, last command out, command rate and
//  connection duration.
//

import SwiftUI

/// Small panel showing the latest line received from the ESP32.
struct ResponsePanel: View {
    @EnvironmentObject private var controller: ArmController
    @EnvironmentObject private var ble: BLEManager
    @EnvironmentObject private var loc: LocalizationManager

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: HorusSpacing.xs) {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(tint)

            Text(loc.t(controller.lastResponseKey))
                .font(.caption.weight(.semibold))
                .foregroundStyle(HorusPalette.textSecondary)
                .lineLimit(1)

            Spacer(minLength: HorusSpacing.xs)

            Text(loc.ltr(ble.lastReceivedLine.isEmpty ? "—" : ble.lastReceivedLine))
                .font(HorusTypography.mono)
                .foregroundStyle(HorusPalette.textPrimary)
                .lineLimit(1)
                .truncationMode(.head)
        }
        .padding(.horizontal, HorusSpacing.sm)
        .padding(.vertical, HorusSpacing.xs)
        .background {
            RoundedRectangle(cornerRadius: HorusRadius.chip, style: .continuous)
                .fill(HorusPalette.slate)
                .overlay {
                    RoundedRectangle(cornerRadius: HorusRadius.chip, style: .continuous)
                        .strokeBorder(tint.opacity(0.28), lineWidth: 0.8)
                }
        }
        .horusAnimation(.easeOut(duration: 0.2), value: controller.positionUpdateCounter, reduceMotion: reduceMotion)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(loc.t("diag_last_response"))
    }

    private var tint: Color {
        switch controller.lastResponseKey {
        case "diag_error": return HorusPalette.emergency
        case "diag_position": return HorusPalette.success
        case "diag_no_data": return HorusPalette.textSecondary
        default: return HorusPalette.cyan
        }
    }
}

/// Collapsible engineering diagnostics.
struct DiagnosticsSection: View {
    @EnvironmentObject private var ble: BLEManager
    @EnvironmentObject private var controller: ArmController
    @EnvironmentObject private var loc: LocalizationManager

    @State private var isExpanded = false

    var body: some View {
        HorusCard(accent: HorusPalette.textSecondary) {
            DisclosureGroup(isExpanded: $isExpanded) {
                VStack(spacing: HorusSpacing.xs) {
                    HorusInfoRow(label: loc.t("diag_device"),
                                 value: loc.ltr(ble.peripheralName ?? "—"))
                    HorusInfoRow(label: loc.t("diag_uuid"),
                                 value: loc.ltr(ble.peripheralIdentifier ?? "—"))
                    HorusInfoRow(label: loc.t("diag_service"),
                                 value: loc.ltr(BLEManager.serviceUUID.uuidString))
                    HorusInfoRow(label: loc.t("diag_rssi"),
                                 value: loc.ltr(ble.rssi.map { "\($0) dBm" } ?? "—"))
                    HorusInfoRow(label: loc.t("diag_last_in"),
                                 value: loc.ltr(ble.lastReceivedLine.isEmpty ? "—" : ble.lastReceivedLine))
                    HorusInfoRow(label: loc.t("diag_last_out"),
                                 value: loc.ltr(ble.lastSentCommand.isEmpty ? "—" : ble.lastSentCommand))
                    HorusInfoRow(label: loc.t("diag_rate"),
                                 value: loc.ltr(String(format: "%.0f cmd/s", ble.commandsPerSecond)))
                    HorusInfoRow(label: loc.t("diag_queue"),
                                 value: loc.number(ble.queuedCommandCount))
                    durationRow

                    HStack(spacing: HorusSpacing.xs) {
                        Button(loc.t("action_ping")) { controller.ping() }
                            .buttonStyle(HorusActionButtonStyle(tint: HorusPalette.cyan))
                            .disabled(!controller.canControl)

                        Button(loc.t("action_read_position")) { controller.requestPosition() }
                            .buttonStyle(HorusActionButtonStyle(tint: HorusPalette.textSecondary))
                            .disabled(!controller.canControl)
                    }
                    .padding(.top, HorusSpacing.xxs)
                }
                .padding(.top, HorusSpacing.xs)
            } label: {
                HorusSectionHeader(title: loc.t("diagnostics"),
                                   subtitle: loc.t("diagnostics_subtitle"),
                                   systemImage: "waveform.path.ecg")
            }
            .tint(HorusPalette.gold)
        }
    }

    private var durationRow: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HorusInfoRow(label: loc.t("diag_duration"),
                         value: loc.ltr(durationText(now: context.date)))
        }
    }

    private func durationText(now: Date) -> String {
        guard let since = ble.connectedSince else { return "—" }
        let seconds = max(0, Int(now.timeIntervalSince(since)))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}
