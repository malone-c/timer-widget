# Timer Widget — Design Spec

## Problem & Goal

A macOS desktop widget that shows where you are in a fixed, clock-anchored Pomodoro cycle. Always visible on the desktop (behind app windows), updating every second.

---

## Schedule

The cycle is **180 minutes** long, repeats 8 times per day, anchored to midnight.

| Segment      | Duration | Type  |
|-------------|----------|-------|
| Long break  | 35 min   | Break |
| Pomodoro 1  | 25 min   | Work  |
| Short break | 5 min    | Break |
| Pomodoro 2  | 25 min   | Work  |
| Short break | 5 min    | Break |
| Pomodoro 3  | 25 min   | Work  |
| Short break | 5 min    | Break |
| Pomodoro 4  | 25 min   | Work  |
| Short break | 5 min    | Break |
| Pomodoro 5  | 25 min   | Work  |

**Total**: 35 + 5×25 + 4×5 = 180 min. Cycle 1 starts 00:00, cycle 2 at 03:00, ..., cycle 8 at 21:00.

---

## Architecture

### `ScheduleEngine`

Pure, stateless struct. Given a `Date`, computes:

- `phase: Phase` — `.work`, `.shortBreak`, or `.longBreak`
- `secondsRemainingInPhase: Int`
- `pomodorosCompletedThisCycle: Int` — 0–5; increments when a work segment ends. During a short break after pomo N, this equals N.
- `currentPomodoroNumber: Int?` — 1–5 during a work segment; nil during any break
- `secondsToNextBreak: Int` — seconds until the next break (short or long); always set during work (= `secondsRemainingInPhase` for pomo 5 since long break follows directly)
- `secondsToNextLongBreak: Int` — seconds until the next long break starts; during a long break this equals `secondsRemainingInPhase`

No persistence, no side effects. All values are derived from `(minutesSinceMidnight % 180)`.

### App Entry Point

`@main struct TimerWidgetApp: App`

- `Info.plist`: `LSUIElement = YES` (no dock icon)
- Creates `DesktopWidgetWindow` on launch
- Registers login item via `SMAppService.mainApp` on first launch (persisted in `UserDefaults`)

### `DesktopWidgetWindow: NSPanel`

- `level`: `NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)))` — behind app windows, above wallpaper
- `styleMask`: `[.borderless, .nonactivatingPanel]` — no chrome
- `collectionBehavior`: `[.canJoinAllSpaces, .stationary, .ignoresCycle]`
- `isOpaque = false`, `backgroundColor = .clear` — SwiftUI draws its own rounded rect
- Draggable: `NSView` subclass (or `NSHostingView`) handles `mouseDragged` to move the window
- Last position saved to `UserDefaults("widgetFrame")` and restored on launch

### `TickClock: ObservableObject`

- Fires `Timer.publish(every: 1, on: .main, in: .common)` 
- Publishes `now: Date` each second
- `WidgetView` subscribes and calls `ScheduleEngine` on every tick

---

## Visual Design

### Overall

- Width: 260pt, height: ~320pt
- Background: dark rounded rect, `Color(hex: "#2c2c2e")`, corner radius 20pt
- Padding: 20pt all sides

### Clock Face (`ClockView`)

SwiftUI `Canvas`, square ~212pt.

- **Outer ring** (stroke width 16pt, radius 84pt): arcs colored by segment
  - Work: `#6ec47a` (green)
  - Short break: `#e88a9a` (pink, opacity 0.85)
  - Long break: `#e88a9a` (pink, opacity 1.0)
  - Full circle = 12 hours (720 min)
  - 4 complete cycles drawn (same pattern repeats)
- **Hour ticks**: 12 small lines at each hour position, color `#555`
- **Hour labels**: 0–11 (AM half) or 12–23 (PM half), font size 9pt, color `#666`
- **Needle**: white line from center to r=72, `strokeLineCap: .round`, width 2.5pt
- **Center dot**: white filled circle r=4pt

The needle position is computed from `(currentHour % 12 * 60 + currentMinute + currentSecond/60) / 720 * 360`.

### Stats (`StatsView`)

Below the clock, separated by a 1pt divider `#3a3a3c`:

**Pomodoro dots row** (centered):
- 5 dots, 10pt diameter, gap 5pt
- Completed: filled `#6ec47a`
- In-progress (current work segment): filled `#6ec47a` with glow `shadow(color: .green, radius: 3)`
- Pending: filled `#444`

**Countdown row** (below dots):

During **work (pomodoros 1–4)**:
- Left: "next break" label + `Xm Ys` value in white (`secondsToNextBreak`)
- Right: "long break" label + `Xh Ym Zs` value in white (`secondsToNextLongBreak`)

During **work (pomodoro 5)** — long break follows directly:
- Left: "long break" label + `Xm Ys` value in white (`secondsToNextBreak`)
- Right: empty

During **short break**:
- Left: "break ends" label + `Xm Ys` value in pink (`secondsRemainingInPhase`)
- Right: "long break" label + `Xh Ym Zs` value in white (`secondsToNextLongBreak`)

During **long break**:
- Single centered: "break ends" label + `Xh Ym Zs` value in pink (`secondsRemainingInPhase`)

Labels: 10pt, uppercase, `#888`. Values: 18pt bold, white (or pink during break).

---

## Behavior

- **Draggable**: implement `mouseDown`/`mouseDragged` on the hosting view; call `window.setFrameOrigin` to move
- **Position persistence**: save `window.frame.origin` to `UserDefaults` on `mouseUp`; restore on launch. Default position: bottom-right corner, 20pt inset from screen edges.
- **Launch at login**: call `SMAppService.mainApp.register()` once, guarded by a `UserDefaults` flag `"loginItemRegistered"`.
- **No settings UI**: schedule is fixed, no configurability needed.
- **No menu bar icon**: `LSUIElement = YES` means the app is invisible except for the widget itself.

---

## File Structure

```
timer-widget/
  TimerWidget/
    TimerWidgetApp.swift      # @main, app setup, login item
    ScheduleEngine.swift      # pure schedule computation
    DesktopWidgetWindow.swift # NSPanel subclass + drag support
    TickClock.swift           # ObservableObject timer
    WidgetView.swift          # root SwiftUI view
    ClockView.swift           # Canvas clock face
    StatsView.swift           # dots + countdowns
    Info.plist                # LSUIElement = YES
  TimerWidget.xcodeproj
```
