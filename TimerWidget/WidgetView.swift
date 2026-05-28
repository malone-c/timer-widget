import SwiftUI

struct WidgetView: View {
    @StateObject private var clock = TickClock()

    var body: some View {
        let state = ScheduleEngine.state(at: clock.now)
        VStack(spacing: 8) {
            ClockView(date: clock.now)
                .frame(width: 220, height: 220)
            pomoDots(state: state)
            StatsView(state: state)
        }
        .padding(16)
        .background(Color(hex: "#2c2c2e"))
    }

    @ViewBuilder
    private func pomoDots(state: ScheduleState) -> some View {
        HStack(spacing: 6) {
            ForEach(1...5, id: \.self) { i in
                Circle()
                    .fill(dotColor(for: i, state: state))
                    .frame(width: 8, height: 8)
            }
        }
    }

    private func dotColor(for index: Int, state: ScheduleState) -> Color {
        let completed = state.pomodorosCompletedThisCycle
        let current   = state.currentPomodoroNumber

        if index <= completed {
            return Color(hex: "#6ec47a")  // completed: green
        } else if let current = current, index == current {
            return Color(hex: "#6ec47a").opacity(0.5)  // in progress: dim green
        } else {
            return Color(hex: "#444444")  // pending: dark gray
        }
    }
}
