//
//  ToDoListSectionHeader.swift
//  Kairos
//

import SwiftUI

// The times in the total line, the section headers and the rows share one right
// edge: the header's inner padding, which the others match.
enum ToDoListLayout {
    static let trailingInset: CGFloat = 8
}

// A goal's section header in the to-do list, filled with the color its position
// in the list gives it (purple, blue, green, then dark gray).
struct ToDoListSectionHeader: View {
    let section: ToDoListGoal
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Text(section.goalTitle)
                .font(.headline)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            // Time worked across the section's items. Absent until one is started.
            if section.secondsWorked > 0 {
                Text(WorkedTime.full(section.secondsWorked))
                    .font(.callout)
                    .monospacedDigit()
                    .fixedSize()
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, ToDoListLayout.trailingInset)
            .padding(.vertical, 4)
            .background(color, in: RoundedRectangle(cornerRadius: 6))
    }
}
