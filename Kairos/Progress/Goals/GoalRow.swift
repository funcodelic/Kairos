//
//  GoalHeader.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

import SwiftUI
import SwiftData

struct GoalRow: View {
    let goal: Goal
    // When the list is in reorder mode, show a drag handle at the leading edge
    // (before the priority number) as the affordance for dragging to a new rank.
    var isReordering: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                if isReordering {
                    Image(systemName: "line.3.horizontal")
                        .foregroundStyle(.secondary)
                        .font(.title3)
                }
                Text("\(goal.priority)")
                    .foregroundStyle(goal.isComplete ? .secondary : .primary)
                    .font(.title2)
                Text(goal.title)
                    .foregroundStyle(goal.isComplete ? .secondary : Color.purple)
                    .font(.title2)
            }
            HStack {
                Text(goal.goalStatusString())
                Spacer()
                Text(goal.minutesWorkedString)
            }
            .foregroundStyle(goal.isComplete ? .secondary: Color.purple)
            .font(.body)
        }
        .padding(.vertical, 6)
    }
}

#Preview {
    GoalRow(goal: Goal(title: "New Goal"))
        .modelContainer(for: Goal.self, inMemory: true)
}
