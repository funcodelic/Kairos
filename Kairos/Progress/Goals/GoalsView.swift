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

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedGoal) {
                ForEach(goals) { goal in
                    GoalHeader(goal: goal)
                        .tag(goal)
                }
                .onDelete(perform: deleteGoals)
                
                Button(action: addGoal) {
                    Image(systemName: "plus")
                        .font(.title3)
                        .foregroundStyle(.purple)
                }
                .buttonStyle(.plain)
                .padding(.vertical, 4)
            }
            .listStyle(.inset)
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
            selectedGoal = newGoal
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
