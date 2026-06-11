//
//  TaskItemRow.swift
//  Kairos
//
//  Created by Troy Mulder on 6/10/26.
//

import SwiftUI
import SwiftData

// A single TaskItem row, owned by a Step. Works just like MilestoneRow,
// with TaskItem instead of Milestone and no add button.
//
// Horizontal layout, left to right:
//   1) Edit mode only — reorder handle (line.3.horizontal); dragging updates sortOrder
//   2) Always — the Task's order number (sortOrder + 1)
//   3) The Task detail: a Text, or a TextField in edit mode (focusable, so a
//      freshly added Task can be typed into immediately)
//   4) Edit mode only — trash button to delete the TaskItem

struct TaskItemRow: View {
    @Bindable var task: TaskItem
    let isEditing: Bool
    @FocusState.Binding var focusedTask: PersistentIdentifier?
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if isEditing {
                Image(systemName: "line.3.horizontal")
                    .foregroundStyle(.secondary)
            }

            Text("\(task.sortOrder + 1)")
                .foregroundStyle(.white)

            if isEditing {
                TextField("Task", text: $task.detail.limited(to: 100))
                    .textFieldStyle(.plain)
                    .foregroundStyle(.red)
                    .focused($focusedTask, equals: task.persistentModelID)

                Spacer()

                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.red)
            } else {
                Text(task.detail)
                    .foregroundStyle(.red)
                Spacer()
            }
        }
        .padding(.vertical, 8)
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
            focusedTask: $focus,
            onDelete: {}
        )

        Divider()

        Text("Read-only — number + detail only")
            .font(.caption)
            .foregroundStyle(.secondary)
        TaskItemRow(
            task: TaskItem(detail: "Write the failing test first", sortOrder: 1),
            isEditing: false,
            focusedTask: $focus,
            onDelete: {}
        )
    }
    .modelContainer(for: Goal.self, inMemory: true)
    .padding()
}
