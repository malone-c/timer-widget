// TimerWidget/ClockView.swift
import SwiftUI

struct ClockView: View {
    let date: Date

    // Full 12-hour ring: 4 complete 180-min cycles
    private static let ringSegments: [(ScheduleState.Phase, Int)] = {
        let cycle: [(ScheduleState.Phase, Int)] = [
            (.longBreak,  35 * 60), (.work, 25 * 60), (.shortBreak,  5 * 60),
            (.work,       25 * 60), (.shortBreak,  5 * 60), (.work, 25 * 60),
            (.shortBreak,  5 * 60), (.work, 25 * 60), (.shortBreak,  5 * 60),
            (.work,       25 * 60),
        ]
        return Array(repeating: cycle, count: 4).flatMap { $0 }
    }()

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            drawRing(context: context, center: center)
            drawTicksAndLabels(context: context, center: center)
            drawNeedle(context: context, center: center)
        }
    }

    // Converts a time position in the 12-hour half (in seconds) to a canvas angle in degrees.
    // 0s = top (12 o'clock). Increases clockwise.
    private func ringAngle(_ seconds: Int) -> Double {
        (Double(seconds) / 43200.0) * 360.0 - 90.0
    }

    private func drawRing(context: GraphicsContext, center: CGPoint) {
        let radius: CGFloat = 84
        let lineWidth: CGFloat = 16
        var elapsed = 0

        for (phase, duration) in Self.ringSegments {
            let start = ringAngle(elapsed)
            let end   = ringAngle(elapsed + duration)

            var path = Path()
            // clockwise: false draws clockwise on screen (flipped coordinate system)
            path.addArc(center: center, radius: radius,
                        startAngle: .degrees(start), endAngle: .degrees(end),
                        clockwise: false)

            let (hexColor, opacity): (String, Double) = switch phase {
            case .work:       ("#6ec47a", 1.0)
            case .shortBreak: ("#e88a9a", 0.85)
            case .longBreak:  ("#e88a9a", 1.0)
            }
            context.stroke(path, with: .color(Color(hex: hexColor).opacity(opacity)),
                           style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
            elapsed += duration
        }
    }

    private func drawTicksAndLabels(context: GraphicsContext, center: CGPoint) {
        let isPM = Calendar.current.component(.hour, from: date) >= 12
        let outerR: CGFloat = 84 + 8 + 6   // ring outer edge + gap
        let innerR: CGFloat = 84 - 8 - 3   // ring inner edge + gap
        let labelR: CGFloat = 84 + 8 + 16  // beyond ticks

        for h in 0..<12 {
            let angleDeg = Double(h) / 12.0 * 360.0 - 90.0
            let rad = angleDeg * .pi / 180.0
            let cos = Foundation.cos(rad), sin = Foundation.sin(rad)

            var tick = Path()
            tick.move(to:    CGPoint(x: center.x + outerR * cos, y: center.y + outerR * sin))
            tick.addLine(to: CGPoint(x: center.x + innerR * cos, y: center.y + innerR * sin))
            context.stroke(tick, with: .color(Color(hex: "#555555")), lineWidth: 1)

            let label = isPM ? (h == 0 ? "12" : "\(h + 12)") : "\(h)"
            let labelPt = CGPoint(x: center.x + labelR * cos, y: center.y + labelR * sin)
            context.draw(
                Text(label).font(.system(size: 9)).foregroundColor(Color(hex: "#666666")),
                at: labelPt, anchor: .center
            )
        }
    }

    private func drawNeedle(context: GraphicsContext, center: CGPoint) {
        let cal = Calendar.current
        let hour   = cal.component(.hour,   from: date) % 12
        let minute = cal.component(.minute, from: date)
        let second = cal.component(.second, from: date)

        let secondsInHalf = Double(hour * 3600 + minute * 60 + second)
        let angleDeg = (secondsInHalf / 43200.0) * 360.0 - 90.0
        let rad = angleDeg * .pi / 180.0

        let tip = CGPoint(x: center.x + 72 * Foundation.cos(rad),
                          y: center.y + 72 * Foundation.sin(rad))
        var needle = Path()
        needle.move(to: center)
        needle.addLine(to: tip)
        context.stroke(needle, with: .color(.white),
                       style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

        context.fill(
            Circle().path(in: CGRect(x: center.x - 4, y: center.y - 4, width: 8, height: 8)),
            with: .color(.white)
        )
    }
}
