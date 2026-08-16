//
//  ArmSilhouetteView.swift
//  HORUS ARM
//
//  A compact silhouette of the EEZYbotARM MK2 drawn from the four joint
//  angles. This is a state visualization built from simple vector segments,
//  not a kinematic or physics simulation.
//

import SwiftUI

struct ArmSilhouetteView: View {
    let pose: ArmPose
    var isLive: Bool = true
    /// Fixed height, or nil to fill the space the layout offers.
    var height: CGFloat? = 148

    @EnvironmentObject private var loc: LocalizationManager

    var body: some View {
        Canvas { context, size in
            draw(in: &context, size: size)
        }
        .frame(height: height)
        .frame(maxWidth: .infinity, maxHeight: height == nil ? .infinity : nil)
        .background {
            RoundedRectangle(cornerRadius: HorusRadius.control, style: .continuous)
                .fill(HorusPalette.obsidian.opacity(0.55))
                .overlay {
                    RoundedRectangle(cornerRadius: HorusRadius.control, style: .continuous)
                        .strokeBorder(HorusPalette.hairline, lineWidth: 0.8)
                }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc.t("silhouette_label"))
        .accessibilityValue(
            ArmAxis.allCases
                .map { "\(loc.t($0.localizationKey)) \(loc.degrees(pose[$0]))" }
                .joined(separator: ", ")
        )
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let unit = min(size.width, size.height * 1.6)
        let pivot = CGPoint(x: size.width / 2, y: size.height * 0.84)

        let link1 = Double(unit) * 0.30
        let link2 = Double(unit) * 0.25
        let jaw = Double(unit) * 0.10

        // Base yaw is shown as horizontal foreshortening plus a pointer on the
        // base plate — enough to read the axis without faking 3D.
        let yaw = Double(pose.base - 90) * .pi / 180
        let xScale = max(cos(yaw), 0.20)

        let shoulderAngle = Double(pose.shoulder) * .pi / 180
        let elbowAngle = shoulderAngle - (Double(pose.elbow) - 20) * .pi / 180

        let p0 = pivot
        let p1 = CGPoint(x: p0.x + CGFloat(cos(shoulderAngle) * link1 * xScale),
                         y: p0.y - CGFloat(sin(shoulderAngle) * link1))
        let p2 = CGPoint(x: p1.x + CGFloat(cos(elbowAngle) * link2 * xScale),
                         y: p1.y - CGFloat(sin(elbowAngle) * link2))

        let linkColor = isLive ? HorusPalette.gold : HorusPalette.textSecondary
        let jointColor = isLive ? HorusPalette.cyan : HorusPalette.textSecondary

        // Ground line.
        var ground = Path()
        ground.move(to: CGPoint(x: size.width * 0.12, y: pivot.y + 10))
        ground.addLine(to: CGPoint(x: size.width * 0.88, y: pivot.y + 10))
        context.stroke(ground, with: .color(HorusPalette.hairline), lineWidth: 1)

        // Base plate.
        let plateWidth = Double(unit) * 0.34
        let plateHeight = Double(unit) * 0.09
        let plateRect = CGRect(x: pivot.x - CGFloat(plateWidth / 2),
                               y: pivot.y - CGFloat(plateHeight / 2),
                               width: CGFloat(plateWidth),
                               height: CGFloat(plateHeight))
        context.stroke(Path(ellipseIn: plateRect),
                       with: .color(HorusPalette.textSecondary.opacity(0.55)),
                       lineWidth: 1.2)

        // Yaw pointer inside the base plate.
        var pointer = Path()
        pointer.move(to: pivot)
        pointer.addLine(to: CGPoint(x: pivot.x + CGFloat(sin(yaw) * plateWidth / 2),
                                    y: pivot.y - CGFloat(cos(yaw) * plateHeight / 2)))
        context.stroke(pointer, with: .color(jointColor.opacity(0.9)), lineWidth: 2)

        // Upper and fore arm.
        var arm = Path()
        arm.move(to: p0)
        arm.addLine(to: p1)
        arm.addLine(to: p2)

        if isLive {
            context.stroke(arm,
                           with: .color(linkColor.opacity(0.22)),
                           style: StrokeStyle(lineWidth: 12, lineCap: .round, lineJoin: .round))
        }
        context.stroke(arm,
                       with: .color(linkColor),
                       style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))

        // Gripper jaws: opening scales with the gripper angle.
        let openness = Double(ArmAxis.gripper.normalized(pose.gripper))
        let half = (3.0 + openness * 24.0) * .pi / 180
        for sign in [-1.0, 1.0] {
            let angle = elbowAngle + sign * half
            var jawPath = Path()
            jawPath.move(to: p2)
            jawPath.addLine(to: CGPoint(x: p2.x + CGFloat(cos(angle) * jaw * xScale),
                                        y: p2.y - CGFloat(sin(angle) * jaw)))
            context.stroke(jawPath,
                           with: .color(jointColor),
                           style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        }

        // Joints.
        for point in [p0, p1, p2] {
            let dotRect = CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)
            context.fill(Path(ellipseIn: dotRect), with: .color(HorusPalette.obsidian))
            context.stroke(Path(ellipseIn: dotRect), with: .color(jointColor), lineWidth: 1.6)
        }
    }
}
