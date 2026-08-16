//
//  AboutView.swift
//  HORUS ARM
//
//  Project identity and the BLE protocol summary.
//

import SwiftUI

struct AboutView: View {
    @EnvironmentObject private var loc: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                HorusPalette.backgroundGradient.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: HorusSpacing.md) {
                        VStack(spacing: HorusSpacing.xs) {
                            HorusMarkView(size: 96, showsEnergyEdge: true)
                                .padding(.top, HorusSpacing.sm)

                            Text(verbatim: "HORUS ARM")
                                .font(HorusTypography.wordmark(28))
                                .tracking(3)
                                .foregroundStyle(HorusPalette.textPrimary)

                            Text(verbatim: "دقة تتحرك")
                                .font(.headline)
                                .foregroundStyle(HorusPalette.gold)

                            Text(verbatim: "Precision in Motion")
                                .font(.subheadline)
                                .foregroundStyle(HorusPalette.textSecondary)
                        }
                        .frame(maxWidth: .infinity)

                        HorusCard(accent: HorusPalette.gold) {
                            HorusSectionHeader(title: loc.t("about_project_title"),
                                               systemImage: "graduationcap.fill")
                            Text(verbatim: "HORUS Robotics Student Project — EEZYbotARM MK2")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(HorusPalette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)

                            Text(loc.t("about_disclaimer"))
                                .font(.footnote)
                                .foregroundStyle(HorusPalette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        HorusCard(accent: HorusPalette.cyan) {
                            HorusSectionHeader(title: loc.t("about_protocol_title"),
                                               subtitle: loc.t("about_protocol_subtitle"),
                                               systemImage: "cable.connector")

                            VStack(alignment: .leading, spacing: HorusSpacing.xxs) {
                                HorusInfoRow(label: loc.t("about_device"),
                                             value: loc.ltr(BLEManager.targetPeripheralName))
                                HorusInfoRow(label: loc.t("about_service"),
                                             value: loc.ltr(BLEManager.serviceUUID.uuidString))
                                HorusInfoRow(label: loc.t("about_rx"),
                                             value: loc.ltr(BLEManager.rxCharacteristicUUID.uuidString))
                                HorusInfoRow(label: loc.t("about_tx"),
                                             value: loc.ltr(BLEManager.txCharacteristicUUID.uuidString))
                            }

                            Text(loc.ltr(commandSummary))
                                .font(HorusTypography.mono)
                                .foregroundStyle(HorusPalette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, HorusSpacing.xxs)
                        }

                        HorusCard(accent: HorusPalette.textSecondary) {
                            HorusSectionHeader(title: loc.t("about_limits_title"),
                                               systemImage: "shield.lefthalf.filled")
                            ForEach(ArmAxis.allCases) { axis in
                                HorusInfoRow(label: loc.t(axis.localizationKey),
                                             value: loc.ltr("\(axis.range.lowerBound)° – \(axis.range.upperBound)°"))
                            }
                            HorusInfoRow(label: loc.t("speed"),
                                         value: loc.ltr("\(ArmCommand.speedRange.lowerBound) – \(ArmCommand.speedRange.upperBound) °/s"))
                        }

                        Text(loc.t("about_privacy"))
                            .font(.caption)
                            .foregroundStyle(HorusPalette.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, HorusSpacing.sm)

                        Text(loc.ltr(versionLine))
                            .font(.caption2)
                            .foregroundStyle(HorusPalette.textSecondary)
                    }
                    .padding(HorusSpacing.md)
                }
            }
            .navigationTitle(loc.t("about"))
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

    private var commandSummary: String {
        """
        ALL:<base>,<shoulder>,<elbow>,<gripper>
        HOME    STOP    GET    PING
        SPEED:<20...180>
        POS:<b>,<s>,<e>,<g>   OK:<cmd>   PONG   ERR:<reason>
        """
    }

    private var versionLine: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "v\(version) (\(build))"
    }
}
