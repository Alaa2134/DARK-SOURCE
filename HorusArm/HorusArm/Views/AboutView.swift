//
//  AboutView.swift
//  HORUS ARM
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
                        brand
                        developerCard
                        projectCard
                        limitsCard
                        protocolCard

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

    private var brand: some View {
        VStack(spacing: HorusSpacing.xxs) {
            HorusMarkView(size: 88, showsEnergyEdge: true)
                .padding(.top, HorusSpacing.xs)

            Text(verbatim: "HORUS ARM")
                .font(HorusTypography.wordmark(26))
                .tracking(3)
                .foregroundStyle(HorusPalette.textPrimary)

            Text(verbatim: "دقة تتحرك")
                .font(.headline)
                .foregroundStyle(HorusPalette.gold)

            Text(verbatim: "Precision in Motion")
                .font(.footnote)
                .foregroundStyle(HorusPalette.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var developerCard: some View {
        HorusCard(accent: HorusPalette.gold, isHighlighted: true) {
            HStack(spacing: HorusSpacing.sm) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.title2)
                    .foregroundStyle(HorusPalette.gold)

                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.t("developer"))
                        .font(.caption)
                        .foregroundStyle(HorusPalette.textSecondary)

                    Text(verbatim: "Alaa Saber")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(HorusPalette.textPrimary)

                    Text(loc.t("college"))
                        .font(.footnote)
                        .foregroundStyle(HorusPalette.cyan)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var projectCard: some View {
        HorusCard(accent: HorusPalette.textSecondary) {
            Text(verbatim: "HORUS Robotics Student Project — EEZYbotARM MK2")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(HorusPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(loc.t("about_disclaimer"))
                .font(.caption)
                .foregroundStyle(HorusPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Text(loc.t("about_privacy"))
                .font(.caption)
                .foregroundStyle(HorusPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var limitsCard: some View {
        HorusCard(accent: HorusPalette.success) {
            HorusSectionHeader(title: loc.t("about_limits_title"),
                               systemImage: "shield.lefthalf.filled")
            ForEach(ArmAxis.allCases) { axis in
                HorusInfoRow(label: loc.t(axis.localizationKey),
                             value: loc.ltr("\(axis.range.lowerBound)° – \(axis.range.upperBound)°"))
            }
            HorusInfoRow(label: loc.t("speed"),
                         value: loc.ltr("\(ArmCommand.speedRange.lowerBound) – \(ArmCommand.speedRange.upperBound) °/s"))
        }
    }

    private var protocolCard: some View {
        HorusCard(accent: HorusPalette.cyan) {
            HorusSectionHeader(title: loc.t("about_protocol_title"),
                               systemImage: "cable.connector")

            HorusInfoRow(label: loc.t("about_device"),
                         value: loc.ltr(BLEManager.targetPeripheralName))
            HorusInfoRow(label: loc.t("about_service"),
                         value: loc.ltr(BLEManager.serviceUUID.uuidString))
            HorusInfoRow(label: loc.t("about_rx"),
                         value: loc.ltr(BLEManager.rxCharacteristicUUID.uuidString))
            HorusInfoRow(label: loc.t("about_tx"),
                         value: loc.ltr(BLEManager.txCharacteristicUUID.uuidString))

            Text(loc.ltr(commandSummary))
                .font(HorusTypography.mono)
                .foregroundStyle(HorusPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var commandSummary: String {
        """
        ALL:<b>,<s>,<e>,<g>   SPEED:<20...180>
        HOME   STOP   GET   PING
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
