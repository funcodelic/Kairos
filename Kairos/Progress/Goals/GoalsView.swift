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
    // Sorted by priority so the visible order IS the priority order — that's what
    // makes drag-to-reorder coherent (dragging a row to a new slot writes new
    // priorities and the list stays put in the new order). creationDate is the
    // tiebreaker so goals sharing a priority — e.g. pre-existing goals that all
    // default to 1 before their first reorder — still get a stable, sensible order.
    @Query(sort: [SortDescriptor(\Goal.priority), SortDescriptor(\Goal.creationDate)])
    private var goals: [Goal]
    @State private var selectedGoal: Goal?
    // nil = "All" (no status filter).
    @State private var statusFilter: GoalStatus? = .inProgress
    // Reorder mode: the 3-line toggle below the list turns this on, which shows a
    // drag handle on each goal and lets the user drag to change priority.
    @State private var isReordering = false
    // The drill-down stack for the detail column. The sidebar never hides on its
    // own as this deepens: only the sidebar toggle shows and hides it.
    @State private var path = NavigationPath()
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    // Drives the effort sheet, opened by the chart button in the bottom bar.
    @State private var showingEffort = false
    // Work log mode, toggled by the message button and left only by tapping it again.
    // While on, the sidebar lists the daily work logs instead of the goals and the
    // detail column shows the selected day's conversation. The goal selection is
    // left alone underneath, so turning it off returns to the same goal.
    @State private var showingChat = false
    @State private var selectedLog: DailyWorkLog?
    // To Do mode, toggled by the clipboard button. While on, the sidebar shows the
    // day's to-do list instead of the goals, and the detail column keeps showing the
    // selected goal's drill-down so its tasks can be added to the list.
    @State private var toDoMode = ToDoMode()
    private var showingToDo: Bool {
        get { toDoMode.isOn }
        nonmutating set { toDoMode.isOn = newValue }
    }
    // Drives the user profile sheet: non-nil while it's up. The view is built by
    // UserProfileView.make when the button is tapped, which is what guarantees the
    // single UserProfile.
    @State private var profileView: UserProfileView?
    // What Edit > Delete (or the Delete key on the goals list) asked to delete, held
    // until the alert is answered.
    @State private var pendingDelete: PendingDelete?

    private enum PendingDelete {
        case goal(Goal)
        case log(DailyWorkLog)

        var question: String {
            switch self {
            case .goal(let goal):
                "Delete the goal '\(goal.title.isEmpty ? "Untitled" : goal.title)'?"
            case .log(let log):
                "Delete the work log for \(log.title)?"
            }
        }
    }

    // The selected goal or day, whichever the sidebar is showing.
    private var deletionTarget: PendingDelete? {
        if showingChat {
            return selectedLog.map { .log($0) }
        }
        return selectedGoal.map { .goal($0) }
    }

    // Goals matching the dropdown's selected status (all goals when "All" is picked).
    private var filteredGoals: [Goal] {
        guard let statusFilter else { return goals }
        return goals.filter { $0.status == statusFilter }
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            VStack(spacing: 0) {
                // Today's effort chart sits above the goals list. Hidden in To Do
                // and work log modes, so those lists start at the top.
                if !showingToDo && !showingChat {
                    SmallDailyEffort()
                }

                if showingChat {
                    DailyWorkLogListView(selection: $selectedLog)
                } else if showingToDo {
                    ToDoListView(selectedGoal: selectedGoal)
                } else {
                    List(selection: $selectedGoal) {
                        ForEach(goals) { goal in
                            GoalRow(goal: goal, isReordering: isReordering)
                                .tag(goal)
                                // Only draggable in reorder mode, so a normal tap still
                                // just selects the goal.
                                .moveDisabled(!isReordering)
                        }
                        .onMove(perform: moveGoals)
                    }
                    .listStyle(.inset)
                    // The Delete key on the selected goal asks the same question as
                    // Edit > Delete.
                    .onDeleteCommand {
                        if let selectedGoal { pendingDelete = .goal(selectedGoal) }
                    }
                }

                // Bottom bar: Add Goal, and the reorder-mode toggle beside it. Both
                // act on the goals list, so they're disabled in work log mode.
                HStack {
                    Button(action: addGoal) {
                        Image(systemName: "plus")
                            .font(.title3)
                            .contentShape(Rectangle())
                            .foregroundStyle(.purple)
                    }
                    .buttonStyle(.plain)
                    .disabled(showingChat || showingToDo)

                    // Toggle reorder mode. Tinted purple while active so it reads as
                    // "on"; tapping again returns the list to normal (tap-to-select).
                    Button {
                        isReordering.toggle()
                    } label: {
                        Image(systemName: "line.3.horizontal")
                            .font(.title3)
                            .contentShape(Rectangle())
                            .foregroundStyle(isReordering ? .purple : .secondary)
                    }
                    .buttonStyle(.plain)
                    .disabled(showingChat || showingToDo)

                    Spacer()

                    // Turns To Do mode on and off. Purple while it's on; off whenever
                    // work log mode is on.
                    Button {
                        showingToDo.toggle()
                        if showingToDo { isReordering = false }
                    } label: {
                        Image(systemName: "list.clipboard")
                            .font(.title3)
                            .contentShape(Rectangle())
                            .foregroundStyle(showingToDo ? .purple : .secondary)
                    }
                    .buttonStyle(.plain)
                    .disabled(showingChat)

                    // Opens the effort charts in a sheet. Tinted purple while the
                    // sheet is up, gray otherwise — same on/off treatment as the reorder
                    // button above.
                    Button {
                        showingEffort = true
                    } label: {
                        Image(systemName: "chart.bar")
                            .font(.title3)
                            .contentShape(Rectangle())
                            .foregroundStyle(showingEffort ? .purple : .secondary)
                    }
                    .buttonStyle(.plain)

                    // Turns work log mode on and off. Purple while it's on. Turning it
                    // on opens today's log, creating it if this is the day's first visit.
                    Button {
                        showingChat.toggle()
                        if showingChat {
                            isReordering = false
                            showingToDo = false
                            selectedLog = DailyWorkLog.today(in: modelContext)
                        }
                    } label: {
                        Image(systemName: "message")
                            .font(.title3)
                            .contentShape(Rectangle())
                            .foregroundStyle(showingChat ? .purple : .secondary)
                    }
                    .buttonStyle(.plain)

                    // Opens the user profile in a sheet, over whatever the detail
                    // column is showing. Purple while the sheet is up.
                    Button {
                        profileView = UserProfileView.make(in: modelContext)
                    } label: {
                        Image(systemName: "person.crop.circle")
                            .font(.title3)
                            .contentShape(Rectangle())
                            .foregroundStyle(profileView != nil ? .purple : .secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                // Opaque, in the same gray as the effort chart at the top, so the
                // sidebar's translucency doesn't let the desktop tint the bar.
                .background(Color(nsColor: .windowBackgroundColor))
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            if showingChat {
                if let selectedLog {
                    // Keyed by the log so the draft and reply state start fresh
                    // for each day.
                    ChatView(log: selectedLog)
                        .id(selectedLog.persistentModelID)
                } else {
                    Text("Select a day")
                }
            } else if let selectedGoal {
                NavigationStack(path: $path) {
                    GoalDetailView(goal: selectedGoal, path: $path)
                        .navigationDestination(for: Milestone.self) { milestone in
                            MilestoneDetailView(milestone: milestone, path: $path)
                                .environment(toDoMode)
                        }
                        .navigationDestination(for: TaskItem.self) { task in
                            TaskPomodoroView(task: task)
                        }
                }
                .environment(toDoMode)
            } else if goals.isEmpty {
                // No goals yet: point at the + rather than ask for a selection.
                VStack(spacing: 8) {
                    Text("Get started on your first goal")
                        .font(.title2)
                    Text("Tap + below.")
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("Select a goal")
            }
        }
        // Switching goals pops back to that goal's root instead of leaving the stack
        // pointing at the previous goal's (now stale) milestones/tasks.
        .onChange(of: selectedGoal) {
            path = NavigationPath()
        }
        // Claude Code is about to delete something (see ClaudeAccess): step off any
        // screen that could be showing it, as the delete actions here do.
        .onReceive(NotificationCenter.default.publisher(for: .claudeAccessWillDelete)) { note in
            guard let goal = note.object as? Goal, selectedGoal === goal else { return }
            path = NavigationPath()
            if note.userInfo?["isGoal"] as? Bool == true {
                selectedGoal = nil
            }
        }
        // Edit > Delete, enabled while a goal (or, in work log mode, a day) is selected.
        .focusedSceneValue(\.deleteSelection, deletionTarget.map { target in
            DeleteSelectionAction { pendingDelete = target }
        })
        .alert(
            pendingDelete?.question ?? "",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            presenting: pendingDelete
        ) { target in
            Button("Cancel", role: .cancel) { }
            Button("Confirm", role: .destructive) { confirmDelete(target) }
        }
        .sheet(isPresented: $showingEffort) {
            EffortView()
        }
        .sheet(isPresented: Binding(
            get: { profileView != nil },
            set: { if !$0 { profileView = nil } }
        )) {
            profileView
        }
    }

    private func addGoal() {
        // New goals go to the end of the priority order: one past the current
        // highest, so the first goal is 1, the next 2, and so on.
        let nextPriority = (goals.map(\.priority).max() ?? 0) + 1
        let newGoal = Goal(title: "", priority: nextPriority)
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

    private func confirmDelete(_ target: PendingDelete) {
        switch target {
        case .goal(let goal): delete(goal)
        case .log(let log): delete(log)
        }
    }

    private func delete(_ goal: Goal) {
        withAnimation {
            // Avoid leaving the detail pane pointing at a deleted object.
            if selectedGoal === goal {
                selectedGoal = nil
            }
            modelContext.delete(goal)
            // Close the priority gaps the deletion leaves behind: renumber the
            // survivors 1, 2, 3… in their existing priority order so the sequence
            // stays contiguous. (Deleting the goal at priority 3 of five turns the
            // goals at 4 and 5 into 3 and 4.) `goals` still contains the deleted
            // object here — the @Query won't refresh until the next view update —
            // so filter it out by identity.
            let survivors = goals
                .filter { $0 !== goal }
                .sorted { $0.priority < $1.priority }
            for (offset, goal) in survivors.enumerated() {
                goal.priority = offset + 1
            }
        }
    }

    private func delete(_ log: DailyWorkLog) {
        // Avoid leaving the detail pane pointing at a deleted object.
        if selectedLog === log {
            selectedLog = nil
        }
        modelContext.delete(log)
        try? modelContext.save()
    }

    // Dragged a goal to a new slot in the priority-sorted list. Move it within the
    // current order, then renumber 1, 2, 3… so the dragged goal and every goal it
    // shifted past take their new priorities. (Mirrors moveTasks in
    // MilestoneDetailView.)
    private func moveGoals(from source: IndexSet, to destination: Int) {
        withAnimation {
            var ordered = goals
            ordered.move(fromOffsets: source, toOffset: destination)
            for (index, goal) in ordered.enumerated() {
                goal.priority = index + 1
            }
        }
    }
}

#Preview {
    GoalsView()
        .modelContainer(for: Goal.self, inMemory: true)
}

// A closure the app-level Edit > Delete command invokes to ask for deletion of the
// selected goal or work log. Nil (so the menu item is disabled) when nothing is selected.
struct DeleteSelectionAction {
    let perform: () -> Void
}

extension FocusedValues {
    var deleteSelection: DeleteSelectionAction? {
        get { self[DeleteSelectionKey.self] }
        set { self[DeleteSelectionKey.self] = newValue }
    }

    private struct DeleteSelectionKey: FocusedValueKey {
        typealias Value = DeleteSelectionAction
    }
}
