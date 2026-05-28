import SwiftUI

struct StatsView: View {
    let state: ScheduleState

    private static let workColor  = Color(hex: "#6ec47a")
    private static let breakColor = Color(hex: "#e88a9a")
    private static let labelColor = Color(hex: "#888888")

    var body: some View {
        switch state.phase {
        case .longBreak:
            singleStat(label: "break ends", value: formatted(state.secondsRemainingInPhase), color: Self.breakColor)

        case .shortBreak:
            HStack(spacing: 16) {
                statColumn(label: "break ends",  value: formatted(state.secondsRemainingInPhase), color: Self.breakColor)
                Divider().frame(height: 28).background(Color(hex: "#3a3a3c"))
                statColumn(label: "long break",  value: formatted(state.secondsToNextLongBreak),  color: .white)
            }

        case .work where state.currentPomodoroNumber == 5:
            singleStat(label: "long break", value: formatted(state.secondsToNextLongBreak), color: .white)

        case .work:
            HStack(spacing: 16) {
                statColumn(label: "next break", value: formatted(state.secondsToNextBreak),     color: Self.workColor)
                Divider().frame(height: 28).background(Color(hex: "#3a3a3c"))
                statColumn(label: "long break", value: formatted(state.secondsToNextLongBreak), color: .white)
            }
        }
    }

    private func singleStat(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 18, weight: .semibold, design: .monospaced)).foregroundColor(color)
            Text(label).font(.system(size: 10)).foregroundColor(Self.labelColor)
        }
    }

    private func statColumn(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 16, weight: .semibold, design: .monospaced)).foregroundColor(color)
            Text(label).font(.system(size: 10)).foregroundColor(Self.labelColor)
        }
    }

    private func formatted(_ seconds: Int) -> String {
        let h = seconds / 3600, m = (seconds % 3600) / 60, s = seconds % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s)
                     : String(format: "%d:%02d", m, s)
    }
}
