//
//  TaskItemHeaderView.swift
//  Kairos
//
//  Created by Troy Mulder on 6/11/26.
//

import SwiftUI

// The header for TaskItemDetailView: the step (gray) above the task (white),
// with the live worked-time on the right. It takes plain values plus the
// WorkSession, so it has no SwiftData dependency — only reading `session.seconds`
// re-renders it. That keeps the per-second tick from re-rendering
// TaskItemDetailView or anything earlier in the navigation stack.

struct TaskItemHeaderView: View {
    let stepDetail: String?
    let taskDetail: String
    let baseSeconds: Int
    let session: WorkSession
    
    
    

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let stepDetail {
                Text(stepDetail)
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .firstTextBaseline) {
                Text(taskDetail)
                    .font(.title.bold())
                    .foregroundStyle(.white)
                Spacer()
                Text(WorkedTime.full(baseSeconds + session.seconds))
                    .font(.title)
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }
        }
    }
}

#Preview {
    TaskItemHeaderView(
        stepDetail: "Warm up",
        taskDetail: "Roll the shoulders",
        baseSeconds: 0,
        session: previewSession(75)
    )
    .padding()
}

private func previewSession(_ seconds: Int) -> WorkSession {
    let session = WorkSession()
    session.seconds = seconds
    return session
}
