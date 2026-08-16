//
//  DiagnosticsView.swift
//  HORUS ARM
//
//  The engineering panel, kept off the control surface and one tap away:
//  latest line from the ESP32, peripheral identity, RSSI, last command out,
//  command rate and connection duration.
//

import SwiftUI

struct DiagnosticsView: View {
    @EnvironmentObject private var ble: BLEManager
    @EnvironmentObject private var controller: ArmController
    @EnvironmentObject private var loc: LocalizationManager

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                HorusPalette.backgroundGradient.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: HorusSpacing.sm) {
                        responseCard
                        linkCard
                        connectionRow
                        actionRow
                    }
                    .padding(HorusSpacing.md)
                }
            }
            .navigationTitle(loc.t("diagnostics"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(loc.t("action_done")) { dismiss() }
                        .foregroundStyle(HorusPalette.gold)
                }
            }
        }
        .tint(HorusPalette.gold)
    }

    // MARK: - Cards

    private var responseCard: some View {
        HorusCard(accent: responseTint, isHighlighted: true) {
            HStack(spacing: HorusSpacing.xs) {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(responseTint)
                Text(loc.t(controller.lastResponseKey))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(HorusPalette.textPrimary)
                Spacer(minLength: 0)
            }

            Text(loc.ltr(ble.lastReceivedLine.isEmpty ? "—" : ble.lastReceivedLine))
                .font(HorusTypography.mono)
                .foregroundStyle(HorusPalette.textPrimary)
                .lineLimit(2)
                .textSelection(.enabled)
        }
    }

    private var linkCard: some View {
        HorusCard(accent: HorusPalette.textSecondary) {
            HorusInfoRow(label: loc.t("diag_device"),
                         value: loc.ltr(ble.peripheralName ?? "—"))
            HorusInfoRow(label: loc.t("diag_uuid"),
                         value: loc.ltr(ble.peripheralIdentifier ?? "—"))
            HorusInfoRow(label: loc.t("diag_service"),
                         value: loc.ltr(BLEManager.serviceUUID.uuidString))
            HorusInfoRow(label: loc.t("diag_rssi"),
                         value: loc.ltr(ble.rssi.map { "\($0) dBm" } ?? "—"))
            HorusInfoRow(label: loc.t("signal_label"),
                         value: loc.t(ble.signalQuality.localizationKey),
                         valueIsMonospaced: false)
            HorusInfoRow(label: loc.t("diag_last_out"),
                         value: loc.ltr(ble.lastSentCommand.isEmpty ? "—" : ble.lastSentCommand))
            HorusInfoRow(label: loc.t("diag_rate"),
                         value: loc.ltr(String(format: "%.0f/s", ble.commandsPerSecond)))
            HorusInfoRow(label: loc.t("diag_queue"),
                         value: loc.number(ble.queuedCommandCount))
            durationRow
        }
    }

    /// Connect, disconnect and reconnect all live here, off the control surface.
    private var connectionRow: some View {
        HStack(spacing: HorusSpacing.xs) {
            if ble.state.isConnected || ble.state.isBusy {
                Button(loc.t("action_disconnect")) { ble.disconnect() }
                    .buttonStyle(HorusActionButtonStyle(tint: HorusPalette.textSecondary))

                Button(loc.t("action_reconnect")) { ble.reconnect() }
                    .buttonStyle(HorusActionButtonStyle(tint: HorusPalette.cyan))
            } else {
                Button(loc.t("action_connect")) { ble.connect() }
                    .buttonStyle(HorusActionButtonStyle(tint: HorusPalette.gold, isProminent: true))
                    .disabled(ble.state == .unsupported)
            }
        }
    }

    private var actionRow: some View {
        HStack(spacing: HorusSpacing.xs) {
            Button(loc.t("action_ping")) { controller.ping() }
                .buttonStyle(HorusActionButtonStyle(tint: HorusPalette.cyan))
                .disabled(!controller.canControl)

            Button(loc.t("action_read_position")) { controller.requestPosition() }
                .buttonStyle(HorusActionButtonStyle(tint: HorusPalette.textSecondary))
                .disabled(!controller.canControl)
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

    private var responseTint: Color {
        switch controller.lastResponseKey {
        case "diag_error": return HorusPalette.emergency
        case "diag_position": return HorusPalette.success
        case "diag_no_data": return HorusPalette.textSecondary
        default: return HorusPalette.cyan
        }
    }
}
