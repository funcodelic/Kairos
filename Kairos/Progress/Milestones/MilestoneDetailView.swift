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

    @State private var isEditing = false
    @State private var selectedTask: TaskItem?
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

            // Milestone and time worked on the goal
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
                if isEditing {
                    // Add Step button
                    Button(action: addStep) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.orange)
                    }
                    .buttonStyle(.plain)
                    //.opacity(isEditing ? 1 : 0)
                    .disabled(!isEditing)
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

            //Divider()
            
            // Steps as Sections; their TaskItems as the rows beneath each header.
            List {
                ForEach(orderedSteps) { step in
                    Section {
                        ForEach(orderedTasks(of: step)) { task in
                            if isEditing {
                                TaskItemRow(
                                    task: task,
                                    isEditing: isEditing,
                                    focusedTask: $focusedID,
                                    onDelete: { deleteTask(task) }
                                )
                            } else {
                                // Non-edit rows open the Task's detail. A Button (not a
                                // NavigationLink) avoids the List keeping the row "selected"
                                // after you return — which left it highlighted and blocked
                                // reopening it in one click. navigationDestination(item:)
                                // clears selectedTask automatically when you navigate back.
                                Button {
                                    selectedTask = task
                                } label: {
                                    TaskItemRow(
                                        task: task,
                                        isEditing: isEditing,
                                        focusedTask: $focusedID,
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
                            focusedStep: $focusedID,
                            onMoveUp: canMoveStep(step, by: -1) ? { moveStep(step, by: -1) } : nil,
                            onMoveDown: canMoveStep(step, by: 1) ? { moveStep(step, by: 1) } : nil,
                            onAddTask: { addTask(to: step) },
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
        .navigationDestination(item: $selectedTask) { task in
            TaskPomodoroView(task: task)
        }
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
        // Mirror the milestone-add flow: append through the observed relationship
        // and save so the new Step gets a stable identity, then focus its field.
        let step = Step(detail: "", sortOrder: milestone.steps.count)
        modelContext.insert(step)
        milestone.steps.append(step)
        try? modelContext.save()
        DispatchQueue.main.async { focusedID = step.persistentModelID }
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
        DispatchQueue.main.async { focusedID = task.persistentModelID }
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
    MilestoneDetailView(milestone: sampleMilestone())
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
