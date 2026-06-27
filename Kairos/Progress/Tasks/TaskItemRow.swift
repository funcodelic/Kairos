//
//  TaskItemRow.swift
//  Kairos
//
//  Created by Troy Mulder on 6/10/26.
//

import SwiftUI
import SwiftData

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
                .foregroundStyle(task.isComplete ? .secondary : .primary)

            if isEditing {
                TextField("Task", text: $task.detail.limited(to: 100))
                    .textFieldStyle(.plain)
                    .foregroundStyle(.red)
                    .focused($focusedTask, equals: task.persistentModelID)
            } else {
                Text(task.detail)
                    .foregroundStyle(task.isComplete ? Color.secondary : Color.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            
            Spacer()
            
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
