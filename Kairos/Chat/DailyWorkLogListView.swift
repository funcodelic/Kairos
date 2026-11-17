//
//  DailyWorkLogListView.swift
//  Kairos
//
//  The list of daily work logs, newest first. Takes the Goals list's place in the
//  sidebar while the message button is on; selecting a day opens its conversation in
//  the detail column. Deleting a day is Edit > Delete, handled in GoalsView.
//

import SwiftUI
import SwiftData

struct DailyWorkLogListView: View {
    @Query(sort: \DailyWorkLog.date, order: .reverse) private var logs: [DailyWorkLog]
    @Binding var selection: DailyWorkLog?

    var body: some View {
        // No `selection:` on the List: its highlight follows focus and turns gray when
        // the conversation takes focus. The row draws the selection itself instead.
        List {
            ForEach(logs) { log in
                DailyWorkLogRow(log: log, isSelected: selection === log)
                    .onTapGesture { selection = log }
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 2, leading: 6, bottom: 2, trailing: 6))
            }
        }
        .listStyle(.plain)
    }
}

#Preview {
    DailyWorkLogListView(selection: .constant(nil))
        .modelContainer(for: DailyWorkLog.self, inMemory: true)
}
