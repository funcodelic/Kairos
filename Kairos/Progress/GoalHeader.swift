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
        VStack(alignment: .leading, spacing: 2) {
            Text(goal.title)
                .foregroundStyle(.purple)
                .font(.title2)
            Text(goal.creationDate, format: Date.FormatStyle(date: .numeric, time: .omitted))
                .foregroundStyle(.secondary)
                .font(.body)
        }
    }
}

#Preview {
    GoalHeader(goal: Goal(title: "New Goal"))
        .modelContainer(for: Goal.self, inMemory: true)
}
