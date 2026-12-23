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

struct TaskPomodoroView: View {
    @Environment(\.modelContext) private var modelContext
    let task: TaskItem
    
    @Query(sort: \Pomodoro.createdAt, order: .reverse) private var pomodoros: [Pomodoro]
    
    private var pomodorosForSelectedDay: [Pomodoro] {
        pomodoros.filter { Calendar.current.isDate($0.createdAt, inSameDayAs: selectedDay) }
    }

    // MARK: - Timer state

    private enum Phase { case idle, running, paused, complete }

    private let duration: TimeInterval = TimeInterval(Pomodoro.limitSeconds)
    private let ringDiameter: CGFloat = 300   // ring size; the control button matches it

    @State private var phase: Phase = .idle
    @State private var endDate: Date?  // when running: the moment it fires
    @State private var remainingAtPause: TimeInterval = 0
    @State private var now = Date()
    @State private var currentFettina: Fettina? // the open slice of work, while running
    @State private var reportedRunSeconds = 0 // floored elapsed already counted this run
    @State private var notificationID = UUID().uuidString
    @State private var selectedDay: Date = Date()
    @State private var showDatePicker = false
    @State private var showPerformanceWin = false // today vs. best day, shown when a pomodoro completes
    @State private var showTaskCompletionWin = false // today's tasks vs. best day, shown when completing the task ties or first beats the best day
    @State private var pendingLevelUp: LevelUp? // earned by the pomodoro just completed; waits for the win sheet
    @State private var levelUp: LevelUp? // the level-up sheet, shown once the win sheet is dismissed

    @State private var menuBarID = UUID() // this view's claim on the menu bar timer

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
                Text(WorkedTime.full(task.secondsWorked))
                    .font(.title)
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }

            // Task Completion toggle
            HStack(spacing: 8) {
                Toggle("", isOn: Binding(
                    get: { task.isComplete },
                    set: {
                        task.isComplete = $0
                        if $0 { task.completionDate = Date.now }
                        try? modelContext.save()
                        publishTimerStatus()
                        if $0 {
                            recordDailyTaskMax()
                            showTaskCompletionWin = justTiedOrBeatBestDay()
                        }
                    }
                ))
                .labelsHidden()
                .disabled(phase == .running)

                Text(task.isComplete ? "Task is complete" : "Complete task")
            }

            Divider()

            // Timer
            timer
            
            Divider()
            
            //
            // Pomodoro Interface
            //
            HStack(spacing: 8) {
                // Add Pomodoro button
                Button(action: addPomodoro) {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(enableAddPomodoroButton ? .blue : .secondary)
                }
                .buttonStyle(.plain)
                .disabled(!enableAddPomodoroButton)
                
                // The selected day of interest
                Button {
                    showDatePicker.toggle()
                } label: {
                    Text(selectedDay.formatted(.dateTime.weekday(.wide).month(.wide).day().year()))
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showDatePicker) {
                    DatePicker("", selection: $selectedDay, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .labelsHidden()
                        .padding()
                        .onChange(of: selectedDay) { showDatePicker = false }
                }
                
                Spacer()
                
                // Total time worked on the day of interest
                Text(WorkedTime.full(totalSecondsWorked))
                    .padding(.trailing, 16)
            }
            .font(.title2)

            // Pomodoro history
            List {
                ForEach(Array(pomodorosForSelectedDay.enumerated()), id: \.offset) { index, pomodoro in
                    PomodoroRow(name: "Pomodoro \(pomodorosForSelectedDay.count - index)", pomodoro: pomodoro)
                        .listRowSeparator(.visible)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding()
        .navigationTitle("Pomodoro Time")
        // The win sheet first, then the bigger celebration, if one was earned, once
        // it is dismissed.
        .sheet(isPresented: $showPerformanceWin, onDismiss: {
            levelUp = pendingLevelUp
            pendingLevelUp = nil
        }) {
            PerformanceWinView()
        }
        .sheet(isPresented: $showTaskCompletionWin) {
            TaskCompletionWinView()
        }
        .sheet(item: $levelUp) { levelUp in
            LevelUpView(levelUp: levelUp)
        }
        .onReceive(ticker) { date in
            now = date
            if phase == .running {
                accrueWorkedSeconds()
                if remaining <= 0 { complete() }
                publishTimerStatus()
            }
        }
        .onAppear {
            UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound]) { _, _ in }
            
            if let active = pomodorosForSelectedDay.first, !active.isComplete {
                let alreadyWorked = active.secondsWorked
                remainingAtPause = TimeInterval(Pomodoro.limitSeconds - alreadyWorked)
                reportedRunSeconds = alreadyWorked
            }
            publishTimerStatus()
        }
        .onDisappear {
            // Leaving the task ends the session: close the open fettina, drop any alarm.
            closeFettina()
            cancelNotification()
            TaskTimerStatus.shared.clear(from: menuBarID)
        }
    }

    // MARK: - Menu bar

    private func publishTimerStatus() {
        TaskTimerStatus.shared.show(
            .init(taskDetail: task.detail,
                  secondsWorked: task.secondsWorked,
                  isRunning: phase == .running),
            from: menuBarID)
    }
    
    // MARK: - Pomodoros
    
    private func addPomodoro() {
        let pomodoro = Pomodoro()
        pomodoro.createdAt = Date.now
        modelContext.insert(pomodoro)
        try? modelContext.save()
        
        // Reset timer for the new pomodoro
        remainingAtPause = duration
        reportedRunSeconds = 0
        phase = .idle
    }
    
    private var enableAddPomodoroButton: Bool {
        // Don't work on complete tasks
        // Only work on today's pomodoros
        // Only add a pomodoro if there are none or they're all complete
        !task.isComplete &&
        Calendar.current.isDateInToday(selectedDay) &&
        (pomodorosForSelectedDay.isEmpty || pomodorosForSelectedDay.allSatisfy { $0.isComplete })
    }
    
    private var enablePlayButton: Bool {
        !task.isComplete && hasIncompletePomodoroToday
    }
    
    private var hasIncompletePomodoroToday: Bool {
        // If it's "today" as selected by the user, and there is an incomplete pomodoro
        Calendar.current.isDateInToday(selectedDay) &&
          pomodorosForSelectedDay.contains { !$0.isComplete }
    }
    
    private var totalSecondsWorked: Int {
        pomodorosForSelectedDay.reduce(0) { $0 + $1.secondsWorked }
    }

    // MARK: - Timer UI

    private var timer: some View {
        VStack(spacing: 28) {
            ZStack {
                // Track circle, gray donut
                Circle()
                    .stroke(Color.gray.opacity(0.3), lineWidth: 8)
                
                // Progress circle, blue donut
                // fading from the top, counter-clockwise
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(.blue, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))   // start at 12 o'clock, deplete clockwise
                    .animation(phase == .running ? .linear(duration: 1) : nil, value: progress)

                // Alarm notification time and Countdown Timer
                VStack(spacing: 10) {
                    // Alarm notification
                    if phase == .running || phase == .paused {
                        Label(fireDate.formatted(date: .omitted, time: .shortened),
                              systemImage: "bell.fill")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                    // Countdown Timer
                    Text(timeString(remaining))
                        .font(.system(size: 64, weight: .thin))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }
            }
            .frame(width: ringDiameter, height: ringDiameter)

            // Play/Pause/Resume button
            Button { toggle() } label: {
                Text(buttonTitle)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(.blue)
            .frame(width: ringDiameter)
            .disabled(!enablePlayButton)
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Set the Goal and Milestone start times
    
    // Climbs up the progress tree to set the start times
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
                // First work on the goal moves it out of Idle. Only promote from
                // Idle so a re-worked, already-Accomplished goal isn't knocked back.
                if goal.status == .idle {
                    goal.status = .inProgress
                }
            }
        }

        // Persist the start times
        try? modelContext.save()
    }

    // MARK: - Timer control

    // State machine & actions called when tapping the Play/Pause/Resume button
    private func toggle() {
        switch phase {
        case .idle:          play()   // first play this session
        case .paused:        play()
        case .running:       pause()
        case .complete:      restart()
        }
        publishTimerStatus()
    }
    
    private func play() {
        now = Date()
        endDate = now.addingTimeInterval(remainingAtPause)
        phase = .running
        openFettina(at: now)
        // Stamp the active pomodoro's own start once.
        if pomodorosForSelectedDay.first?.startedAt == nil {
            pomodorosForSelectedDay.first?.startedAt = now
        }
        // Promote this task's goal/milestone out of Idle on first work. Called on every
        // play because it's idempotent (each field only advances once). It must NOT be
        // gated on the pomodoro above: pomodoros aren't scoped to a task, so one already
        // started by another task earlier today would otherwise skip this transition.
        setTreeStartTimes()
        scheduleNotification(at: endDate!)
    }
    
    private func pause() {
        // Freeze at the last-ticked value — exactly what's displayed.
        remainingAtPause = remaining
        endDate = nil
        phase = .paused
        closeFettina()
        cancelNotification()
        pomodorosForSelectedDay.first?.numberOfInterrupts += 1
    }

    private func complete() {
        remainingAtPause = 0
        endDate = nil
        phase = .complete
        pomodorosForSelectedDay.first?.completedAt = Date.now
        closeFettina()
        pendingLevelUp = recordDailyMax()
        showPerformanceWin = true
    }

    // MARK: - Level

    // Hours worked per day in completed pomodoros (half an hour each, counted on the
    // day they started), keyed by the day's start. Same rule as the effort charts.
    private var hoursByDay: [Date: Double] {
        var totals: [Date: Double] = [:]
        for pomodoro in pomodoros where pomodoro.isComplete {
            guard let startedAt = pomodoro.startedAt else { continue }
            totals[Calendar.current.startOfDay(for: startedAt), default: 0] += 0.5
        }
        return totals
    }

    // Called when a pomodoro completes: raises the stored best day
    // (UserPerformance.maxDailyHoursWorked) if today now beats it, and returns the
    // level-up to celebrate if that carried it into a higher level.
    private func recordDailyMax() -> LevelUp? {
        let performance = UserProfile.getInstance(in: modelContext).performance
        let today = Calendar.current.startOfDay(for: .now)
        let days = hoursByDay
        let todayHours = days[today] ?? 0

        // The best day before this pomodoro. The stored value is the record, but it
        // starts at 0, so it is brought up to what the history already shows: the
        // best earlier day, and today as it stood one pomodoro ago.
        let earlierBest = days.filter { $0.key < today }.values.max() ?? 0
        let oldMax = max(performance.maxDailyHoursWorked, earlierBest, todayHours - 0.5)
        let newMax = max(oldMax, todayHours)

        performance.maxDailyHoursWorked = newMax
        try? modelContext.save()
        return LevelUp.crossed(from: oldMax, to: newMax)
    }

    // Called when the task is checked complete: raises the stored best day for
    // results (UserPerformance.maxDailyTasksCompleted) if today now beats it. The
    // stored value starts at 0, so it is brought up to what the history shows.
    private func recordDailyTaskMax() {
        let performance = UserProfile.getInstance(in: modelContext).performance
        let completed = FetchDescriptor<TaskItem>(predicate: #Predicate { $0.isComplete })
        let tasks = (try? modelContext.fetch(completed)) ?? []
        let historyBest = TaskItem.completedByDay(tasks).values.max() ?? 0
        if historyBest > performance.maxDailyTasksCompleted {
            performance.maxDailyTasksCompleted = historyBest
            try? modelContext.save()
        }
    }

    // Whether the task just completed is the one that matched the best day before
    // today, or the one that first beat it. Only those two completions raise the win
    // sheet: not the ones before the tie, and not the ones after the record falls.
    // With no completed task before today there is no best to match.
    private func justTiedOrBeatBestDay() -> Bool {
        let completed = FetchDescriptor<TaskItem>(predicate: #Predicate { $0.isComplete })
        let tasks = (try? modelContext.fetch(completed)) ?? []
        let byDay = TaskItem.completedByDay(tasks)
        let today = Calendar.current.startOfDay(for: .now)
        guard let pastBest = byDay.filter({ $0.key < today }).values.max() else { return false }
        let todayCount = byDay[today] ?? 0
        return todayCount == pastBest || todayCount == pastBest + 1
    }

    // MARK: - Fettinas

    // Every Play/Resume starts a brand-new slice of work on this task.
    private func openFettina(at date: Date) {
        closeFettina()   // never leave two open at once
        let fettina = Fettina(startTime: date)
        task.fettinas.append(fettina)
        currentFettina = fettina
        try? modelContext.save()
    }

    // Pause, the pomodoro running out, or leaving the task ends the open slice.
    private func closeFettina() {
        currentFettina?.endTime = Date.now
        currentFettina = nil
        try? modelContext.save()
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
            let delta = elapsed - reportedRunSeconds
            currentFettina?.secondsWorked += delta
            if let pomodoro = pomodorosForSelectedDay.first {
                pomodoro.secondsWorked = min(pomodoro.secondsWorked + delta, Pomodoro.limitSeconds)
            }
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
