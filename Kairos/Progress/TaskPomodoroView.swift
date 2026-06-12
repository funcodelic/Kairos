//
//  TaskPomodoroView.swift
//  Kairos
//
//  Created by Troy Mulder on 6/12/26.
//

import SwiftUI
import SwiftData

// The task-work view: shows the Task (and its Step) being worked on, and will
// host a Pomodoro timer driven by a dedicated engine (built step by step from
// scratch — not the old all-in-one PomodoroTimer).

struct TaskPomodoroView: View {
    @Environment(\.modelContext) private var modelContext
    let task: TaskItem

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Task context: the Step (gray) above the Task (white).
            if let stepDetail = task.step?.detail {
                Text(stepDetail)
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
            Text(task.detail)
                .font(.title.bold())
                .foregroundStyle(.white)

            // Blue (not the task's red theme) to keep this work view calm.
            Button("Complete Task") {
                completeTask()
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.blue)

            Divider()

            // ↓ Pomodoro engine + timer view will be built here, step by step.
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding()
        .navigationTitle("Task Pomodoro View")
    }

    private func completeTask() {
        task.isComplete = true
        try? modelContext.save()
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
