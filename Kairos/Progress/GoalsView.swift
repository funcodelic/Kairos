//
//  GoalsView.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

import SwiftUI
import SwiftData

// The Main List of Goals (GoalHeader in Section Headers (views)
// and the Milestones of each Goal as MilestoneRows

struct GoalsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Goal.creationDate) private var goals: [Goal]
    @State private var selectedGoal: Goal?

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedGoal) {
                ForEach(goals) { goal in
                    GoalHeader(goal: goal)
                        .tag(goal)
                }
                .onDelete(perform: deleteGoals)
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
            .toolbar {
                ToolbarItem {
                    Button(action: addGoal) {
                        Label("Add Goal", systemImage: "plus")
                    }
                }
            }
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
        withAnimation {
            let newGoal = Goal(title: "New Goal")
            modelContext.insert(newGoal)
        }
    }

    private func deleteGoals(offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                let goal = goals[index]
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
