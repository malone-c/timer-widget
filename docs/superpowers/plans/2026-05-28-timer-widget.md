# Timer Widget Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a macOS desktop widget that shows a live 12-hour Pomodoro cycle clock, always visible beneath app windows, updating every second.

**Architecture:** A borderless `NSPanel` at desktop window level hosts a SwiftUI view via `NSHostingController`. A 1-second `Combine` timer drives redraws. All schedule logic is stateless — computed purely from the current time against a midnight-anchored 180-minute repeating cycle.

**Tech Stack:** Swift 5.9+, SwiftUI, AppKit (NSPanel), Combine, XCTest, ServiceManagement

---

## File Map

| File | Responsibility |
|------|---------------|
| `TimerWidget/TimerWidgetApp.swift` | `@main` entry, `AppDelegate`, login item registration |
| `TimerWidget/ScheduleEngine.swift` | Pure schedule computation from `Date` |
| `TimerWidget/TickClock.swift` | `ObservableObject` wrapping a 1-second `Timer.publish` |
| `TimerWidget/DesktopWidgetWindow.swift` | `NSPanel` subclass at desktop level, drag + position persistence |
| `TimerWidget/WidgetView.swift` | Root SwiftUI view, owns `TickClock`, composes clock + stats |
| `TimerWidget/ClockView.swift` | `Canvas`-based 12-hour cycle clock ring + needle |
| `TimerWidget/StatsView.swift` | Pomodoro dots + countdown labels |
| `TimerWidget/ColorExtensions.swift` | `Color(hex:)` convenience init |
| `TimerWidget/Info.plist` | `LSUIElement = YES` |
| `TimerWidgetTests/ScheduleEngineTests.swift` | Unit tests for schedule computation |

---

## Task 1: Xcode Project Setup

**Files:**
- Create: `TimerWidget.xcodeproj` (via Xcode GUI)
- Create: `TimerWidget/Info.plist`
- Create: `.gitignore`

- [ ] **Step 1: Create Xcode project**

  In Xcode: File → New → Project → macOS → App
  - Product Name: `TimerWidget`
  - Bundle Identifier: `com.cm.TimerWidget`
  - Interface: SwiftUI
  - Language: Swift
  - Uncheck "Include Tests" (we'll add the test target manually)
  - Save to `~/dev/timer-widget/`

  Then: delete the generated `ContentView.swift` and `TimerWidgetApp.swift` (we'll write our own).

- [ ] **Step 2: Set deployment target**

  Select the `TimerWidget` target → General → Minimum Deployments → macOS 13.0

- [ ] **Step 3: Remove App Sandbox**

  Select the `TimerWidget` target → Signing & Capabilities → click the `–` button next to App Sandbox to remove it. (Desktop-level window manipulation requires no sandbox.)

- [ ] **Step 4: Add unit test target**

  File → New → Target → macOS → Unit Testing Bundle
  - Product Name: `TimerWidgetTests`
  - Target to be tested: `TimerWidget`

- [ ] **Step 5: Edit Info.plist to hide dock icon**

  Open `TimerWidget/Info.plist`, add a new row:
  - Key: `Application is agent (UIElement)` → Boolean → `YES`

  (This is the human-readable name for `LSUIElement`.)

- [ ] **Step 6: Create .gitignore**

  Create `~/dev/timer-widget/.gitignore`:

  ```
  .DS_Store
  *.xcuserstate
  xcuserdata/
  DerivedData/
  .build/
  .superpowers/
  ```

- [ ] **Step 7: Commit**

  ```bash
  cd ~/dev/timer-widget
  git add .gitignore TimerWidget.xcodeproj TimerWidget/Info.plist
  git commit -m "Set up Xcode project"
  ```

---

## Task 2: ColorExtensions

**Files:**
- Create: `TimerWidget/ColorExtensions.swift`

- [ ] **Step 1: Create the file**

  ```swift
  // TimerWidget/ColorExtensions.swift
  import SwiftUI

  extension Color {
      init(hex: String) {
          let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
          var int: UInt64 = 0
          Scanner(string: hex).scanHexInt64(&int)
          let r = Double((int >> 16) & 0xFF) / 255
          let g = Double((int >> 8) & 0xFF) / 255
          let b = Double(int & 0xFF) / 255
          self.init(red: r, green: g, blue: b)
      }
  }
  ```

- [ ] **Step 2: Add file to Xcode target**

  In Xcode: right-click `TimerWidget` group → Add Files → select `ColorExtensions.swift`, ensure `TimerWidget` target is checked.

- [ ] **Step 3: Commit**

  ```bash
  git add TimerWidget/ColorExtensions.swift
  git commit -m "Add Color(hex:) extension"
  ```

---

## Task 3: ScheduleEngine (TDD)

**Files:**
- Create: `TimerWidget/ScheduleEngine.swift`
- Create: `TimerWidgetTests/ScheduleEngineTests.swift`

- [ ] **Step 1: Write ScheduleEngineTests.swift**

  ```swift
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
          // Long break = 4 short breaks + 4 work segments remaining after pomo1
          // = 25*60 + (5+25)*3 + 5*60 + 25*60 = 1500 + 2700 = wait, let's compute:
          // after pomo1: shortBreak1(300) + pomo2(1500) + short2(300) + pomo3(1500) + short3(300) + pomo4(1500) + short4(300) + pomo5(1500) = 7200s
          // secondsToNextLongBreak = 1500 + 7200... no wait:
          // secondsToNextLongBreak = remaining in pomo1 (1500) + sum of remaining segments until longBreak
          // = 1500 + 300 + 1500 + 300 + 1500 + 300 + 1500 + 300 + 1500 = 1500 + 7200 = nope
          // = 25*60 + (5+25)*4 = 1500 + 4*30*60... let me just compute:
          // pomo1 remaining: 1500, then: short1(300)+pomo2(1500)+short2(300)+pomo3(1500)+short3(300)+pomo4(1500)+short4(300)+pomo5(1500)
          // = 1500 + 300+1500+300+1500+300+1500+300+1500 = 1500 + 7200 = 8700? No:
          // 300+1500+300+1500+300+1500+300+1500 = 4*300 + 4*1500 = 1200 + 6000 = 7200
          // secondsToNextLongBreak = 1500 + 7200 = 8700s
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
          // At 01:47:30 → 12m 30s into a 25m segment → 12m 30s elapsed → 12m 30s remaining = 750s
          let s = ScheduleEngine.state(at: date(hour: 1, minute: 47, second: 30))
          XCTAssertEqual(s.phase, .work)
          XCTAssertEqual(s.currentPomodoroNumber, 3)
          XCTAssertEqual(s.pomodorosCompletedThisCycle, 2)
          XCTAssertEqual(s.secondsRemainingInPhase, 750)
          // secondsToNextLongBreak = 750 + short3(300) + pomo4(1500) + short4(300) + pomo5(1500) = 750 + 3600 = 4350? No:
          // 750 + 300 + 1500 + 300 + 1500 = 4350s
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

      // 13:35 — pomo 1 of afternoon cycle (same as 01:35 logic)
      func testAfternoonCycle() {
          let s = ScheduleEngine.state(at: date(hour: 13, minute: 35))
          XCTAssertEqual(s.phase, .work)
          XCTAssertEqual(s.currentPomodoroNumber, 3)
      }
  }
  ```

- [ ] **Step 2: Add test file to Xcode target**

  In Xcode: right-click `TimerWidgetTests` group → Add Files → `ScheduleEngineTests.swift`, ensure `TimerWidgetTests` target is checked.

- [ ] **Step 3: Run tests — confirm they all fail (ScheduleEngine doesn't exist yet)**

  In Xcode: ⌘U or Product → Test
  Expected: build failure — "Cannot find 'ScheduleEngine' in scope"

- [ ] **Step 4: Create ScheduleEngine.swift**

  ```swift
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
  ```

- [ ] **Step 5: Add ScheduleEngine.swift to Xcode target**

  Right-click `TimerWidget` group → Add Files → `ScheduleEngine.swift`, ensure `TimerWidget` target is checked.

- [ ] **Step 6: Run tests — all should pass**

  ⌘U. Expected: all 7 tests pass.

  If `testPomoThreeMidway` fails: double-check that 01:47:30 is 12m30s into pomo3 (pomo3 starts 01:35, 12*60+30 = 750s elapsed, remaining = 1500-750 = 750s ✓).

- [ ] **Step 7: Commit**

  ```bash
  git add TimerWidget/ScheduleEngine.swift TimerWidgetTests/ScheduleEngineTests.swift
  git commit -m "Add ScheduleEngine with tests"
  ```

---

## Task 4: TickClock

**Files:**
- Create: `TimerWidget/TickClock.swift`

- [ ] **Step 1: Create TickClock.swift**

  ```swift
  // TimerWidget/TickClock.swift
  import Combine
  import Foundation

  final class TickClock: ObservableObject {
      @Published var now = Date()
      private var cancellable: AnyCancellable?

      init() {
          cancellable = Timer.publish(every: 1, on: .main, in: .common)
              .autoconnect()
              .sink { [weak self] date in self?.now = date }
      }
  }
  ```

- [ ] **Step 2: Add to Xcode target and commit**

  Add file to `TimerWidget` target.

  ```bash
  git add TimerWidget/TickClock.swift
  git commit -m "Add TickClock"
  ```

---

## Task 5: ClockView

**Files:**
- Create: `TimerWidget/ClockView.swift`

- [ ] **Step 1: Create ClockView.swift**

  ```swift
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
  ```

- [ ] **Step 2: Add to Xcode target**

  Add `ClockView.swift` to `TimerWidget` target.

- [ ] **Step 3: Quick visual check**

  Temporarily add `ClockView(date: Date())` to a SwiftUI Preview, run it, verify the ring segments and needle render correctly. Remove the preview when done.

- [ ] **Step 4: Commit**

  ```bash
  git add TimerWidget/ClockView.swift
  git commit -m "Add ClockView"
  ```

---

## Task 6: StatsView

**Files:**
- Create: `TimerWidget/StatsView.swift`

- [ ] **Step 1: Create StatsView.swift**

  ```swift
  // TimerWidget/StatsView.swift
  import SwiftUI

  struct StatsView: View {
      let state: ScheduleState

      var body: some View {
          VStack(spacing: 12) {
              pomoDots
              countdownRow
          }
          .padding(.top, 12)
      }

      private var pomoDots: some View {
          HStack(spacing: 5) {
              ForEach(1...5, id: \.self) { i in
                  Circle()
                      .fill(dotFill(for: i))
                      .frame(width: 10, height: 10)
                      .shadow(color: dotGlow(for: i), radius: 3)
              }
          }
      }

      private func dotFill(for i: Int) -> Color {
          if i == state.currentPomodoroNumber       { return Color(hex: "#6ec47a") }
          if i <= state.pomodorosCompletedThisCycle { return Color(hex: "#6ec47a") }
          return Color(hex: "#444444")
      }

      private func dotGlow(for i: Int) -> Color {
          i == state.currentPomodoroNumber ? Color.green.opacity(0.7) : .clear
      }

      @ViewBuilder
      private var countdownRow: some View {
          switch state.phase {
          case .work where state.currentPomodoroNumber == 5:
              statItem(label: "long break", value: fmt(state.secondsToNextBreak), color: .white)

          case .work:
              HStack {
                  statItem(label: "next break", value: fmt(state.secondsToNextBreak), color: .white)
                  Spacer()
                  statItem(label: "long break", value: fmt(state.secondsToNextLongBreak), color: .white)
              }

          case .shortBreak:
              HStack {
                  statItem(label: "break ends", value: fmt(state.secondsRemainingInPhase), color: Color(hex: "#e88a9a"))
                  Spacer()
                  statItem(label: "long break", value: fmt(state.secondsToNextLongBreak), color: .white)
              }

          case .longBreak:
              statItem(label: "break ends", value: fmt(state.secondsRemainingInPhase), color: Color(hex: "#e88a9a"))
          }
      }

      private func statItem(label: String, value: String, color: Color) -> some View {
          VStack(alignment: .center, spacing: 2) {
              Text(value)
                  .font(.system(size: 18, weight: .bold, design: .monospaced))
                  .foregroundColor(color)
              Text(label.uppercased())
                  .font(.system(size: 10))
                  .foregroundColor(Color(hex: "#888888"))
          }
      }

      private func fmt(_ seconds: Int) -> String {
          let h = seconds / 3600
          let m = (seconds % 3600) / 60
          let s = seconds % 60
          return h > 0
              ? String(format: "%dh %dm %ds", h, m, s)
              : String(format: "%dm %ds", m, s)
      }
  }
  ```

- [ ] **Step 2: Add to Xcode target and commit**

  ```bash
  git add TimerWidget/StatsView.swift
  git commit -m "Add StatsView"
  ```

---

## Task 7: WidgetView

**Files:**
- Create: `TimerWidget/WidgetView.swift`

- [ ] **Step 1: Create WidgetView.swift**

  ```swift
  // TimerWidget/WidgetView.swift
  import SwiftUI

  struct WidgetView: View {
      @StateObject private var clock = TickClock()

      var body: some View {
          let state = ScheduleEngine.state(at: clock.now)
          VStack(spacing: 0) {
              ClockView(date: clock.now)
                  .frame(width: 212, height: 212)
              Rectangle()
                  .fill(Color(hex: "#3a3a3c"))
                  .frame(height: 1)
              StatsView(state: state)
                  .padding(.horizontal, 4)
                  .padding(.bottom, 4)
          }
          .padding(20)
          .background(
              RoundedRectangle(cornerRadius: 20)
                  .fill(Color(hex: "#2c2c2e"))
          )
          .frame(width: 260)
      }
  }
  ```

- [ ] **Step 2: Add to Xcode target and commit**

  ```bash
  git add TimerWidget/WidgetView.swift
  git commit -m "Add WidgetView"
  ```

---

## Task 8: DesktopWidgetWindow

**Files:**
- Create: `TimerWidget/DesktopWidgetWindow.swift`

- [ ] **Step 1: Create DesktopWidgetWindow.swift**

  ```swift
  // TimerWidget/DesktopWidgetWindow.swift
  import AppKit
  import SwiftUI

  final class DesktopWidgetWindow: NSPanel {

      init() {
          let frame = DesktopWidgetWindow.restoredFrame() ?? DesktopWidgetWindow.defaultFrame()
          super.init(contentRect: frame,
                     styleMask: [.borderless, .nonactivatingPanel],
                     backing: .buffered,
                     defer: false)

          level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)))
          isFloatingPanel = false
          backgroundColor = .clear
          isOpaque = false
          hasShadow = false
          collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
          isMovableByWindowBackground = true

          let hosting = NSHostingController(rootView: WidgetView())
          contentViewController = hosting

          NotificationCenter.default.addObserver(
              self,
              selector: #selector(persistPosition),
              name: NSWindow.didMoveNotification,
              object: self
          )
      }

      @objc private func persistPosition() {
          UserDefaults.standard.set(NSStringFromRect(frame), forKey: "widgetFrame")
      }

      private static func restoredFrame() -> NSRect? {
          guard let str = UserDefaults.standard.string(forKey: "widgetFrame") else { return nil }
          return NSRectFromString(str)
      }

      private static func defaultFrame() -> NSRect {
          let screen = NSScreen.main ?? NSScreen.screens[0]
          let x = screen.visibleFrame.maxX - 260 - 20
          let y = screen.visibleFrame.minY + 20
          return NSRect(x: x, y: y, width: 260, height: 320)
      }
  }
  ```

- [ ] **Step 2: Add to Xcode target and commit**

  ```bash
  git add TimerWidget/DesktopWidgetWindow.swift
  git commit -m "Add DesktopWidgetWindow"
  ```

---

## Task 9: App Entry Point

**Files:**
- Create: `TimerWidget/TimerWidgetApp.swift`

- [ ] **Step 1: Create TimerWidgetApp.swift**

  ```swift
  // TimerWidget/TimerWidgetApp.swift
  import SwiftUI
  import ServiceManagement

  @main
  struct TimerWidgetApp: App {
      @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

      var body: some Scene {
          // No visible SwiftUI scene — UI is managed by DesktopWidgetWindow (NSPanel)
          Settings { EmptyView() }
      }
  }

  final class AppDelegate: NSObject, NSApplicationDelegate {
      var widgetWindow: DesktopWidgetWindow?

      func applicationDidFinishLaunching(_ notification: Notification) {
          NSApp.setActivationPolicy(.accessory)  // belt-and-suspenders with LSUIElement
          widgetWindow = DesktopWidgetWindow()
          widgetWindow?.orderFront(nil)
          registerLoginItemOnce()
      }

      private func registerLoginItemOnce() {
          let key = "loginItemRegistered"
          guard !UserDefaults.standard.bool(forKey: key) else { return }
          try? SMAppService.mainApp.register()
          UserDefaults.standard.set(true, forKey: key)
      }
  }
  ```

- [ ] **Step 2: Add to Xcode target and commit**

  ```bash
  git add TimerWidget/TimerWidgetApp.swift
  git commit -m "Add app entry point and AppDelegate"
  ```

---

## Task 10: Build and Smoke Test

- [ ] **Step 1: Build**

  ⌘B. Resolve any compiler errors (most likely: missing file in target, or import issue).

- [ ] **Step 2: Run**

  ⌘R. The widget should appear at the bottom-right of your screen:
  - Clock ring shows green work segments and pink break segments
  - White needle points to the current time
  - Pomodoro dots show current cycle state
  - Countdown stats are correct for the current phase

- [ ] **Step 3: Verify desktop-level behaviour**

  Open any app window (Finder, Safari, etc.) and drag it over the widget. The widget should disappear behind the window, confirming desktop-level placement.

- [ ] **Step 4: Verify drag and position persistence**

  Drag the widget to a new position. Quit the app (⌘Q from Activity Monitor or kill it). Relaunch — widget should reappear at the saved position.

- [ ] **Step 5: Run unit tests**

  ⌘U. All ScheduleEngine tests should still pass.

- [ ] **Step 6: Final commit**

  ```bash
  git add -A
  git commit -m "Working timer widget"
  ```
