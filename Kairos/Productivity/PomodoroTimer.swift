//
//  PomodoroTimer.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

import SwiftUI
import SwiftData
import UserNotifications
import Combine

struct PomodoroTimer: View {
    // Called once per elapsed second while running, so an owner can accrue
    // worked time without this timer knowing anything about it.
    var onSecondElapsed: () -> Void = {}

    @Environment(\.modelContext) private var context

    private let duration: TimeInterval = 30 * 60

    @State private var endDate: Date?
    @State private var remainingAtPause: TimeInterval = 30 * 60
    @State private var isRunning = false
    @State private var now = Date()

    // The persisted session (created on first start)
    @State private var session: Pomodoro?

    // Whole seconds already reported to onSecondElapsed for the current run,
    // kept in lockstep with the on-screen countdown's floored value.
    @State private var reportedSeconds = 0

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    // Approx macOS Clock colors — tweak with droppers
    private let track = Color(red: 0.17, green: 0.17, blue: 0.18)
    private let trim  = Color(red: 0.04, green: 0.52, blue: 1.0)
    private let bg    = Color(red: 0.09, green: 0.09, blue: 0.10)

    private var remaining: TimeInterval {
        if isRunning, let endDate { return max(0, endDate.timeIntervalSince(now)) }
        return remainingAtPause
    }
    private var progress: Double { remaining / duration }

    var body: some View {
        ZStack {
            bg.ignoresSafeArea()
            VStack {
                Spacer()
                ZStack {
                    Circle().stroke(track, lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(trim, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .scaleEffect(x: -1, y: 1)   // mirror → counterclockwise
                        .animation(.linear, value: progress)
                    Text(timeString(remaining))
                        .font(.system(size: 72, weight: .thin))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }
                .frame(width: 320, height: 320)
                Spacer()
                HStack(spacing: 20) {
                    Button(action: cancel) {
                        Text("Cancel").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered).controlSize(.large).tint(.gray)

                    Button(action: toggle) {
                        Text(isRunning ? "Pause" : (remaining == duration ? "Start" : "Resume"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).controlSize(.large).tint(.green)
                }
                .frame(width: 320)
                .padding(.horizontal, 40)
                .padding(.bottom, 60)
            }
        }
        .onReceive(ticker) { date in
            now = date
            if isRunning {
                // Report seconds to match the on-screen countdown exactly: advance
                // as the floored remaining ticks down, not once per raw ticker fire.
                let shown = Int(duration) - Int(remaining)
                while reportedSeconds < shown {
                    onSecondElapsed()
                    reportedSeconds += 1
                }
                if remaining == 0 { complete() }
            }
        }
        .onAppear {
            UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
        .frame(minWidth: 600, minHeight: 700)
    }

    // MARK: - Methods

    private func toggle() { isRunning ? pause() : play() }

    private func play() {
        let date = Date()

        // Create + insert the record on first start
//        if session == nil {
//            let p = Pomodoro(plannedSeconds: Int(duration))
//            p.startedAt = date
//            context.insert(p)
//            session = p
//        }

        endDate = date.addingTimeInterval(remainingAtPause)
        isRunning = true

        //session?.recordPlay(date)
        scheduleAlarm(at: endDate!)
    }

    private func pause() {
        //let date = Date()
        remainingAtPause = remaining // freeze derived value
        isRunning = false
        endDate = nil

        //session?.recordPause(date)
        //session?.secondsElapsed = secondsElapsed
        cancelAlarm()
    }

    private func cancel() {
        //let date = Date()
        isRunning = false
        endDate = nil

        //session?.cancelledAt = date
        //session?.secondsElapsed = secondsElapsed
        cancelAlarm()

        // Reset for a fresh session
        remainingAtPause = duration
        session = nil
        reportedSeconds = 0
    }

    private func complete() {
        isRunning = false
        remainingAtPause = 0

        //session?.secondsElapsed = Int(duration)
        // session stays persisted; reset local state for next run
        session = nil
        remainingAtPause = duration
        reportedSeconds = 0
    }

    private var secondsElapsed: Int { Int(duration - remaining) }

    // MARK: - Notifications (Clock-style)

    private func scheduleAlarm(at fireDate: Date) {
//        let content = UNMutableNotificationContent()
//        content.title = "Pomodoro complete"
//        content.sound = .default
//        let trigger = UNTimeIntervalNotificationTrigger(
//            timeInterval: max(1, fireDate.timeIntervalSinceNow), repeats: false)
//        let id = session?.alarmIdentifier ?? UUID().uuidString
//        session?.alarmIdentifier = id
//        session?.alarmDate = fireDate
//        UNUserNotificationCenter.current().add(
//            UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    private func cancelAlarm() {
        //guard let id = session?.alarmIdentifier else { return }
        //UNUserNotificationCenter.current()
            //.removePendingNotificationRequests(withIdentifiers: [id])
    }

    private func timeString(_ s: TimeInterval) -> String {
        let t = Int(s); return String(format: "%02d:%02d", t / 60, t % 60)
    }
}

#Preview {
    PomodoroTimer()
        .modelContainer(for: Pomodoro.self, inMemory: true)
}
