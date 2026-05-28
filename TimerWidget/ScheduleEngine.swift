// TimerWidget/ScheduleEngine.swift
import Foundation

struct ScheduleState {
    enum Phase: Equatable { case work, shortBreak, longBreak }

    let phase: Phase
    let secondsRemainingInPhase: Int
    let pomodorosCompletedThisCycle: Int  // 0–5
    let currentPomodoroNumber: Int?       // 1–5 during work, nil during any break
    let secondsToNextBreak: Int           // during work: secs until next break (short or long)
    let secondsToNextLongBreak: Int       // during long break: secs until it ends; otherwise: secs until next one starts
}

enum ScheduleEngine {
    typealias Phase = ScheduleState.Phase

    static let cycleDurationSeconds = 180 * 60

    static let segments: [(Phase, Int)] = [
        (.longBreak,   35 * 60),
        (.work,        25 * 60), (.shortBreak,  5 * 60),
        (.work,        25 * 60), (.shortBreak,  5 * 60),
        (.work,        25 * 60), (.shortBreak,  5 * 60),
        (.work,        25 * 60), (.shortBreak,  5 * 60),
        (.work,        25 * 60),
    ]

    static func state(at date: Date) -> ScheduleState {
        let startOfDay = Calendar.current.startOfDay(for: date)
        let secondsIntoCycle = Int(date.timeIntervalSince(startOfDay)) % cycleDurationSeconds

        var elapsed = 0
        var pomosCompleted = 0

        for (index, (phase, duration)) in segments.enumerated() {
            if secondsIntoCycle < elapsed + duration {
                let remaining = elapsed + duration - secondsIntoCycle
                let currentPomo: Int? = phase == .work ? pomosCompleted + 1 : nil

                // During long break: secondsToNextLongBreak = time until this break ends
                let secondsToNextLongBreak: Int
                if phase == .longBreak {
                    secondsToNextLongBreak = remaining
                } else {
                    // Scan forward to find the next long break segment
                    var toNextLong = remaining
                    var j = index + 1
                    while j < segments.count {
                        let (nextPhase, nextDur) = segments[j]
                        if nextPhase == .longBreak { break }
                        toNextLong += nextDur
                        j += 1
                    }
                    // If j >= count, the long break starts immediately after pomo 5
                    secondsToNextLongBreak = toNextLong
                }

                return ScheduleState(
                    phase: phase,
                    secondsRemainingInPhase: remaining,
                    pomodorosCompletedThisCycle: pomosCompleted,
                    currentPomodoroNumber: currentPomo,
                    secondsToNextBreak: remaining,     // for work: = time to next break
                    secondsToNextLongBreak: secondsToNextLongBreak
                )
            }
            if phase == .work { pomosCompleted += 1 }
            elapsed += duration
        }

        fatalError("ScheduleEngine: cycle computation error — secondsIntoCycle=\(secondsIntoCycle)")
    }
}
