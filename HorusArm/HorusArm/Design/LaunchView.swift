//
//  LaunchView.swift
//  HORUS ARM
//
//  The launch sequence: the gold falcon outline draws on, a cyan energy pulse
//  travels through it, then the wordmark and the Arabic tagline fade in.
//  The whole sequence finishes in under 1.5 s, and collapses to a short fade
//  when Reduce Motion is enabled.
//

import SwiftUI

struct LaunchView: View {
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var outlineProgress: CGFloat = 0
    @State private var fillOpacity: Double = 0
    @State private var pulseOffset: CGFloat = -1
    @State private var pulseOpacity: Double = 0
    @State private var textOpacity: Double = 0
    @State private var textOffset: CGFloat = 10

    private let markSize: CGFloat = 148

    var body: some View {
        ZStack {
            HorusPalette.backgroundGradient
                .ignoresSafeArea()

            VStack(spacing: HorusSpacing.lg) {
                ZStack {
                    HorusMarkShape()
                        .trim(from: 0, to: outlineProgress)
                        .stroke(HorusPalette.gold,
                                style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

                    HorusMarkShape()
                        .fill(HorusPalette.goldGradient)
                        .opacity(fillOpacity)

                    HorusMarkShape()
                        .fill(HorusPalette.cyan)
                        .opacity(pulseOpacity)
                        .mask {
                            LinearGradient(stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: .white, location: 0.45),
                                .init(color: .white, location: 0.55),
                                .init(color: .clear, location: 1.0)
                            ], startPoint: .top, endPoint: .bottom)
                            .frame(width: markSize, height: markSize * 0.55)
                            .offset(y: pulseOffset * markSize)
                        }
                }
                .frame(width: markSize, height: markSize)
                .horusGlow(HorusPalette.gold, radius: 26, isActive: fillOpacity > 0.4)

                VStack(spacing: HorusSpacing.xs) {
                    Text(verbatim: "HORUS ARM")
                        .font(HorusTypography.wordmark(32))
                        .tracking(4)
                        .foregroundStyle(HorusPalette.textPrimary)

                    Text(verbatim: "دقة تتحرك")
                        .font(.title3.weight(.medium))
                        .foregroundStyle(HorusPalette.gold)

                    Text(verbatim: "HORUS ROBOTICS")
                        .font(.caption.weight(.semibold))
                        .tracking(2.5)
                        .foregroundStyle(HorusPalette.textSecondary)
                        .padding(.top, 2)
                }
                .opacity(textOpacity)
                .offset(y: reduceMotion ? 0 : textOffset)
            }
            .padding(HorusSpacing.xl)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("HORUS ARM")
        .onAppear(perform: runSequence)
    }

    private func runSequence() {
        guard !reduceMotion else {
            outlineProgress = 1
            withAnimation(.easeOut(duration: 0.28)) {
                fillOpacity = 1
                textOpacity = 1
            }
            finish(after: 0.75)
            return
        }

        // 1. Draw the falcon outline.
        withAnimation(.easeInOut(duration: 0.55)) {
            outlineProgress = 1
        }

        // 2. Fill it with gold.
        withAnimation(.easeOut(duration: 0.3).delay(0.42)) {
            fillOpacity = 1
        }

        // 3. Cyan energy pulse sweeps through the mark.
        withAnimation(.easeIn(duration: 0.12).delay(0.5)) {
            pulseOpacity = 0.9
        }
        withAnimation(.easeInOut(duration: 0.5).delay(0.5)) {
            pulseOffset = 1
        }
        withAnimation(.easeOut(duration: 0.18).delay(0.9)) {
            pulseOpacity = 0
        }

        // 4. Wordmark and tagline.
        withAnimation(.easeOut(duration: 0.35).delay(0.82)) {
            textOpacity = 1
            textOffset = 0
        }

        finish(after: 1.42)
    }

    private func finish(after delay: TimeInterval) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            onFinished()
        }
    }
}

#Preview {
    LaunchView(onFinished: {})
}
