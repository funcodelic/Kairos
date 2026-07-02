//
//  GoalDetailView.swift
//  Kairos
//
//  Created by Troy Mulder on 6/10/26.
//

import SwiftUI
import SwiftData

struct GoalDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var goal: Goal

    @State private var isEditing = false
    @State private var selectedMilestone: Milestone?
    @FocusState private var focusedMilestone: PersistentIdentifier?
    @FocusState private var titleFocused: Bool

    // Milestones in the user's manual order.
    private var orderedMilestones: [Milestone] {
        goal.milestones.sorted { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 16) {
                // Goal title with the rolled-up total on the right
                VStack(alignment: .leading, spacing: 6) {
                    // Goal: header
                    Text("Goal:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    // Goal title/status/time worked field
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        // Goal title text field/text
                        if isEditing {
                            TextField("Goal title", text: $goal.title.limited(to: 40))
                                .textFieldStyle(.plain)
                            //.font(.title2.bold())
                                .foregroundStyle(.purple)
                                .focused($titleFocused)
                        } else {
                            Text(goal.title)
                                .foregroundStyle(.purple)
                        }
                        
                        Spacer()
                        
                        // Accrued time working toward the goal
                        Text(goal.secondsWorkedString)
                            .foregroundStyle(.purple)
                    }//end Goal Title HStack
                }//end Goal Title VStack
                .font(.title.bold())
                
                // Goal Detail
                VStack(alignment: .leading, spacing: 6) {
                    Text("Detail:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if isEditing {
                        TextField("Goal detail", text: $goal.detail.limited(to: 100), axis: .vertical)
                            .textFieldStyle(.plain)
                            .lineLimit(1...5)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(goal.detail)
                            .foregroundStyle(.secondary)
                    }
                }//end Goal Detail VStack
                .font(.title2)
                
                // Goal Status
                VStack(alignment: .leading, spacing: 6) {
                    // Status: header
                    Text("Status:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    // Goal status and completion button
                    HStack(spacing: 6) {
                        // Goal Status
                        Text(goal.goalStatusString())
                            .foregroundStyle(.secondary)
                        
                        // Accomplish Goal button
                        if isCompletable {
                            Button("Accomplish") {
                                goal.isComplete = true
                                goal.completionDate = Date.now
                                goal.status = .accomplished
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.purple)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .overlay {
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(.purple, lineWidth: 1)
                            }
                        }
                        
                        Spacer()
                    }
                    .font(.title2)
                }//end Goal Status VStack
                .padding(.bottom, 10)
            }

            // Add Milestone — invisible until edit mode, but kept in the layout so the
            // header height (and the divider below) don't jump when toggling Edit.
            HStack {
                // Add Milestone button
                if isEditing {
                    Button(action: addMilestone) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.blue)
                    }
                    .buttonStyle(.plain)
                    .disabled(!isEditing)
                }
                
                // Header
                Text("Milestones")
                    .font(.title)
                    .foregroundStyle(.blue)

                // Spacer
                Spacer()

                // Edit/Done button
                Button(isEditing ? "Done" : "Edit") {
                    isEditing.toggle()
                }
            }
            .padding(.vertical, 4)
            
            // Milestones
            List {
                ForEach(orderedMilestones) { milestone in
                    if isEditing {
                        MilestoneRow(
                            milestone: milestone,
                            isEditing: isEditing,
                            focusedMilestone: $focusedMilestone,
                            onDelete: { delete(milestone) }
                        )
                    } else {
                        // Non-edit rows open the Milestone's detail. A Button (not a
                        // NavigationLink) avoids the List's selection highlight flashing
                        // blue on tap. navigationDestination(item:) clears the selection
                        // automatically when you navigate back.
                        Button {
                            selectedMilestone = milestone
                        } label: {
                            MilestoneRow(
                                milestone: milestone,
                                isEditing: isEditing,
                                focusedMilestone: $focusedMilestone,
                                onDelete: { delete(milestone) }
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .onMove(perform: move)
            }
            .listStyle(.inset)
        }
        .padding()
        .navigationTitle("Goals & Milestones")
        .navigationDestination(item: $selectedMilestone) { milestone in
            MilestoneDetailView(milestone: milestone)
        }
        // Publish "add milestone" to the scene so the ⇧⌘M menu command can target
        // this Goal from anywhere in the window. Force edit mode on first so the new
        // row's title field is visible and the cursor can land in it.
        .focusedSceneValue(\.addMilestone, AddMilestoneAction {
            isEditing = true
            addMilestone()
        })
        // Open unnamed goals straight into edit mode with the cursor in the title
        // field. Uses onChange(initial:) rather than onAppear because switching the
        // selected goal reuses this same view, so onAppear wouldn't fire again.
        .onChange(of: goal.persistentModelID, initial: true) {
            isEditing = goal.title.isEmpty
            if goal.title.isEmpty {
                DispatchQueue.main.async { titleFocused = true }
            }
        }
    }

    // MARK: - Milestone mutations

    private func addMilestone() {
        let milestone = Milestone(title: "", sortOrder: goal.milestones.count)
        modelContext.insert(milestone)
        // Append through the observed relationship (not milestone.goal = goal) so
        // SwiftUI sees the change to goal.milestones and refreshes the list immediately.
        goal.milestones.append(milestone)
        // Persist now so the milestone gets a permanent identifier. Otherwise its
        // temporary id flips on the next autosave, which tears down and recreates the
        // row mid-typing and drops keyboard focus.
        try? modelContext.save()
        // Drop the cursor straight into the new row's title field.
        DispatchQueue.main.async {
            focusedMilestone = milestone.persistentModelID
        }
    }

    private func delete(_ milestone: Milestone) {
        // Remove from the observed relationship first so the list refreshes
        // immediately, then delete from the store.
        goal.milestones.removeAll { $0 === milestone }
        modelContext.delete(milestone)
        // Re-pack sortOrder to 0..<n so the displayed numbers stay gap-free and the
        // next add (which uses count as its sortOrder) can't collide with an existing one.
        for (index, milestone) in orderedMilestones.enumerated() {
            milestone.sortOrder = index
        }
    }

    private func move(from source: IndexSet, to destination: Int) {
        var ordered = orderedMilestones
        ordered.move(fromOffsets: source, toOffset: destination)
        for (index, milestone) in ordered.enumerated() {
            milestone.sortOrder = index
        }
    }
    
    private var isCompletable: Bool {
        !goal.isComplete &&
        !goal.milestones.isEmpty &&
        goal.milestones.allSatisfy { $0.isComplete }
    }
}

// Enforces a hard character limit on a String binding: input past the
// limit is dropped, so the field simply stops accepting characters.
extension Binding where Value == String {
    func limited(to limit: Int) -> Binding<String> {
        Binding(
            get: { wrappedValue },
            set: { wrappedValue = String($0.prefix(limit)) }
        )
    }
}

// A closure the app-level "Add Milestone" menu command invokes to add a
// milestone to whichever Goal is currently shown in the detail pane.
struct AddMilestoneAction {
    let perform: () -> Void
}

extension FocusedValues {
    var addMilestone: AddMilestoneAction? {
        get { self[AddMilestoneKey.self] }
        set { self[AddMilestoneKey.self] = newValue }
    }

    private struct AddMilestoneKey: FocusedValueKey {
        typealias Value = AddMilestoneAction
    }
}

#Preview {
    GoalDetailView(goal: Goal(title: "Get GoalDetail view up and running."))
        .modelContainer(for: Goal.self, inMemory: true)
}
