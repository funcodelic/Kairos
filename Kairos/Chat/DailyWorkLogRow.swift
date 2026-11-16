//
//  DailyWorkLogRow.swift
//  Kairos
//
//  One day in the work log list. It draws its own selection highlight instead of
//  using the List's, because the List's follows keyboard focus (blue, then gray once
//  the conversation takes focus). This one stays blue for as long as the day is open.
//

import SwiftUI

struct DailyWorkLogRow: View {
    let log: DailyWorkLog
    let isSelected: Bool

    var body: some View {
        Text(log.title)
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? Color.chatBlue : Color.clear)
            )
            // Makes the whole row tappable, not just the text.
            .contentShape(Rectangle())
    }
}
