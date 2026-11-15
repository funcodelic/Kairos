//
//  DailyWorkLogListView.swift
//  Kairos
//
//  The list of daily work logs, newest first. Takes the Goals list's place in the
//  sidebar while the brain button is on; selecting a day opens its conversation in
//  the detail column.
//

import SwiftUI
import SwiftData

struct DailyWorkLogListView: View {
    @Query(sort: \DailyWorkLog.date, order: .reverse) private var logs: [DailyWorkLog]
    @Binding var selection: DailyWorkLog?
    @Environment(\.modelContext) private var modelContext
    // The log a swipe asked to delete, held until the alert is answered.
    @State private var logToDelete: DailyWorkLog?

    var body: some View {
        List(selection: $selection) {
            ForEach(logs) { log in
                Text(log.title)
                    .tag(log)
                    // Swipe the row left for Delete. It only asks: the alert below
                    // is the second step that actually deletes.
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            logToDelete = log
                        }
                    }
            }
        }
        .listStyle(.inset)
        .alert(
            "Delete this conversation?",
            isPresented: Binding(
                get: { logToDelete != nil },
                set: { if !$0 { logToDelete = nil } }
            ),
            presenting: logToDelete
        ) { log in
            Button("Delete", role: .destructive) { delete(log) }
            Button("Cancel", role: .cancel) { }
        } message: { log in
            Text("\(log.title) and all of its messages will be removed.")
        }
    }

    private func delete(_ log: DailyWorkLog) {
        // Avoid leaving the detail pane pointing at a deleted object.
        if selection === log {
            selection = nil
        }
        modelContext.delete(log)
        try? modelContext.save()
    }
}

#Preview {
    DailyWorkLogListView(selection: .constant(nil))
        .modelContainer(for: DailyWorkLog.self, inMemory: true)
}
