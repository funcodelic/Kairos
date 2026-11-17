//
//  TaskItemRow.swift
//  Kairos
//
//  Created by Troy Mulder on 6/10/26.
//

import SwiftUI
import SwiftData

struct TaskItemRow: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ToDoMode.self) private var toDoMode: ToDoMode?
    @Bindable var task: TaskItem
    let isEditing: Bool          // Global Edit mode: show reorder + delete chrome
    let isDetailEditing: Bool    // Show the detail TextField (global Edit or a fresh inline add)
    @FocusState.Binding var focusedTask: PersistentIdentifier?
    let onCommit: () -> Void     // Return pressed — leave the row's local edit mode
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if isEditing {
                Image(systemName: "line.3.horizontal")
                    .foregroundStyle(.secondary)
            }

            Text("\(task.sortOrder + 1)")
                .foregroundStyle(task.isComplete ? .secondary : .primary)

            if isDetailEditing && !task.isComplete {
                TextField("Task", text: $task.detail.limited(to: 100))
                    .textFieldStyle(.plain)
                    .foregroundStyle(.red)
                    .focused($focusedTask, equals: task.persistentModelID)
                    .onSubmit(onCommit)
            } else {
                Text(task.detail)
                    .foregroundStyle(task.isComplete ? Color.secondary : Color.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            
            Spacer()

            // Puts an unfinished task on today's To-Do list. Only in To Do mode (the
            // clipboard button), hidden while editing, and replaced by a checklist
            // mark once the task is on the list.
            if toDoMode?.isOn != true {
                EmptyView()
            } else if !task.isComplete && !isEditing && !task.toDoListItems.isEmpty {
                Image(systemName: "checklist")
                    .foregroundStyle(.secondary)
                    .help("On today's To-Do list.")
            } else if !task.isComplete && !isEditing {
                Button("Add") {
                    ToDoList.getInstance(in: modelContext).add(task, in: modelContext)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                .help("Add this task to today's To-Do list.")
            }

            if task.isComplete {
                Text("Complete")
                    .foregroundStyle(.secondary)
            }
            Text(task.secondsWorkedString)
                .foregroundStyle(task.isComplete ? Color.secondary : Color.red)
            
            if isEditing {
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.red)
            } else {
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.title3)
        .padding(.vertical, 8) // verticle space
        .padding(.leading, 20) // indent task rows
        .contentShape(Rectangle())
    }
}

#Preview {
    @Previewable @FocusState var focus: PersistentIdentifier?
    VStack(alignment: .leading, spacing: 24) {
        Text("Editing — handle + trash visible")
            .font(.caption)
            .foregroundStyle(.secondary)
        TaskItemRow(
            task: TaskItem(detail: "Write the failing test first", sortOrder: 0),
            isEditing: true,
            isDetailEditing: true,
            focusedTask: $focus,
            onCommit: {},
            onDelete: {}
        )

        Divider()

        Text("Local edit — just the TextField, no chrome")
            .font(.caption)
            .foregroundStyle(.secondary)
        TaskItemRow(
            task: TaskItem(detail: "", sortOrder: 1),
            isEditing: false,
            isDetailEditing: true,
            focusedTask: $focus,
            onCommit: {},
            onDelete: {}
        )

        Divider()

        Text("Read-only — number + detail only")
            .font(.caption)
            .foregroundStyle(.secondary)
        TaskItemRow(
            task: TaskItem(detail: "Write the failing test first", sortOrder: 2),
            isEditing: false,
            isDetailEditing: false,
            focusedTask: $focus,
            onCommit: {},
            onDelete: {}
        )
    }
    .modelContainer(for: Goal.self, inMemory: true)
    .padding()
}
