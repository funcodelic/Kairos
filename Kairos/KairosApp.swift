//
//  KairosApp.swift
//  Kairos
//
//  Created by Troy Mulder on 6/1/26.
//

import SwiftUI
import SwiftData

// SwiftUI has no way to say "quit when the last window closes", so this tiny
// AppKit delegate does it: the red close button then ends the app.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct KairosApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Pomodoro.self, Goal.self, Milestone.self, Step.self, TaskItem.self, Fettina.self,
            UserProfile.self, UserProfilePhoto.self, UserPerformance.self,
            DailyWorkLog.self, Message.self,
            ToDoList.self, ToDoListGoal.self, ToDoListItem.self
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            let container = try ModelContainer(for: schema, configurations: [modelConfiguration])
            TaskItem.ensureUniqueIDs(in: container.mainContext)
            return container
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    init() {
        ClaudeAccess.shared.configure(container: sharedModelContainer)
    }

    var body: some Scene {
        WindowGroup {
            GoalsView()
        }
        .modelContainer(sharedModelContainer)
        .commands {
            CommandGroup(after: .pasteboard) {
                DeleteSelectionButton()
            }
            CommandMenu("Milestone") {
                AddMilestoneButton()
            }
        }

        // The task timer in the menu bar, only while a task's timer view is open.
        MenuBarExtra(isInserted: Binding(
            get: { TaskTimerStatus.shared.reading != nil },
            set: { _ in }
        )) {
            TaskTimerMenu()
        } label: {
            TaskTimerMenuBarLabel()
        }

        // Settings (⌘,): Claude Code's access to the app's data.
        Settings {
            ClaudeAccessView()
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

// Edit > Delete: asks to delete the selected goal, or the selected day in work log
// mode. GoalsView publishes the action, so it's disabled when nothing is selected.
private struct DeleteSelectionButton: View {
    @FocusedValue(\.deleteSelection) private var deleteSelection

    var body: some View {
        Button("Delete") {
            deleteSelection?.perform()
        }
        .disabled(deleteSelection == nil)
    }
}
