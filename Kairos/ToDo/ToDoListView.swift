//
//  ToDoListView.swift
//  Kairos
//
//  The day's to-do list, shown in the sidebar while the clipboard button is on.
//  Sections are goals in priority order (headers purple, blue, green, then dark
//  gray); rows are the TaskItems chosen for today. Double-click a row to check it
//  off or back on.
//

import SwiftUI
import SwiftData

struct ToDoListView: View {
    @Environment(\.modelContext) private var modelContext
    // Observed so the list redraws as sections and items come and go.
    @Query private var lists: [ToDoList]
    // The goal chosen in the goals list: the + menu offers its tasks.
    let selectedGoal: Goal?

    // Delete mode, toggled by the trash button: every row shows a trashcan.
    @State private var isDeleting = false
    @State private var confirmingReset = false

    private var toDoList: ToDoList {
        lists.first ?? ToDoList.getInstance(in: modelContext)
    }

    // Section header backgrounds: the first three goals, then everything else.
    private static let headerColors: [Color] = [
        Color(red: 153 / 255, green: 26 / 255, blue: 94 / 255),   // purple
        Color(red: 0, green: 77 / 255, blue: 128 / 255),          // dark blue
        Color(red: 1 / 255, green: 113 / 255, blue: 0),           // dark green
    ]
    private static let restColor = Color(red: 108 / 255, green: 108 / 255, blue: 108 / 255)

    private func headerColor(at index: Int) -> Color {
        index < Self.headerColors.count ? Self.headerColors[index] : Self.restColor
    }

    private var isEmpty: Bool { toDoList.orderedGoals.isEmpty }

    // The selected goal's incomplete tasks that aren't on the list yet.
    private var addableTasks: [TaskItem] {
        guard let selectedGoal else { return [] }
        return selectedGoal.milestones
            .sorted { $0.sortOrder < $1.sortOrder }
            .flatMap { $0.steps.sorted { $0.sortOrder < $1.sortOrder } }
            .flatMap { $0.tasks.sorted { $0.sortOrder < $1.sortOrder } }
            .filter { !$0.isComplete && !toDoList.contains($0) }
    }

    // "total: 1h 33m 23s", right-justified, with a divider under it placed level
    // with the line under the first step header in MilestoneDetailView.
    // Shown only once some item on the list has been worked on today.
    private var dayTotal: some View {
        VStack(spacing: 0) {
            Text("total: \(WorkedTime.full(toDoList.secondsWorked))")
                .font(.callout)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .padding(.trailing, ToDoListLayout.trailingInset)
            Divider()
        }
        .frame(height: 33)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Menu {
                    ForEach(addableTasks) { task in
                        Button(task.detail.isEmpty ? "Untitled task" : task.detail) {
                            toDoList.add(task, in: modelContext)
                        }
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.title3)
                        .foregroundStyle(.purple)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .disabled(addableTasks.isEmpty)
                .help("Add one of the selected goal's tasks to today's To-Do list.")

                Text("To Do")
                    .font(.headline)
                    .frame(maxWidth: .infinity)

                Button {
                    confirmingReset = true
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.title3)
                }
                .buttonStyle(.plain)
                .help("Reset: clear today's To-Do list.")

                Button {
                    isDeleting.toggle()
                } label: {
                    Image(systemName: "trash")
                        .font(.title3)
                        .foregroundStyle(isDeleting ? Color.tomato : Color.primary)
                }
                .buttonStyle(.plain)
                .disabled(isEmpty)
                .help("Show a trashcan on each item, to remove items from today's To-Do list.")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            // Opaque, like the effort chart above it: otherwise the sidebar's
            // translucency lets the desktop tint this bar.
            .background(Color(nsColor: .windowBackgroundColor))

            // The day so far: today's time worked on the list against time wasted.
            WorkVsWastedDayView(secondsWorked: toDoList.secondsWorked)
                .padding(.horizontal, 14)
                // Tall enough that the list below starts level with the task rows
                // under MilestoneDetailView's "Steps & Tasks" header.
                .padding(.vertical, 30)
                // Opaque, like the bar above it, so the desktop doesn't tint it.
                .background(Color(nsColor: .windowBackgroundColor))

            List {
                // Headers are ordinary rows, not Section headers: the list draws a
                // full-width line under its first Section header and sets the gaps
                // itself. As rows, the gaps are ours.
                if toDoList.secondsWorked > 0 {
                    dayTotal
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                }

                ForEach(Array(toDoList.orderedGoals.enumerated()), id: \.element.persistentModelID) { index, section in
                    ToDoListSectionHeader(section: section, color: headerColor(at: index))
                        // Space above: under the total's divider for the first
                        // header, between goal groups for the rest.
                        .padding(.top, index == 0 ? 10 : 20)
                        .padding(.bottom, 4)
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)

                    ForEach(section.orderedItems) { item in
                        ToDoListItemRow(item: item, isDeleting: isDeleting) {
                            toDoList.remove(item, in: modelContext)
                        }
                        .onTapGesture(count: 2) {
                            item.isComplete.toggle()   // no effect while the task itself is complete
                        }
                    }
                }
            }
            .listStyle(.inset)
            // The inset list adds a top margin above its first section.
            .contentMargins(.top, 0, for: .scrollContent)
        }
        .alert("Clear today's To-Do list?", isPresented: $confirmingReset) {
            Button("Cancel", role: .cancel) { }
            Button("Reset", role: .destructive) {
                isDeleting = false
                toDoList.reset(in: modelContext)
            }
        }
        // Nothing left to delete: leave delete mode, since the trash button disables.
        .onChange(of: isEmpty) {
            if isEmpty { isDeleting = false }
        }
    }
}

#Preview {
    ToDoListView(selectedGoal: nil)
        .modelContainer(for: ToDoList.self, inMemory: true)
}
