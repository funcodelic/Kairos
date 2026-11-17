//
//  ToDoListItemRow.swift
//  Kairos
//

import SwiftUI

// [ hidden-until-complete green checkmark ] [ task detail ] [ time worked ]
// The checkmark always takes its space, so the text doesn't shift when it appears.
// Once complete the text goes secondary.
// In delete mode a tomato trashcan sits at the right of the row.
// (Reorder handle and times come later.)
struct ToDoListItemRow: View {
    let item: ToDoListItem
    var isDeleting = false
    var onDelete: () -> Void = {}

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark")
                .foregroundStyle(item.isDone ? Color.green : Color.clear)

            Text(item.taskDetail)
                .font(.title2)
                .foregroundStyle(textStyle)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)

            // Today's time worked on the task (1h 33m 23s, hours and minutes only
            // when reached). Absent until the task has been worked on today.
            if item.secondsWorked > 0 {
                Text(WorkedTime.full(item.secondsWorked))
                    .font(.callout)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }

            if isDeleting {
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.title3)
                        .foregroundStyle(Color.tomato)
                }
                .buttonStyle(.plain)
                .help("Remove this item from today's To-Do list.")
            }
        }
        .padding(.vertical, 2)
        .padding(.trailing, ToDoListLayout.trailingInset)
        .contentShape(Rectangle())
    }

    private var textStyle: Color {
        item.isDone ? .secondary : .primary
    }
}
