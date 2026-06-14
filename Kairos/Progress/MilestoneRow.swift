//
//  MilestoneRow.swift
//  Kairos
//
//  Created by Troy Mulder on 6/8/26.
//

import SwiftUI
import SwiftData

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
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(milestone.secondsWorkedString)
                    .foregroundStyle(.blue)
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.title2)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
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
