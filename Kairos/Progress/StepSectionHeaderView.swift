//
//  StepSectionHeaderView.swift
//  Kairos
//
//  Created by Troy Mulder on 6/10/26.
//

import SwiftUI
import SwiftData

// Section-header row representing a single Step in the Progress tree:
// Goal > Milestone > Step > TaskItem. It owns one Step; its TaskItemRows
// render as the rows beneath it.
//
// Horizontal layout (per the sprint spec), left to right:
//   1) Edit mode only — up/down buttons to move the Step among its siblings
//      (List can't drag-reorder Sections, so we nudge sortOrder instead)
//   2) Edit mode only — filled add-circle (red) to add a TaskItem to this Step
//   3) Always — the Step's order number (sortOrder + 1)
//   4) The Step detail: a Text, or a TextField in edit mode
//   5) Edit mode only — trash button to delete the Step (cascades to its TaskItems)
//
// Section expand/collapse (the chevron) is handled later, at the
// MilestoneDetailView integration step where the Sections live.

struct StepSectionHeaderView: View {
    @Bindable var step: Step
    let isEditing: Bool
    @FocusState.Binding var focusedStep: PersistentIdentifier?
    let onMoveUp: (() -> Void)?      // nil at the top — button disabled
    let onMoveDown: (() -> Void)?    // nil at the bottom — button disabled
    let onAddTask: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if isEditing {
                // 1) Move this Step up/down among its siblings.
                VStack(spacing: 2) {
                    Button { onMoveUp?() } label: {
                        Image(systemName: "chevron.up")
                    }
                    .buttonStyle(.borderless)
                    .disabled(onMoveUp == nil)

                    Button { onMoveDown?() } label: {
                        Image(systemName: "chevron.down")
                    }
                    .buttonStyle(.borderless)
                    .disabled(onMoveDown == nil)
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                // 2) Add a TaskItem to this Step.
                Button(action: onAddTask) {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(.red)
                }
                .buttonStyle(.borderless)
            }

            // 3) Order number, always shown.
            Text("\(step.sortOrder + 1)")
                .foregroundStyle(.white)

            // 4) Step detail — editable in edit mode.
            if isEditing {
                TextField("Step", text: $step.detail.limited(to: 100))
                    .textFieldStyle(.plain)
                    .foregroundStyle(.orange)
                    .focused($focusedStep, equals: step.persistentModelID)
            } else {
                Text(step.detail)
                    .foregroundStyle(.orange)
            }

            Spacer()

            // 5) Delete the Step (and its TaskItems via cascade).
            if isEditing {
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.red)
            }
        }
        .padding(.vertical, 8)
    }
}

#Preview {
    @Previewable @FocusState var focus: PersistentIdentifier?
    StepSectionHeaderView(
        step: Step(detail: "Set up the project skeleton", sortOrder: 0),
        isEditing: true,
        focusedStep: $focus,
        onMoveUp: {},
        onMoveDown: {},
        onAddTask: {},
        onDelete: {}
    )
    .modelContainer(for: Goal.self, inMemory: true)
    .padding()
}
