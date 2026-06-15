//
//  TaskItemDetailView.swift
//  Kairos
//
//  Created by Troy Mulder on 6/11/26.
//

import SwiftUI
import SwiftData
import Observation

// This is the view with the task and its step
// Show above, with the step at the top in gray font
// and the Task Item detail string text below in white
//
// Then below that is the PomodoroView

struct TaskItemDetailView: View {
    @Environment(\.modelContext) private var modelContext
    let task: TaskItem

    // Live, ephemeral count of seconds worked this visit. Held here but never
    // read in this body, so a per-second tick re-renders only TaskItemHeaderView —
    // not this view or anything earlier in the navigation stack.
    @State private var session = WorkSession()

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            TaskItemHeaderView(
                stepDetail: task.step?.detail,
                taskDetail: task.detail,
                baseSeconds: task.secondsWorked,
                session: session
            )

            // Blue (not the task's red theme) to keep this work view calm.
            Button("Complete Task") {
                completeTask()
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.blue)

            Divider()

            PomodoroTimer(onSecondElapsed: { session.seconds += 1 })
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding()
        // Commit this visit's accrued seconds to the model on the way out.
        .onDisappear {
            task.secondsWorked += session.seconds
            session.seconds = 0
            try? modelContext.save()
        }
    }

    private func completeTask() {
        task.isComplete = true
        try? modelContext.save()
    }
}

#Preview {
    TaskItemDetailView(task: sampleTask())
        .modelContainer(for: [Goal.self, Pomodoro.self], inMemory: true)
}

private func sampleTask() -> TaskItem {
    let step = Step(detail: "Warm up")
    let task = TaskItem(detail: "Roll the shoulders")
    task.step = step
    return task
}

// Ephemeral per-visit worked-seconds counter. An @Observable reference type so
// that holding it (in TaskItemDetailView) without reading `seconds` doesn't
// re-render the holder — only views that actually read `seconds` re-render.
@Observable final class WorkSession {
    var seconds = 0
}
