//
//  KairosApp.swift
//  Kairos
//
//  Created by Troy Mulder on 6/1/26.
//

import SwiftUI
import SwiftData

@main
struct KairosApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Pomodoro.self, Goal.self, Milestone.self, Step.self, TaskItem.self
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            GoalsView()
        }
        .modelContainer(sharedModelContainer)
        .commands {
            CommandMenu("Milestone") {
                AddMilestoneButton()
            }
        }
    }
}

// Menu command (⌥⌘M) that adds a milestone to the Goal currently shown in the
// detail pane. GoalDetailView publishes the action via focusedSceneValue, so
// this is enabled only while a Goal is selected and disabled otherwise.
private struct AddMilestoneButton: View {
    @FocusedValue(\.addMilestone) private var addMilestone

    var body: some View {
        Button("Add Milestone") {
            addMilestone?.perform()
        }
        .keyboardShortcut("m", modifiers: [.command, .option])
        .disabled(addMilestone == nil)
    }
}
