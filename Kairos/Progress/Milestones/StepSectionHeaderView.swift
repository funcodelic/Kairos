//
//  StepSectionHeaderView.swift
//  Kairos
//
//  Created by Troy Mulder on 6/10/26.
//

import SwiftUI
import SwiftData

struct StepSectionHeaderView: View {
    @Bindable var step: Step
    let isEditing: Bool              // Global Edit mode: show reorder + delete chrome
    let isDetailEditing: Bool        // Show the detail TextField (global Edit or a fresh inline add)
    @FocusState.Binding var focusedStep: PersistentIdentifier?
    let onMoveUp: (() -> Void)?      // nil at the top
    let onMoveDown: (() -> Void)?    // nil at the bottom
    let onAddTask: () -> Void
    let onCommit: () -> Void         // Return pressed — leave the header's local edit mode
    let onDelete: () -> Void

    // True once every TaskItem in this Step is complete
    private var isCompletable: Bool {
        !step.isComplete && !step.tasks.isEmpty && step.tasks.allSatisfy { $0.isComplete }
    }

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
            }

            // 2) Order number, always shown.
            Text("\(step.sortOrder + 1)")
                .foregroundStyle(step.isComplete ? .secondary : .primary)
            
            // 3) Add a TaskItem to this Step.
            if !step.isComplete {
                Button(action: onAddTask) {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(.red)
                }
                .buttonStyle(.borderless)
            }

            // 4) Step detail — editable in edit mode.
            if isDetailEditing && !step.isComplete {
                TextField("Step", text: $step.detail.limited(to: 100))
                    .textFieldStyle(.plain)
                    .foregroundStyle(.orange)
                    .focused($focusedStep, equals: step.persistentModelID)
                    .onSubmit(onCommit)
            } else {
                Text(step.detail)
                    .foregroundStyle(step.isComplete ? Color.secondary : Color.orange)
            }

            Spacer()
            
            // Step Completion button/text
            if isCompletable || step.isComplete {
                if step.isComplete {
                    Text("Complete")
                        .foregroundStyle(.secondary)
                } else {
                    Button("Complete") {
                        step.isComplete = true
                        step.completionDate = Date.now
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(.orange, lineWidth: 1)
                    }
                }
            }

            // Total time worked across this Step's tasks.
            Text(step.secondsWorkedString)
                .foregroundStyle(step.isComplete ? Color.secondary : Color.orange)

            // 5) Delete the Step (and its TaskItems via cascade).
            if isEditing {
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.red)
            } else {
                // Invisible stand-in for TaskItemRow's chevron, so the Step's worked
                // time lines up vertically with the tasks' worked times below it.
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .hidden()
            }
        }
        .font(.title3)
        .padding(.vertical, 8)
    }
}

#Preview {
    @Previewable @FocusState var focus: PersistentIdentifier?
    StepSectionHeaderView(
        step: Step(detail: "Set up the project skeleton", sortOrder: 0),
        isEditing: true,
        isDetailEditing: true,
        focusedStep: $focus,
        onMoveUp: {},
        onMoveDown: {},
        onAddTask: {},
        onCommit: {},
        onDelete: {}
    )
    .modelContainer(for: Goal.self, inMemory: true)
    .padding()
}
