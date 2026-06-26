//
//  GoalHeader.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

import SwiftUI
import SwiftData

struct GoalHeader: View {
    let goal: Goal

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(goal.title)
                .foregroundStyle(.purple)
                .font(.title2)
            HStack {
                Text(goal.goalStatusString())
                Spacer()
                Text(goal.minutesWorkedString)
            }
            .foregroundStyle(.secondary)
            .font(.body)
        }
        .padding(.vertical, 6)
    }
}

#Preview {
    GoalHeader(goal: Goal(title: "New Goal"))
        .modelContainer(for: Goal.self, inMemory: true)
}
