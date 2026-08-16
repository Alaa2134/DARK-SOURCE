//
//  HorusMark.swift
//  HORUS ARM
//
//  The original HORUS mark: a symmetric falcon insignia built from a crest, a
//  spear-shaped body and three tapering feather bars per wing. It is pure
//  vector geometry defined in a unit square, so it renders identically at
//  16 pt in a toolbar and at 1024 px in the app icon.
//
//  The geometry is original work for the HORUS Robotics student team and is
//  not derived from any existing university or commercial logo.
//

import SwiftUI

enum HorusMarkGeometry {
    typealias Point = (x: Double, y: Double)

    /// Falcon head, narrowing to a beak.
    static let head: [Point] = [
        (0.500, 0.052),
        (0.542, 0.088),
        (0.550, 0.150),
        (0.500, 0.212),
        (0.450, 0.150),
        (0.458, 0.088)
    ]

    /// Chest, waist and tail fan.
    static let body: [Point] = [
        (0.464, 0.220),
        (0.536, 0.220),
        (0.554, 0.334),
        (0.528, 0.560),
        (0.538, 0.688),
        (0.500, 0.772),
        (0.462, 0.688),
        (0.472, 0.560),
        (0.446, 0.334)
    ]

    /// Right wing: a swept leading edge and four feather points along the
    /// trailing edge.
    static let rightWing: [Point] = [
        (0.535, 0.286),
        (0.988, 0.152),
        (0.944, 0.246),
        (0.882, 0.224),
        (0.845, 0.320),
        (0.784, 0.292),
        (0.737, 0.394),
        (0.673, 0.362),
        (0.620, 0.468),
        (0.535, 0.428)
    ]

    /// The left wing is the exact mirror of the right one.
    static var leftWing: [Point] {
        rightWing.map { (x: 1 - $0.x, y: $0.y) }
    }

    /// Vertical centre of the geometry, used to balance it in a square frame.
    static let verticalCenter: Double = 0.412

    /// Every closed polygon making up the mark.
    static var polygons: [[Point]] {
        [head, body, rightWing, leftWing]
    }
}

/// The HORUS falcon mark as a fillable / strokable SwiftUI shape.
struct HorusMarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let side = min(rect.width, rect.height)
        guard side > 0 else { return path }
        let originX = rect.minX + (rect.width - side) / 2
        // Balance the mark vertically: its geometry is wider than it is tall.
        let originY = rect.minY + rect.height / 2 - CGFloat(HorusMarkGeometry.verticalCenter) * side

        for polygon in HorusMarkGeometry.polygons {
            guard let first = polygon.first else { continue }
            path.move(to: CGPoint(x: originX + first.x * side,
                                  y: originY + first.y * side))
            for point in polygon.dropFirst() {
                path.addLine(to: CGPoint(x: originX + point.x * side,
                                         y: originY + point.y * side))
            }
            path.closeSubpath()
        }
        return path
    }
}

/// The mark rendered in gold, with an optional cyan energy edge.
struct HorusMarkView: View {
    var size: CGFloat = 44
    var showsEnergyEdge: Bool = false
    var isGlowing: Bool = true

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            HorusMarkShape()
                .fill(HorusPalette.goldGradient)

            if showsEnergyEdge {
                HorusMarkShape()
                    .stroke(HorusPalette.cyan.opacity(0.75), lineWidth: max(size * 0.012, 0.6))
                    .blendMode(reduceTransparency ? .normal : .plusLighter)
            }
        }
        .frame(width: size, height: size)
        .horusGlow(HorusPalette.gold, radius: size * 0.22, isActive: isGlowing)
        .accessibilityHidden(true)
    }
}

#Preview {
    ZStack {
        HorusPalette.obsidian.ignoresSafeArea()
        VStack(spacing: 24) {
            HorusMarkView(size: 160, showsEnergyEdge: true)
            HorusMarkView(size: 44)
            HorusMarkView(size: 18, isGlowing: false)
        }
    }
}
