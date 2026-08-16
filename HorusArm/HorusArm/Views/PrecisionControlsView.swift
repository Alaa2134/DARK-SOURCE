//
//  PrecisionControlsView.swift
//  HORUS ARM
//
//  Precision mode: one compact card per axis with a one-degree slider and an
//  arc gauge, plus the movement speed control shared by both modes.
//

import SwiftUI

/// Portrait stack: all four axes.
struct PrecisionControlsView: View {
    var body: some View {
        VStack(spacing: HorusSpacing.xs) {
            ForEach(ArmAxis.allCases) { axis in
                AxisSliderCard(axis: axis)
            }
        }
    }
}

/// Landscape column: a subset of the axes.
struct PrecisionColumn: View {
    let axes: [ArmAxis]

    var body: some View {
        VStack(spacing: HorusSpacing.xs) {
            ForEach(axes) { axis in
                AxisSliderCard(axis: axis)
            }
        }
    }
}

struct AxisSliderCard: View {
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
        HStack(spacing: HorusSpacing.sm) {
            gauge

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(loc.t(axis.localizationKey))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(HorusPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    Spacer(minLength: HorusSpacing.xs)

                    Text(loc.degrees(value))
                        .font(HorusTypography.readoutSmall)
                        .foregroundStyle(isEditing ? HorusPalette.cyan : HorusPalette.textSecondary)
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
            }
        }
        .padding(.horizontal, HorusSpacing.sm)
        .padding(.vertical, HorusSpacing.xs)
        .horusCard(cornerRadius: HorusRadius.control,
                   accent: HorusPalette.cyan,
                   isHighlighted: isEditing)
        .opacity(controller.canControl ? 1 : 0.5)
        .horusAnimation(.easeOut(duration: 0.15), value: value, reduceMotion: reduceMotion)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(loc.t(axis.localizationKey))
        .accessibilityValue(loc.degrees(value))
    }

    private var gauge: some View {
        ZStack {
            ArcGauge(progress: axis.normalized(value),
                     tint: isEditing ? HorusPalette.cyan : HorusPalette.gold,
                     lineWidth: 4,
                     isActive: controller.canControl)
                .frame(width: 44, height: 44)

            Text(loc.number(value))
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(HorusPalette.textPrimary)
        }
        .accessibilityHidden(true)
    }
}

/// Movement speed. Transmitted once, when the drag ends.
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
        HStack(spacing: HorusSpacing.sm) {
            Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(HorusPalette.gold)

            Text(loc.t("speed"))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(HorusPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Slider(value: binding,
                   in: Double(ArmCommand.speedRange.lowerBound)...Double(ArmCommand.speedRange.upperBound),
                   step: 1,
                   onEditingChanged: { editing in
                       isEditing = editing
                       if editing {
                           Haptics.selectionChanged()
                       } else {
                           controller.commitSpeed()
                       }
                   })
            .tint(HorusPalette.gold)
            .disabled(!controller.canControl)
            .accessibilityLabel(loc.t("speed"))
            .accessibilityValue(loc.number(controller.speed))

            Text(loc.number(controller.speed))
                .font(HorusTypography.readoutSmall)
                .foregroundStyle(isEditing ? HorusPalette.gold : HorusPalette.textSecondary)
                .frame(minWidth: 34, alignment: .trailing)
        }
        .padding(.horizontal, HorusSpacing.sm)
        .padding(.vertical, HorusSpacing.xs)
        .horusCard(cornerRadius: HorusRadius.control,
                   accent: HorusPalette.gold,
                   isHighlighted: isEditing)
        .opacity(controller.canControl ? 1 : 0.5)
    }
}
