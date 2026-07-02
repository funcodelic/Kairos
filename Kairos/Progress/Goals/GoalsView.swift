//
//  GoalsView.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

import SwiftUI
import SwiftData

// The Main List of Goals

struct GoalsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Goal.creationDate) private var goals: [Goal]
    @State private var selectedGoal: Goal?
    // nil = "All" (no status filter).
    @State private var statusFilter: GoalStatus? = .inProgress

    // Goals matching the dropdown's selected status (all goals when "All" is picked).
    private var filteredGoals: [Goal] {
        guard let statusFilter else { return goals }
        return goals.filter { $0.status == statusFilter }
    }

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                List(selection: $selectedGoal) {
                    ForEach(filteredGoals) { goal in
                        GoalHeader(goal: goal)
                            .tag(goal)
                    }
                    .onDelete(perform: deleteGoals)
                }
                .listStyle(.inset)

                // Bottom bar: status filter on the left, Add Goal on the right.
                HStack {
                    Picker("Show", selection: $statusFilter) {
                        Text("All").tag(GoalStatus?.none)
                        Text(GoalStatus.inProgress.rawValue).tag(GoalStatus?.some(.inProgress))
                        Text(GoalStatus.idle.rawValue).tag(GoalStatus?.some(.idle))
                        Text(GoalStatus.accomplished.rawValue).tag(GoalStatus?.some(.accomplished))
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()

                    Spacer()

                    Button(action: addGoal) {
                        Image(systemName: "plus")
                            .font(.title3)
                            .foregroundStyle(.purple)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            if let selectedGoal {
                NavigationStack {
                    GoalDetailView(goal: selectedGoal)
                }
            } else {
                Text("Select a goal")
            }
        }
    }

    private func addGoal() {
        let newGoal = Goal(title: "")
        modelContext.insert(newGoal)
        // Persist now so it has a stable id (so selection/focus don't break when its
        // temporary id flips on autosave), then select it. Empty-titled, GoalDetailView
        // opens it in edit mode with the cursor in the title field.
        try? modelContext.save()
        withAnimation {
            // A new goal starts Idle. If the current filter would hide it (In Progress
            // or Accomplished), switch to Idle so it's visible; leave "All" and "Idle"
            // as-is since the goal already shows there.
            if statusFilter != nil && statusFilter != .idle {
                statusFilter = .idle
            }
            selectedGoal = newGoal
        }
    }

    private func deleteGoals(offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                // Offsets index into the filtered list the ForEach renders.
                let goal = filteredGoals[index]
                // Avoid leaving the detail pane pointing at a deleted object.
                if selectedGoal === goal {
                    selectedGoal = nil
                }
                modelContext.delete(goal)
            }
        }
    }
}

#Preview {
    GoalsView()
        .modelContainer(for: Goal.self, inMemory: true)
}
