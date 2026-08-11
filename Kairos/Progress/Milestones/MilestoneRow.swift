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
    let isEditing: Bool           // Global Edit mode: show reorder + delete chrome
    let isDetailEditing: Bool     // Show the title TextField (global Edit or a fresh inline add)
    @FocusState.Binding var focusedMilestone: PersistentIdentifier?
    let onCommit: () -> Void      // Return pressed — leave the row's local edit mode
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            // Reorder handle in edit mode
            if isEditing {
                Image(systemName: "line.3.horizontal")
                    .foregroundStyle(.secondary)
            }

            // Milestone order number
            Text("\(milestone.sortOrder + 1)")
                .foregroundStyle(milestone.isComplete ? .secondary : .primary)

            // TextField or Text of the milestone detail
            if isDetailEditing {
                TextField("Milestone", text: $milestone.title.limited(to: 60))
                    .textFieldStyle(.plain)
                    .foregroundStyle(milestone.isComplete ? .secondary : Color.blue)
                    .focused($focusedMilestone, equals: milestone.persistentModelID)
                    .onSubmit(onCommit)
            } else {
                Text(milestone.title)
                    .foregroundStyle(milestone.isComplete ? .secondary : Color.blue)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            
            // Spacer
            Spacer()
            
            // Milestone Completion button/status text
            if isCompletable {
                Button("Complete") {
                    milestone.isComplete = true
                    milestone.completionDate = Date.now
                }
                .buttonStyle(.plain)
                .foregroundStyle(.blue)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(.blue, lineWidth: 1)
                }
            } else {
                Text(milestoneStatusString())
                    .foregroundStyle(milestone.isComplete ? .secondary : Color.blue)
            }
            
            // Total time accrued working on the milestone
            Text(milestone.secondsWorkedString)
                .foregroundStyle(milestone.isComplete ? .secondary : Color.blue)
            
            // Trash button to delete the milestone in edit mode
            // OR the chevron button for selecting the milestone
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
        .font(.title2)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
    
    private var isCompletable: Bool {
        !milestone.isComplete &&
        !milestone.steps.isEmpty &&
        milestone.steps.allSatisfy { $0.isComplete }
    }
    
    private func milestoneStatusString() -> String {
        guard milestone.startDate != nil else { return "Idle" }
        return milestone.isComplete ? "Complete" : "In Progress"
    }
}

#Preview {
    @Previewable @FocusState var focus: PersistentIdentifier?
    MilestoneRow(
        milestone: Milestone(title: "Milestone 1"),
        isEditing: true,
        isDetailEditing: true,
        focusedMilestone: $focus,
        onCommit: {},
        onDelete: {}
    )
    .modelContainer(for: Goal.self, inMemory: true)
    .padding()
}
