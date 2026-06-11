//
//  MilestoneRow.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

import SwiftUI
import SwiftData

// A single Milestone within a Goal's detail list.
// Normally shows just the title. In edit mode it reveals a drag
// handle (reorder) and a trash button (delete), and the title
// becomes inline-editable.

struct MilestoneRow: View {
    @Bindable var milestone: Milestone
    let isEditing: Bool
    @FocusState.Binding var focusedMilestone: PersistentIdentifier?
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if isEditing {
                Image(systemName: "line.3.horizontal")
                    .foregroundStyle(.secondary)
            }

            Text("\(milestone.sortOrder + 1)")
                .foregroundStyle(.white)

            if isEditing {
                TextField("Milestone", text: $milestone.title.limited(to: 60))
                    .textFieldStyle(.plain)
                    .foregroundStyle(.blue)
                    .focused($focusedMilestone, equals: milestone.persistentModelID)

                Spacer()

                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.red)
            } else {
                Text(milestone.title)
                    .foregroundStyle(.blue)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 12)
    }
}

#Preview {
    @Previewable @FocusState var focus: PersistentIdentifier?
    MilestoneRow(
        milestone: Milestone(title: "Milestone 1"),
        isEditing: true,
        focusedMilestone: $focus,
        onDelete: {}
    )
    .modelContainer(for: Goal.self, inMemory: true)
    .padding()
}
