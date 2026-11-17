//
//  ToDoListItemRow.swift
//  Kairos
//

import SwiftUI

// [ hidden-until-complete green checkmark ] [ task detail ]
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
        .contentShape(Rectangle())
    }

    private var textStyle: Color {
        item.isDone ? .secondary : .primary
    }
}
