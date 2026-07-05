//
//  ProductivityChartsView.swift
//  Kairos
//
//  Created by Troy Mulder on 7/3/26.
//

import SwiftUI

struct ProductivityView: View {
    // The window of time the user is viewing productivity for. Its rawValue is the
    // label shown in the selection bar.
    enum TimeRange: String, CaseIterable, Identifiable {
        case today = "Today"
        case thisWeek = "This Week"
        case thisMonth = "This Month"

        var id: Self { self }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var selectedRange: TimeRange = .today

    var body: some View {
        VStack(spacing: 0) {
            // Done dismisses the sheet and returns to the main window.
            HStack {
                Spacer()
                Button("Done") { dismiss() }
            }
            .padding()

            Spacer()

            // The productivity view for the selected time range.
            switch selectedRange {
            case .today: DailyProductivity()
            case .thisWeek: WeeklyProductivity()
            case .thisMonth: MonthlyProductivity()
            }

            Spacer()

            // Selection bar: Today / This Week / This Month.
            Picker("Time Range", selection: $selectedRange) {
                ForEach(TimeRange.allCases) { range in
                    Text(range.rawValue).tag(range)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .padding()
        }
        .frame(minWidth: 800, minHeight: 700)
    }
}

#Preview {
    ProductivityView()
}
