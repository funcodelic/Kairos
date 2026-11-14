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
    // The detail column's navigation stack, owned by GoalsView.
    @Binding var path: NavigationPath

    @State private var isEditing = false
    // The one milestone currently in local edit mode (freshly added via the
    // Add button), independent of the global Edit button.
    @State private var editingMilestoneID: PersistentIdentifier?
    @FocusState private var focusedMilestone: PersistentIdentifier?
    @FocusState private var titleFocused: Bool
    // Drives the goal timeline sheet, opened by the calendar button beside the detail.
    @State private var showingTimeline = false

    // Milestones in the user's manual order.
    private var orderedMilestones: [Milestone] {
        goal.milestones.sorted { $0.sortOrder < $1.sortOrder }
    }

    // The goal's due date beside the "due:" label: "-" until one is set, then e.g.
    // "Fri, Jan 1, 2027". Same format as the timeline sheet's readout.
    private var dueDateLabel: String {
        guard let dueDate = goal.dueDate else { return "-" }
        return dueDate.formatted(
            .dateTime.weekday(.abbreviated).month(.abbreviated).day().year()
        )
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
                    
                    // Goal detail text with the timeline button on the far right
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if isEditing {
                            TextField("Goal detail", text: $goal.detail.limited(to: 100), axis: .vertical)
                                .textFieldStyle(.plain)
                                .lineLimit(1...5)
                                .foregroundStyle(.secondary)
                                // Return in the detail field commits the goal and leaves
                                // edit mode; the title field has no onSubmit, so Return
                                // there does nothing.
                                .onSubmit { isEditing = false }
                        } else {
                            Text(goal.detail)
                                .foregroundStyle(.secondary)
                        }
                        
                        Spacer()
                        
                        // Due label and date texts
                        Text("due:")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                        Text(dueDateLabel)
                            .font(.title3)
                            .foregroundStyle(.primary)
                        // Opens the goal's timeline in a sheet. Always purple, unlike
                        // the chart button below the Goals list, which grays out when
                        // its sheet is down.
                        Button {
                            showingTimeline = true
                        } label: {
                            Image(systemName: "calendar")
                                .font(.title3)
                                .foregroundStyle(.purple)
                        }
                        .buttonStyle(.plain)
                    }//end Goal Detail HStack
                }//end Goal Detail VStack
                .font(.title2)
                
                // Goal Status, with the race against time beside it. Top-aligned so
                // the race's "Progress" label sits level with the "Status:" label.
                HStack(alignment: .top, spacing: 6) {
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
                            // Kept once accomplished, invisible, so it fades out
                            // in place rather than vanishing.
                            if isCompletable || goal.isComplete {
                                CompleteButton(title: "Accomplish", color: .purple,
                                               isComplete: goal.isComplete, fadesAwayWhenComplete: true) {
                                    goal.isComplete = true
                                    goal.completionDate = Date.now
                                    goal.status = .accomplished
                                }
                            }
                        }
                        .font(.title2)
                    }//end Goal Status VStack

                    Spacer()

                    // Progress (milestones complete) raced against time (start
                    // date to due date). Pushed to the trailing edge, so its bars
                    // end where the calendar button above ends.
                    RaceWithTimeView(goal: goal)
                        .frame(width: 270)
                }//end Goal Status HStack
                .padding(.bottom, 10)
            }

            // Add Milestone — invisible until edit mode, but kept in the layout so the
            // header height (and the divider below) don't jump when toggling Edit.
            HStack {
                // Add Milestone button
                Button(action: addMilestone) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.blue)
                }
                .buttonStyle(.plain)
                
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
                    let isInlineEditing = editingMilestoneID == milestone.persistentModelID
                    if isEditing || isInlineEditing {
                        // Global Edit shows the reorder/trash chrome; a freshly added
                        // milestone shows only its focused TextField until Return.
                        MilestoneRow(
                            milestone: milestone,
                            isEditing: isEditing,
                            isDetailEditing: isEditing || isInlineEditing,
                            focusedMilestone: $focusedMilestone,
                            onCommit: { commitInlineMilestone(milestone) },
                            onDelete: { delete(milestone) }
                        )
                    } else {
                        // Non-edit rows open the Milestone's detail. A Button (not a
                        // NavigationLink) avoids the List's selection highlight flashing
                        // blue on tap; pushing onto GoalsView's path drives the drill-down.
                        Button {
                            path.append(milestone)
                        } label: {
                            MilestoneRow(
                                milestone: milestone,
                                isEditing: false,
                                isDetailEditing: false,
                                focusedMilestone: $focusedMilestone,
                                onCommit: {},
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
        // This screen is the top of the stack while the path is empty; the complete
        // buttons wait for that before prompting.
        .environment(\.isScreenOnTop, path.isEmpty)
        .sheet(isPresented: $showingTimeline) {
            GoalTimelineView(goal: goal)
        }
        // Publish "add milestone" to the scene so the ⇧⌘M menu command can target
        // this Goal from anywhere in the window. addMilestone puts just the new row
        // into local inline-edit mode and focuses its title field.
        .focusedSceneValue(\.addMilestone, AddMilestoneAction {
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
        // Put just this new row into local edit mode (not the global Edit mode) and
        // drop the cursor straight into its empty title field.
        editingMilestoneID = milestone.persistentModelID
        DispatchQueue.main.async {
            focusedMilestone = milestone.persistentModelID
        }
    }

    // Return was pressed on a row's TextField: leave local edit mode. If the row was
    // a fresh inline add left blank, discard it rather than keep an empty milestone.
    private func commitInlineMilestone(_ milestone: Milestone) {
        let wasInline = editingMilestoneID == milestone.persistentModelID
        editingMilestoneID = nil
        focusedMilestone = nil
        if wasInline && milestone.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            delete(milestone)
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
    GoalDetailView(goal: Goal(title: "Get GoalDetail view up and running."),
                   path: .constant(NavigationPath()))
        .modelContainer(for: Goal.self, inMemory: true)
}
