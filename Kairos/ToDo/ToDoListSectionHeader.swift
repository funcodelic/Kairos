//
//  ToDoListSectionHeader.swift
//  Kairos
//

import SwiftUI

// A goal's section header in the to-do list, filled with the color its position
// in the list gives it (purple, blue, green, then dark gray).
struct ToDoListSectionHeader: View {
    let section: ToDoListGoal
    let color: Color

    var body: some View {
        Text(section.goalTitle)
            .font(.headline)
            .foregroundStyle(.white)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color, in: RoundedRectangle(cornerRadius: 6))
    }
}
