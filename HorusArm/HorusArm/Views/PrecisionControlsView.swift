//
//  PrecisionControlsView.swift
//  HORUS ARM
//
//  Precision mode: one premium card per axis with a large one-degree slider
//  and a compact arc gauge, plus the movement speed control shared by both
//  control modes.
//

import SwiftUI

struct PrecisionControlsView: View {
    var body: some View {
        VStack(spacing: HorusSpacing.sm) {
            ForEach(ArmAxis.allCases) { axis in
                AxisControlCard(axis: axis)
            }
        }
    }
}

struct AxisControlCard: View {
    let axis: ArmAxis

    @EnvironmentObject private var controller: ArmController
    @EnvironmentObject private var loc: LocalizationManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isEditing = false

    private var value: Int { controller.pose[axis] }

    private var sliderBinding: Binding<Double> {
        Binding(
            get: { Double(controller.pose[axis]) },
            set: { newValue in controller.setAxis(axis, to: Int(newValue.rounded())) }
        )
    }

    var body: some View {
        HorusCard(accent: HorusPalette.cyan, isHighlighted: isEditing) {
            HStack(alignment: .center, spacing: HorusSpacing.md) {
                gauge

                VStack(alignment: .leading, spacing: HorusSpacing.xs) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(loc.t(axis.localizationKey))
                            .font(HorusTypography.cardTitle)
                            .foregroundStyle(HorusPalette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        Spacer(minLength: HorusSpacing.xs)

                        Text(loc.degrees(value))
                            .font(HorusTypography.readout)
                            .foregroundStyle(isEditing ? HorusPalette.cyan : HorusPalette.textPrimary)
                    }

                    Slider(value: sliderBinding,
                           in: Double(axis.range.lowerBound)...Double(axis.range.upperBound),
                           step: 1,
                           onEditingChanged: { editing in
                               isEditing = editing
                               if editing { Haptics.selectionChanged() }
                           })
                    .tint(HorusPalette.cyan)
                    .disabled(!controller.canControl)

                    HStack {
                        Text(loc.degrees(axis.range.lowerBound))
                        Spacer(minLength: 0)
                        Text(loc.degrees(axis.range.upperBound))
                    }
                    .font(.caption2)
                    .foregroundStyle(HorusPalette.textSecondary)
                    .accessibilityHidden(true)
                }
            }
        }
        .opacity(controller.canControl ? 1 : 0.55)
        .horusAnimation(.easeOut(duration: 0.18), value: value, reduceMotion: reduceMotion)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(loc.t(axis.localizationKey))
        .accessibilityValue(loc.degrees(value))
    }

    private var gauge: some View {
        ZStack {
            ArcGauge(progress: axis.normalized(value),
                     tint: isEditing ? HorusPalette.cyan : HorusPalette.gold,
                     lineWidth: 5,
                     isActive: controller.canControl)
                .frame(width: 52, height: 52)

            Text(loc.number(value))
                .font(HorusTypography.readoutSmall)
                .foregroundStyle(HorusPalette.textPrimary)
        }
        .accessibilityHidden(true)
    }
}

struct SpeedControlCard: View {
    @EnvironmentObject private var controller: ArmController
    @EnvironmentObject private var loc: LocalizationManager

    @State private var isEditing = false

    private var binding: Binding<Double> {
        Binding(
            get: { Double(controller.speed) },
            set: { newValue in controller.setSpeed(Int(newValue.rounded())) }
        )
    }

    var body: some View {
        HorusCard(accent: HorusPalette.gold, isHighlighted: isEditing) {
            HStack(alignment: .firstTextBaseline) {
                HorusSectionHeader(title: loc.t("speed"),
                                   subtitle: loc.t("speed_subtitle"),
                                   systemImage: "gauge.with.dots.needle.67percent")

                Text(loc.ltr("\(controller.speed) °/s"))
                    .font(HorusTypography.readoutSmall)
                    .foregroundStyle(isEditing ? HorusPalette.gold : HorusPalette.textPrimary)
                    .layoutPriority(1)
            }

            Slider(value: binding,
                   in: Double(ArmCommand.speedRange.lowerBound)...Double(ArmCommand.speedRange.upperBound),
                   step: 1,
                   onEditingChanged: { editing in
                       isEditing = editing
                       if editing {
                           Haptics.selectionChanged()
                       } else {
                           // SPEED: is transmitted once, when the drag ends.
                           controller.commitSpeed()
                       }
                   })
            .tint(HorusPalette.gold)
            .disabled(!controller.canControl)
            .accessibilityLabel(loc.t("speed"))
            .accessibilityValue(loc.ltr("\(controller.speed)"))
        }
        .opacity(controller.canControl ? 1 : 0.55)
    }
}
