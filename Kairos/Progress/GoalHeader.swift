//
//  GoalHeader.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

// With Goals and their Milestones being achieved less often,
// and both having title strings, I want to show them as Sections
// with Goals being the header and the user can expand and collapse
// the Milestones within.

import SwiftUI
import SwiftData

struct GoalHeader: View {
    let goal: Goal

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(goal.title)
                .foregroundStyle(.purple)
                .font(.headline)
            Text(goal.creationDate, format: Date.FormatStyle(date: .numeric, time: .omitted))
                .foregroundStyle(.secondary)
                .font(.caption)
        }
    }
}

#Preview {
    GoalHeader(goal: Goal(title: "New Goal"))
        .modelContainer(for: Goal.self, inMemory: true)
}
