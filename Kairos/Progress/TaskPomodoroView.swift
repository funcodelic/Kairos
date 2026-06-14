//
//  TaskPomodoroView.swift
//  Kairos
//
//  Created by Troy Mulder on 6/12/26.
//

import SwiftUI
import SwiftData
import UserNotifications
import Combine

// The task-work view with its own Pomodoro clock (modeled on the macOS Clock
// timer): play / pause / resume, a depleting ring, the MM:SS countdown, and the
// bell-time it will fire. State is driven by a small Phase enum; the completion
// notification is (re)scheduled across pause/resume. No cancel, no alarm picker,
// no name field — just notifications.

struct TaskPomodoroView: View {
    @Environment(\.modelContext) private var modelContext
    let task: TaskItem

    // MARK: - Timer state

    private enum Phase { case idle, running, paused, complete }

    private let duration: TimeInterval = 30 * 60
    private let ringDiameter: CGFloat = 300   // ring size; the control button matches it

    @State private var phase: Phase = .idle
    @State private var endDate: Date?                        // when running: the moment it fires
    @State private var remainingAtPause: TimeInterval = 30 * 60
    @State private var now = Date()
    @State private var workedSeconds = 0                     // accrued this visit, committed on exit
    @State private var reportedRunSeconds = 0                // floored elapsed already counted this run
    @State private var notificationID = UUID().uuidString

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    // MARK: - Derived

    private var remaining: TimeInterval {
        guard phase == .running, let endDate else { return remainingAtPause }
        return max(0, endDate.timeIntervalSince(now))
    }
    private var progress: Double { remaining / duration }

    // When it will (or would, if resumed now) fire.
    private var fireDate: Date { now.addingTimeInterval(remaining) }

    private var buttonTitle: String {
        switch phase {
        case .idle, .complete: return "Play"
        case .running:         return "Pause"
        case .paused:          return "Resume"
        }
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Task context: the Step (gray) above the Task (white).
            if let stepDetail = task.step?.detail {
                Text(stepDetail)
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
            // Task detail (left) and the time worked on it — ticking up live as the
            // countdown ticks down (right).
            HStack(alignment: .firstTextBaseline) {
                Text(task.detail)
                    .font(.title.bold())
                    .foregroundStyle(.white)
                Spacer()
                Text(WorkedTime.full(task.secondsWorked + workedSeconds))
                    .font(.title)
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }

            // Always-on completion toggle with a live status string. Independent of
            // the Pomodoro timer's phase — you can mark the task done at any time.
            HStack(spacing: 8) {
                Toggle("", isOn: Binding(
                    get: { task.isComplete },
                    set: {
                        task.isComplete = $0
                        if $0 { task.completionDate = Date.now }
                        try? modelContext.save()
                    }
                ))
                .labelsHidden()

                Text(task.isComplete ? "Status: Complete" : "Status: In Progress")
            }

            Divider()

            timer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding()
        .navigationTitle("Task & Pomodoro")
        .onReceive(ticker) { date in
            now = date
            if phase == .running {
                accrueWorkedSeconds()
                if remaining <= 0 { complete() }
            }
        }
        .onAppear {
            UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
        .onDisappear {
            // Leaving the task ends the session: commit worked time, drop any alarm.
            task.secondsWorked += workedSeconds
            workedSeconds = 0
            try? modelContext.save()
            cancelNotification()
        }
    }

    // MARK: - Timer UI

    private var timer: some View {
        VStack(spacing: 28) {
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.3), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(.blue, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))   // start at 12 o'clock, deplete clockwise
                    .animation(.linear(duration: 1), value: progress)

                VStack(spacing: 10) {
                    if phase == .running || phase == .paused {
                        Label(fireDate.formatted(date: .omitted, time: .shortened),
                              systemImage: "bell.fill")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                    Text(timeString(remaining))
                        .font(.system(size: 64, weight: .thin))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }
            }
            .frame(width: ringDiameter, height: ringDiameter)

            // Matches the ring's width (shared ringDiameter), centered beneath it.
            // The label carries maxWidth: .infinity so the bordered button's chrome
            // fills the frame (the chrome hugs its label, so the label is what has
            // to expand).
            Button { toggle() } label: {
                Text(buttonTitle)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(.blue)
            .frame(width: ringDiameter)
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Set the Goal and Milestone start times
    
    private func setTreeStartTimes() {
        // Get the milestone of the task being worked on
        if let milestone = task.step?.milestone {
            // Set its start date if it hasn't already been set
            if milestone.startDate == nil {
                milestone.startDate = Date.now
            }
            
            // Get the goal of the task being worked on
            if let goal = milestone.goal {
                // Set its start date if it hasn't already been set
                if goal.startDate == nil {
                    goal.startDate = Date.now
                }
            }
        }

        // Persist the start times immediately so they survive a force-quit, before
        // the timer starts ticking. No worked time has accrued yet, so this only
        // flushes the startDate writes.
        try? modelContext.save()
    }

    // MARK: - Timer control

    private func toggle() {
        switch phase {
        case .idle:          setTreeStartTimes(); play()   // first play this session
        case .paused:        play()
        case .running:       pause()
        case .complete:      restart()
        }
    }

    private func play() {
        now = Date()
        endDate = now.addingTimeInterval(remainingAtPause)
        phase = .running
        scheduleNotification(at: endDate!)
    }

    private func pause() {
        now = Date()
        accrueWorkedSeconds()          // bring worked-time current before freezing
        remainingAtPause = remaining   // freeze
        endDate = nil
        phase = .paused
        cancelNotification()           // no fixed fire time while paused
    }

    private func complete() {
        remainingAtPause = 0
        endDate = nil
        phase = .complete
        // The scheduled notification fires on its own at this moment.
    }

    private func restart() {
        remainingAtPause = duration
        reportedRunSeconds = 0
        play()
    }

    // Advance worked-time to match the countdown's floored value, so worked + the
    // displayed remaining always add up to the full 30:00 (no off-by-one drift).
    private func accrueWorkedSeconds() {
        let elapsed = Int(duration) - Int(remaining)
        if elapsed > reportedRunSeconds {
            workedSeconds += elapsed - reportedRunSeconds
            reportedRunSeconds = elapsed
        }
    }


    // MARK: - Notifications

    private func scheduleNotification(at date: Date) {
        let content = UNMutableNotificationContent()
        content.title = "Pomodoro complete"
        content.body = task.detail
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(1, date.timeIntervalSinceNow), repeats: false)
        let request = UNNotificationRequest(
            identifier: notificationID, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    private func cancelNotification() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [notificationID])
    }

    // MARK: - Formatting

    private func timeString(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

#Preview {
    TaskPomodoroView(task: sampleTask())
        .modelContainer(for: Goal.self, inMemory: true)
}

private func sampleTask() -> TaskItem {
    let step = Step(detail: "Warm up")
    let task = TaskItem(detail: "Roll the shoulders")
    task.step = step
    return task
}
