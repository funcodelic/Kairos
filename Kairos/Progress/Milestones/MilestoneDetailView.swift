//
//  MilestoneDetailView.swift
//  Kairos
//
//  Created by Troy Mulder on 6/10/26.
//
//

import SwiftUI
import SwiftData

struct MilestoneDetailView: View {
    @Environment(\.modelContext) private var modelContext
    let milestone: Milestone
    // The detail column's navigation stack, owned by GoalsView.
    @Binding var path: NavigationPath

    @State private var isEditing = false
    // The one step/task currently in local edit mode (freshly added via an
    // Add button), independent of the global Edit button.
    @State private var editingStepID: PersistentIdentifier?
    @State private var editingTaskID: PersistentIdentifier?
    @FocusState private var focusedID: PersistentIdentifier?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Goal and time worked on it
            HStack {
                // The goal this milestone belongs to
                if let goalTitle = milestone.goal?.title {
                    Text("Goal: \(goalTitle)")
                }
                Spacer()
                // The total time worked on the goal
                if let goal = milestone.goal {
                    Text(goal.secondsWorkedString)
                }
            }
            .font(.title3)
            .foregroundStyle(.purple)

            // Milestone and time worked on it
            HStack {
                // The milestone itself
                Text("Milestone: \(milestone.title)")
                Spacer()
                // Total time worked on the milestone
                Text(milestone.secondsWorkedString)
            }
            .font(.title3)
            .foregroundStyle(.blue)
            .padding(.bottom, 10)
            
            // Add Step button, Title, and Edit button
            HStack {
                if !milestone.isComplete {
                    // Add Step button
                    Button(action: addStep) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.orange)
                    }
                    .buttonStyle(.plain)
                }
                
                // Header
                HStack(spacing: 3) {
                    Text("Steps ")
                        .font(.title)
                        .foregroundStyle(.orange)
                    Text("& Tasks")
                        .font(.title)
                        .foregroundStyle(.red)
                }

                Spacer()

                // Edit button
                Button(isEditing ? "Done" : "Edit") {
                    isEditing.toggle()
                }
            }
            .padding(.vertical, 4)
            
            // Steps as Sections; their TaskItems as the rows beneath each header.
            List {
                ForEach(orderedSteps) { step in
                    Section {
                        ForEach(orderedTasks(of: step)) { task in
                            let isInlineEditing = editingTaskID == task.persistentModelID
                            if isEditing || isInlineEditing {
                                // Global Edit shows the reorder/trash chrome; a freshly
                                // added task shows only its focused TextField until Return.
                                TaskItemRow(
                                    task: task,
                                    isEditing: isEditing,
                                    isDetailEditing: isEditing || isInlineEditing,
                                    focusedTask: $focusedID,
                                    onCommit: { commitInlineTask(task) },
                                    onDelete: { deleteTask(task) }
                                )
                            } else {
                                // Non-edit rows open the Task's detail. A Button (not a
                                // NavigationLink) avoids the List keeping the row "selected"
                                // after you return — which left it highlighted and blocked
                                // reopening it in one click. Pushing onto GoalsView's path
                                // drives the drill-down to the Pomodoro timer.
                                Button {
                                    path.append(task)
                                } label: {
                                    TaskItemRow(
                                        task: task,
                                        isEditing: false,
                                        isDetailEditing: false,
                                        focusedTask: $focusedID,
                                        onCommit: {},
                                        onDelete: { deleteTask(task) }
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .onMove { moveTasks(in: step, from: $0, to: $1) }
                    } header: {
                        StepSectionHeaderView(
                            step: step,
                            isEditing: isEditing,
                            isDetailEditing: isEditing || editingStepID == step.persistentModelID,
                            focusedStep: $focusedID,
                            onMoveUp: canMoveStep(step, by: -1) ? { moveStep(step, by: -1) } : nil,
                            onMoveDown: canMoveStep(step, by: 1) ? { moveStep(step, by: 1) } : nil,
                            onAddTask: { addTask(to: step) },
                            onCommit: { commitInlineStep(step) },
                            onDelete: { deleteStep(step) }
                        )
                    }
                }
            }
            .listStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding()
        .navigationTitle("Steps & Tasks")
        // This screen is the top of the stack while the milestone is the only thing on the path; the complete
        // buttons wait for that before prompting.
        .environment(\.isScreenOnTop, path.count == 1)
    }

    // MARK: - Ordering

    private var orderedSteps: [Step] {
        milestone.steps.sorted { $0.sortOrder < $1.sortOrder }
    }

    private func orderedTasks(of step: Step) -> [TaskItem] {
        step.tasks.sorted { $0.sortOrder < $1.sortOrder }
    }

    // MARK: - Step mutations

    private func addStep() {
        // Append through the observed relationship and save so the new Step gets
        // a stable identity, then focus its field.
        let step = Step(detail: "", sortOrder: milestone.steps.count)
        modelContext.insert(step)
        milestone.steps.append(step)
        try? modelContext.save()
        // Put just this new step's header into local edit mode (not the global
        // Edit mode) and place the cursor in its empty TextField.
        editingStepID = step.persistentModelID
        DispatchQueue.main.async { focusedID = step.persistentModelID }
    }

    // Return was pressed on a Step header's TextField: leave local edit mode. If
    // the header was a fresh inline add left blank, discard the Step.
    private func commitInlineStep(_ step: Step) {
        let wasInline = editingStepID == step.persistentModelID
        editingStepID = nil
        focusedID = nil
        if wasInline && step.detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            deleteStep(step)
        }
    }

    private func deleteStep(_ step: Step) {
        milestone.steps.removeAll { $0 === step }
        modelContext.delete(step)
        for (index, step) in orderedSteps.enumerated() {
            step.sortOrder = index
        }
    }

    // Swap the Step with its neighbor and renumber. The sorted ForEach then
    // re-renders the Sections in the new order (drag-reorder isn't available).
    private func moveStep(_ step: Step, by offset: Int) {
        var ordered = orderedSteps
        guard let i = ordered.firstIndex(where: { $0 === step }),
              ordered.indices.contains(i + offset) else { return }
        ordered.swapAt(i, i + offset)
        for (index, step) in ordered.enumerated() {
            step.sortOrder = index
        }
    }

    private func canMoveStep(_ step: Step, by offset: Int) -> Bool {
        guard let i = orderedSteps.firstIndex(where: { $0 === step }) else { return false }
        return orderedSteps.indices.contains(i + offset)
    }

    // MARK: - Task mutations

    private func addTask(to step: Step) {
        let task = TaskItem(detail: "", sortOrder: step.tasks.count)
        modelContext.insert(task)
        step.tasks.append(task)
        try? modelContext.save()
        // Put just this new row into local edit mode (not the global Edit mode)
        // and place the cursor in its empty TextField.
        editingTaskID = task.persistentModelID
        DispatchQueue.main.async { focusedID = task.persistentModelID }
    }

    // Return was pressed on a row's TextField: leave local edit mode. If the row
    // was a fresh inline add left blank, discard it rather than keep an empty task.
    private func commitInlineTask(_ task: TaskItem) {
        let wasInline = editingTaskID == task.persistentModelID
        editingTaskID = nil
        focusedID = nil
        if wasInline && task.detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            deleteTask(task)
        }
    }

    private func deleteTask(_ task: TaskItem) {
        guard let step = task.step else { return }
        step.tasks.removeAll { $0 === task }
        modelContext.delete(task)
        for (index, task) in orderedTasks(of: step).enumerated() {
            task.sortOrder = index
        }
    }

    private func moveTasks(in step: Step, from source: IndexSet, to destination: Int) {
        var ordered = orderedTasks(of: step)
        ordered.move(fromOffsets: source, toOffset: destination)
        for (index, task) in ordered.enumerated() {
            task.sortOrder = index
        }
    }
}

#Preview {
    MilestoneDetailView(milestone: sampleMilestone(),
                        path: .constant(NavigationPath()))
        .modelContainer(for: Goal.self, inMemory: true)
}

private func sampleMilestone() -> Milestone {
    let goal = Goal(title: "Stretch")
    let milestone = Milestone(title: "Get up")
    milestone.goal = goal

    let step = Step(detail: "Warm up", sortOrder: 0)
    step.tasks = [
        TaskItem(detail: "Roll the shoulders", sortOrder: 0),
        TaskItem(detail: "Neck circles", sortOrder: 1)
    ]
    milestone.steps = [step]
    return milestone
}
