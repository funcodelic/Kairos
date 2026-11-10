//
//  ProductivityChartsView.swift
//  Kairos
//
//  Created by Troy Mulder on 7/3/26.
//

import SwiftUI
import SwiftData

struct ProductivityView: View {
    // The window of time the user is viewing productivity for. Its rawValue is the
    // label shown in the selection bar.
    enum TimeRange: String, CaseIterable, Identifiable {
        case daily = "Daily"
        case weekly = "Weekly"
        case monthly = "Monthly"

        var id: Self { self }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var selectedRange: TimeRange = .daily

    // The day the user is looking at. Day, week and month all follow it: the day
    // itself, the week that contains it, and the 4-week window ending with that week.
    @State private var selectedDate: Date = .now
    @State private var showingDatePicker = false

    // Only used to find the earliest and latest recorded work, so the arrows know
    // when there's nothing further to go to.
    @Query private var pomodoros: [Pomodoro]

    // Sunday-anchored, matching the week and month charts.
    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 1 // Sunday
        return calendar
    }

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
            case .daily: DailyProductivity(date: selectedDate)
            case .weekly: WeeklyProductivity(date: selectedDate)
            case .monthly: MonthlyProductivity(date: selectedDate)
            }

            Spacer()

            VStack(spacing: 12) {
                Text(rangeTitle)
                    .font(.title2)
                dateBar
            }

            Spacer()

            // Selection bar: Daily / Weekly / Monthly.
            Picker("Time Range", selection: $selectedRange) {
                ForEach(TimeRange.allCases) { range in
                    Text(range.rawValue).tag(range)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: controlWidth)
            .padding()
        }
        .frame(minWidth: 800, minHeight: 700)
    }

    // MARK: - Date bar

    // The date bar and the range picker share this width, so they line up and the
    // bar never resizes as the date text changes.
    private let controlWidth: CGFloat = 380

    // [<] [ calendar  Tue, Sep 1, 2026 ] [>]
    // The chevrons are fixed-size; the date button takes all the width left over,
    // so nothing moves when the date string gets wider or narrower.
    private var dateBar: some View {
        HStack(spacing: 8) {
            stepButton("chevron.left", enabled: hasWork(before: true)) { step(-1) }

            // The whole pill opens the picker, not just the calendar icon.
            Button { showingDatePicker = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "calendar")
                    Text(selectedDate.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year()))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(RoundedRectangle(cornerRadius: 8))
            }
            .popover(isPresented: $showingDatePicker) {
                DatePicker("Date", selection: $selectedDate, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .padding()
            }

            stepButton("chevron.right", enabled: canGoForward) { step(1) }
        }
        .buttonStyle(.plain)
        .font(.title2)
        .frame(width: controlWidth)
        // Picking a date in the popover is the whole interaction, so close it.
        .onChange(of: selectedDate) { showingDatePicker = false }
    }

    // A filled, fixed-size button. The background is part of the hit area
    // (contentShape), so a click anywhere on the pill registers, and it dims when
    // disabled.
    private func stepButton(_ systemImage: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .frame(width: 44, height: 36)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .disabled(!enabled)
    }

    // The full span on screen, spelled out: one date for Daily, "first – last" for
    // Weekly and Monthly. The year is shown once unless the span crosses New Year's.
    private var rangeTitle: String {
        let full = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day().year()
        guard let interval = visibleInterval else { return "" }
        if selectedRange == .daily { return interval.start.formatted(full) }

        // The interval's end is the next midnight, so the last day shown is a day earlier.
        let last = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
        let sameYear = calendar.component(.year, from: interval.start) == calendar.component(.year, from: last)
        let first = sameYear
            ? interval.start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
            : interval.start.formatted(full)
        return "\(first) – \(last.formatted(full))"
    }

    // The span the selected range currently covers, for deciding what lies beyond it.
    private var visibleInterval: DateInterval? {
        switch selectedRange {
        case .daily:
            return calendar.dateInterval(of: .day, for: selectedDate)
        case .weekly:
            return calendar.dateInterval(of: .weekOfYear, for: selectedDate)
        case .monthly:
            // The month chart is the selected week and the 3 weeks before it.
            guard let week = calendar.dateInterval(of: .weekOfYear, for: selectedDate),
                  let start = calendar.date(byAdding: .weekOfYear, value: -(MonthlyProductivity.weekCount - 1), to: week.start)
            else { return nil }
            return DateInterval(start: start, end: week.end)
        }
    }

    // Forward is open until you reach the present: you can always walk back up to
    // today, even through days with no work. Past that, only if work was recorded
    // later still.
    private var canGoForward: Bool {
        guard let interval = visibleInterval else { return false }
        return interval.end <= .now || hasWork(before: false)
    }

    // Is there any completed work earlier than (or later than) what's on screen?
    private func hasWork(before: Bool) -> Bool {
        guard let interval = visibleInterval else { return false }
        return pomodoros.contains { pomodoro in
            guard pomodoro.isComplete, let startedAt = pomodoro.startedAt else { return false }
            return before ? startedAt < interval.start : startedAt >= interval.end
        }
    }

    // One step moves a day or a week. The monthly view is a rolling 4-week window,
    // so a step slides it a single week: three weeks stay on screen, shift over,
    // and one new week enters at the edge.
    private func step(_ direction: Int) {
        let (component, value): (Calendar.Component, Int) = switch selectedRange {
        case .daily: (.day, 1)
        case .weekly: (.weekOfYear, 1)
        case .monthly: (.weekOfYear, 1)
        }
        selectedDate = calendar.date(byAdding: component, value: direction * value, to: selectedDate) ?? selectedDate
    }
}

#Preview {
    ProductivityView()
        .modelContainer(for: Pomodoro.self, inMemory: true)
}
