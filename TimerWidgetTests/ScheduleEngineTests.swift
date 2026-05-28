// TimerWidgetTests/ScheduleEngineTests.swift
import XCTest
@testable import TimerWidget

final class ScheduleEngineTests: XCTestCase {

    // Returns a Date for a specific time on 2024-01-01 in the current calendar
    func date(hour: Int, minute: Int, second: Int = 0) -> Date {
        var comps = DateComponents()
        comps.year = 2024; comps.month = 1; comps.day = 1
        comps.hour = hour; comps.minute = minute; comps.second = second
        return Calendar.current.date(from: comps)!
    }

    // 00:00 — start of cycle → long break, 35 min remaining
    func testMidnightIsLongBreak() {
        let s = ScheduleEngine.state(at: date(hour: 0, minute: 0))
        XCTAssertEqual(s.phase, .longBreak)
        XCTAssertEqual(s.secondsRemainingInPhase, 35 * 60)
        XCTAssertEqual(s.pomodorosCompletedThisCycle, 0)
        XCTAssertNil(s.currentPomodoroNumber)
        XCTAssertEqual(s.secondsToNextLongBreak, 35 * 60)
    }

    // 00:35 — start of pomo 1
    func testPomoOneStart() {
        let s = ScheduleEngine.state(at: date(hour: 0, minute: 35))
        XCTAssertEqual(s.phase, .work)
        XCTAssertEqual(s.secondsRemainingInPhase, 25 * 60)
        XCTAssertEqual(s.currentPomodoroNumber, 1)
        XCTAssertEqual(s.pomodorosCompletedThisCycle, 0)
        XCTAssertEqual(s.secondsToNextBreak, 25 * 60)
        XCTAssertEqual(s.secondsToNextLongBreak, (25 + 5 + 25 + 5 + 25 + 5 + 25 + 5 + 25) * 60) // 145 min = 8700s
    }

    // 01:00 — end of pomo 1, start of short break 1
    func testShortBreakOneStart() {
        let s = ScheduleEngine.state(at: date(hour: 1, minute: 0))
        XCTAssertEqual(s.phase, .shortBreak)
        XCTAssertEqual(s.secondsRemainingInPhase, 5 * 60)
        XCTAssertEqual(s.pomodorosCompletedThisCycle, 1)
        XCTAssertNil(s.currentPomodoroNumber)
    }

    // 01:47:30 — midway through pomo 3 (pomo3 starts at 01:35)
    func testPomoThreeMidway() {
        // Pomo 3 starts at: 35 + 25 + 5 + 25 + 5 = 95 min = 01:35:00
        // At 01:47:30 → 12m 30s into a 25m segment → remaining = 1500 - 750 = 750s
        let s = ScheduleEngine.state(at: date(hour: 1, minute: 47, second: 30))
        XCTAssertEqual(s.phase, .work)
        XCTAssertEqual(s.currentPomodoroNumber, 3)
        XCTAssertEqual(s.pomodorosCompletedThisCycle, 2)
        XCTAssertEqual(s.secondsRemainingInPhase, 750)
        XCTAssertEqual(s.secondsToNextLongBreak, 750 + (5 + 25 + 5 + 25) * 60) // 750 + 3600 = 4350
    }

    // 02:35 — start of pomo 5 (long break follows directly)
    func testPomoFiveStart() {
        // Pomo 5 starts at: 35 + (25+5)*4 = 35 + 120 = 155 min = 02:35:00
        let s = ScheduleEngine.state(at: date(hour: 2, minute: 35))
        XCTAssertEqual(s.phase, .work)
        XCTAssertEqual(s.currentPomodoroNumber, 5)
        XCTAssertEqual(s.pomodorosCompletedThisCycle, 4)
        XCTAssertEqual(s.secondsToNextBreak, 25 * 60)
        XCTAssertEqual(s.secondsToNextLongBreak, 25 * 60) // long break starts right after pomo5
    }

    // 03:00 — start of cycle 2 → long break again
    func testCycleRepeat() {
        let s = ScheduleEngine.state(at: date(hour: 3, minute: 0))
        XCTAssertEqual(s.phase, .longBreak)
        XCTAssertEqual(s.secondsRemainingInPhase, 35 * 60)
        XCTAssertEqual(s.pomodorosCompletedThisCycle, 0)
    }

    // 13:35 — pomo 3 of afternoon cycle (95 min into cycle starting at 12:00)
    func testAfternoonCycle() {
        let s = ScheduleEngine.state(at: date(hour: 13, minute: 35))
        XCTAssertEqual(s.phase, .work)
        XCTAssertEqual(s.currentPomodoroNumber, 3)
    }
}
