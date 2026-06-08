//
//  GoalsView.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

import SwiftUI
import SwiftData

struct GoalsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var goals: [Goal]

    var body: some View {
        NavigationSplitView {
            List {
                ForEach(goals) { goal in
                    NavigationLink {
                        Text("Goal created \(goal.creationDate, format: Date.FormatStyle(date: .numeric, time: .standard))")
                    } label: {
                        Text(goal.creationDate, format: Date.FormatStyle(date: .numeric, time: .standard))
                    }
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
            Text("Select a goal")
        }
    }

    private func addGoal() {
        withAnimation {
            let newGoal = Goal(title: "")
            modelContext.insert(newGoal)
        }
    }

    private func deleteGoals(offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                modelContext.delete(goals[index])
            }
        }
    }
}

#Preview {
    GoalsView()
        .modelContainer(for: Goal.self, inMemory: true)
}
