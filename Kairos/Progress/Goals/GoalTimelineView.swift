//
//  GoalTimelineView.swift
//  Kairos
//
//  Created by Troy Mulder on 9/9/26.
//

import SwiftUI
import SwiftData

struct GoalTimelineView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var goal: Goal
    // Drives the due-date picker popover, opened by the calendar button at the top.
    @State private var showingDuePicker = false

    // The plot's vertical axis is the time of day: 8am sits on the baseline and
    // midnight (24:00) on the top edge, so a diamond's height is the exact time
    // its date was stamped. Times before 8am fall below the plot and are clipped.
    private let firstHour = 8.0
    private let lastHour = 24.0
    private let diamondSize: CGFloat = 8
    private let fettinaDashThickness: CGFloat = 2
    // Task circles are a step smaller than the other markers.
    private let circleSize: CGFloat = 6
    private let plotColor = Color.black
    // Completed task circles. A tomato red (#FF6347) rather than the system red,
    // which reads harsh against the black plot.
    private let taskColor = Color(red: 255 / 255, green: 99 / 255, blue: 71 / 255)
    // Breathing room between the chart (plot, date strip, time gutter) and the
    // sheet's edges. Wider on the sides: marker labels run past the plot's edges,
    // so a due date late in the timeline needs room for the goal's title to the
    // right of the time gutter.
    private let chartMargin: CGFloat = 32
    private let chartHorizontalMargin: CGFloat = 80
    // The strip under the plot holding each Sunday's date, and its gap to the plot.
    private let dateAxisHeight: CGFloat = 16
    private let dateAxisSpacing: CGFloat = 6
    // The gutter right of the plot holding the hour labels, and its gap to the plot.
    private let timeAxisWidth: CGFloat = 40
    private let timeAxisSpacing: CGFloat = 8
    // Gap between the chart title and the plot below it.
    private let chartTitleSpacing: CGFloat = 12
    // Gridlines, dashed hour lines, and the time labels all share this fixed gray,
    // so they look the same on the black plot in light and dark mode.
    private let gridlineColor = Color(white: 0.55)
    // Hours labeled in the right gutter, top to bottom: 12am, 8pm, 4pm, 12pm, 8am.
    private let labeledHours: [Double] = [24, 20, 16, 12, 8]
    // Hours that get a dashed line across the plot — the labeled hours between the
    // 8am baseline and midnight top edge, which the border already draws.
    private let dashedHours: [Double] = [12, 16, 20]
    // How far into its day a marker sits, as a fraction of one day's width: 0
    // would put it on the day's gridline (a Sunday's, on the first day of each
    // week), 1 on the next day's. Halfway centers it in its day column, which is
    // as far as it can go while still reading as that day and not the next.
    private let markerOffsetInDay: CGFloat = 0.5

    // The due date beside the "due:" label: "-" until one is set, then e.g.
    // "Fri, Jan 1, 2027".
    private var dueDateLabel: String {
        guard let dueDate = goal.dueDate else { return "-" }
        return dueDate.formatted(
            .dateTime.weekday(.abbreviated).month(.abbreviated).day().year()
        )
    }

    // Bridges the optional dueDate to the non-optional Binding DatePicker needs.
    // Opening the picker with no due date set shows today; nothing is written to
    // the goal until the user actually clicks a day.
    private var dueDateBinding: Binding<Date> {
        Binding(
            get: { goal.dueDate ?? .now },
            set: { goal.dueDate = $0 }
        )
    }

    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 1   // Sunday
        return calendar
    }

    // MARK: - Timeline bounds

    var startSunday: Date {
        // Once the goal is started, the weeks between creation and start are dead
        // space, so the timeline begins at the start date. Before that it begins
        // at creation, so an unstarted goal still shows how long it has waited.
        let earliestDate = goal.startDate ?? goal.creationDate

        return calendar.dateInterval(
            of: .weekOfYear,
            for: earliestDate
        )!.start
    }

    var endSunday: Date {
        // Deliberately bounded by the goal's own due or completion date, not by
        // its milestones, steps, or tasks: work logged past the due date clips
        // off the right edge, which is the nudge to go update the due date.
        // With neither set, the timeline runs one week past the goal's start.
        let finalDate = [
            goal.dueDate,
            goal.completionDate
        ]
        .compactMap { $0 }
        .max() ?? goal.startDate ?? goal.creationDate

        let containingSunday = calendar.dateInterval(
            of: .weekOfYear,
            for: finalDate
        )!.start

        // The chart runs through this Sunday inclusive, so the final week always
        // contains the due/completion date. A due date that falls on a Sunday
        // pushes the end out one more week so that Sunday's whole week is shown.
        return calendar.date(
            byAdding: .weekOfYear,
            value: 1,
            to: containingSunday
        )!
    }

    // Every Sunday from startSunday through endSunday, one gridline each. The
    // first and last land on the plot's left and right borders.
    private var sundays: [Date] {
        var sundays: [Date] = []
        var sunday = startSunday
        while sunday <= endSunday {
            sundays.append(sunday)
            sunday = calendar.date(byAdding: .weekOfYear, value: 1, to: sunday)!
        }
        return sundays
    }

    // MARK: - Diamonds

    // One diamond per date the goal has: creation (always), then start, due, and
    // completion when set.
    private struct Diamond: Identifiable {
        let id: String
        let date: Date
        let color: Color
        // Text drawn just right of the diamond, if any.
        var label: String? = nil
    }

    private var diamonds: [Diamond] {
        var diamonds: [Diamond] = []
        // The start diamond, at the left of the chart, tells the goal's state:
        // white "Begin" while idle (on the creation date), green "Started" once
        // started (on the start date; the wait before starting drops off the plot),
        // purple "Completed" once the goal is complete. Its text is always white.
        let startColor: Color = goal.isComplete ? .purple : goal.startDate != nil ? .green : .white
        let startLabel = goal.isComplete ? "Completed" : goal.startDate != nil ? "Started" : "Begin"
        if let startDate = goal.startDate {
            diamonds.append(Diamond(id: "Started", date: startDate, color: startColor, label: startLabel))
        } else {
            diamonds.append(Diamond(id: "Created", date: goal.creationDate, color: startColor, label: startLabel))
        }
        if let dueDate = goal.dueDate {
            // The due diamond names the goal. A due date late in the week puts
            // the label near the right edge, where the plot clips it — accepted.
            diamonds.append(Diamond(id: "Due", date: dueDate, color: .white, label: goal.title))
        }
        if let completionDate = goal.completionDate {
            // The completion diamond restates the goal's title too, so the
            // achievement reads as the goal's without looking back to the plan.
            diamonds.append(Diamond(id: "Completed", date: completionDate, color: .purple, label: goal.title))
        }
        return diamonds
    }

    // MARK: - Milestone squares

    // Two mutually exclusive lists keyed on isComplete. A completed milestone
    // shows a blue square at its completion date; one still open shows a gray
    // square at its due date, if it has one — the plan laid out ahead. A
    // completed milestone's due date is never drawn.
    private var completedMilestones: [Milestone] {
        goal.milestones.filter { $0.isComplete && $0.completionDate != nil }
    }

    private var plannedMilestones: [Milestone] {
        goal.milestones.filter { !$0.isComplete && $0.dueDate != nil }
    }

    // MARK: - Step triangles

    // Steps across every milestone that have been completed, each drawn as an
    // orange triangle at its completion date. No label — there are too many
    // steps for the plot to stay readable with one.
    private var completedSteps: [Step] {
        goal.milestones
            .flatMap(\.steps)
            .filter { $0.completionDate != nil }
    }

    // MARK: - Task circles

    // Tasks across every step of every milestone that have been completed, each
    // drawn as a tomato-red circle at its completion date. No label, like the steps.
    private var completedTasks: [TaskItem] {
        goal.milestones
            .flatMap(\.steps)
            .flatMap(\.tasks)
            .filter { $0.completionDate != nil }
    }

    // MARK: - Fettina dashes

    // Every slice of work done on any task of this goal, each drawn as a short
    // blue dash at the moment it started: "I worked here". How long the slice ran
    // isn't shown. A slice that counted no time isn't work, unless it is the one
    // still running. Slices outside the plot's weeks are left out, since nothing
    // clips the plot's sides.
    private var workedFettinas: [Fettina] {
        goal.milestones
            .flatMap(\.steps)
            .flatMap(\.tasks)
            .flatMap(\.fettinas)
            .filter { ($0.secondsWorked > 0 || $0.endTime == nil)
                && $0.startTime >= startSunday && $0.startTime < endSunday }
    }

    // MARK: - Days

    // Number of days the plot spans, startSunday through endSunday. Counted in
    // calendar days so a daylight-saving change doesn't skew the grid.
    private var dayCount: Int {
        calendar.dateComponents([.day], from: startSunday, to: endSunday).day!
    }

    // Which day of the plot a date falls on: 0 for startSunday, dayCount for
    // endSunday. Uses the day, not the exact moment — the time of day is the
    // vertical axis.
    private func dayIndex(of date: Date) -> Int {
        calendar.dateComponents(
            [.day],
            from: startSunday,
            to: calendar.startOfDay(for: date)
        ).day!
    }

    // Vertical position of an hour of the day, 0 at the 8am baseline and 1 at
    // midnight (24).
    private func hourFraction(_ hour: Double) -> CGFloat {
        CGFloat((hour - firstHour) / (lastHour - firstHour))
    }

    // Vertical position of a date's exact time of day. Times before 8am go
    // negative and get clipped off the bottom.
    private func yFraction(for date: Date) -> CGFloat {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        let hours = Double(parts.hour ?? 0)
            + Double(parts.minute ?? 0) / 60
            + Double(parts.second ?? 0) / 3600
        return hourFraction(hours)
    }

    // "8am", "12pm", "4pm", "8pm", "12am" — 24 wraps to midnight.
    private func hourLabel(_ hour: Double) -> String {
        let hour24 = Int(hour) % 24
        let period = hour24 < 12 ? "am" : "pm"
        let hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12
        return "\(hour12)\(period)"
    }

    // "9/6" — month and day only.
    private func dateLabel(_ date: Date) -> String {
        date.formatted(.dateTime.month(.defaultDigits).day())
    }

    // MARK: - Geometry

    // The plot's full width spans startSunday to endSunday, one equal column
    // per day.
    private func widthPerDay(in size: CGSize) -> CGFloat {
        size.width / CGFloat(dayCount)
    }

    // The left edge of a date's day column: where its gridline goes.
    private func xPoint(for date: Date, in size: CGSize) -> CGFloat {
        widthPerDay(in: size) * CGFloat(dayIndex(of: date))
    }

    // Where a marker for a date sits horizontally: markerOffsetInDay into its
    // day column, off the gridline.
    private func markerX(for date: Date, in size: CGSize) -> CGFloat {
        widthPerDay(in: size) * (CGFloat(dayIndex(of: date)) + markerOffsetInDay)
    }

    // The plot's full height spans 8am (bottom) to midnight (top). fraction is
    // 0 at 8am and 1 at midnight, as hourFraction/yFraction return.
    private func yPoint(fraction: CGFloat, in size: CGSize) -> CGFloat {
        size.height * (1 - fraction)
    }

    // Where a marker for the given date sits: its day across, its time of day up.
    private func point(for date: Date, in size: CGSize) -> CGPoint {
        CGPoint(
            x: markerX(for: date, in: size),
            y: yPoint(fraction: yFraction(for: date), in: size)
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                // Due date readout, with the picker button beside it: a gray
                // "due:" label, then the date. Fixed gray and white, not .secondary
                // and .primary, so they read on the black sheet in light mode too.
                Text("due:")
                    .foregroundStyle(.gray)
                Text(dueDateLabel)
                    .foregroundStyle(.white)

                // Opens a month calendar to pick the goal's due date. Always purple:
                // it's the one control here, so it doesn't use the on/off tinting
                // the chart and timeline buttons in the main window do.
                Button {
                    showingDuePicker = true
                } label: {
                    Image(systemName: "calendar")
                        .font(.title3)
                        .foregroundStyle(.purple)
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showingDuePicker) {
                    DatePicker(
                        "Due date",
                        selection: dueDateBinding,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .padding()
                }

                Spacer()

                // Done dismisses the sheet and returns to the main window.
                Button("Done") { dismiss() }
            }
            .padding()

            // The scatter plot fills whatever height the sheet has left below the
            // top bar, with the Sunday dates in a strip beneath it and the
            // time-of-day axis in a gutter on its right. The gutter's bottom
            // padding matches the strip so its labels line up with the plot alone.
            VStack(spacing: chartTitleSpacing) {
                // The chart's title, in the same bold title font as the
                // effort charts' headings. Inset on the right by the time
                // gutter and its gap so it centers over the plot, not the row.
                Text("Goal: \(goal.title)")
                    .font(.title).bold()
                    .foregroundStyle(.purple)
                    .frame(maxWidth: .infinity)
                    .padding(.trailing, timeAxisWidth + timeAxisSpacing)

                HStack(alignment: .top, spacing: timeAxisSpacing) {
                    VStack(spacing: dateAxisSpacing) {
                        plot
                        dateAxis
                    }
                    timeAxis
                        .padding(.bottom, dateAxisHeight + dateAxisSpacing)
                }
            }
            // The top bar's own bottom padding makes up the rest of the top margin.
            .padding(.horizontal, chartHorizontalMargin)
            .padding(.bottom, chartMargin)
            .padding(.top, chartMargin / 2)
        }
        // Wider and a little taller than EffortView's sheet: sixteen-plus
        // weeks of columns need the width, and the labels need the side margins.
        .frame(minWidth: 1060, minHeight: 720)
        // The whole sheet is black, not just the plot, so the chart's axes and
        // margins sit on the same ground as the plot itself.
        .background(Color.black)
    }

    // MARK: - Plot

    // Black plot spanning every week from startSunday through endSunday, with a
    // gridline at the start of each Sunday and one marker per dated event.
    private var plot: some View {
        GeometryReader { geo in
            // Dashed line across the plot at 12pm, 4pm, and 8pm.
            Path { path in
                for hour in dashedHours {
                    let y = yPoint(fraction: hourFraction(hour), in: geo.size)
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: geo.size.width, y: y))
                }
            }
            .stroke(gridlineColor, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))

            // Gridline at the start of every Sunday.
            Path { path in
                for sunday in sundays {
                    let x = xPoint(for: sunday, in: geo.size)
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: geo.size.height))
                }
            }
            .stroke(gridlineColor, lineWidth: 1)

            // A blue dash per slice of work, as wide as the other markers and
            // at the time of day the slice started. Drawn first, under everything:
            // effort is the ground the progress markers stand on.
            ForEach(workedFettinas) { fettina in
                Rectangle()
                    .fill(.blue)
                    .frame(width: diamondSize, height: fettinaDashThickness)
                    .position(point(for: fettina.startTime, in: geo.size))
            }

            // A tomato-red circle per completed task, placed like the diamonds.
            // Drawn first: tasks are the finest grain, so every coarser marker
            // sits on top.
            ForEach(completedTasks) { task in
                if let completionDate = task.completionDate {
                    circleMarker(taskColor)
                        .position(point(for: completionDate, in: geo.size))
                }
            }

            // An orange triangle per completed step, placed like the diamonds.
            // Drawn under the milestone and goal markers.
            ForEach(completedSteps) { step in
                if let completionDate = step.completionDate {
                    triangleMarker(.orange)
                        .position(point(for: completionDate, in: geo.size))
                }
            }

            // A gray square per open milestone at its due date, drawn under the
            // blue ones so a milestone finished on its due day shows blue.
            ForEach(plannedMilestones) { milestone in
                if let dueDate = milestone.dueDate {
                    milestoneSquare(milestone, at: dueDate, color: .gray, in: geo.size)
                }
            }

            // A blue square per completed milestone at its completion date. Drawn
            // before the diamonds so a milestone finished moments before the goal
            // doesn't cover the purple completion diamond.
            ForEach(completedMilestones) { milestone in
                if let completionDate = milestone.completionDate {
                    milestoneSquare(milestone, at: completionDate, color: .blue, in: geo.size)
                }
            }

            // One diamond per date, on its day horizontally and at its time of
            // day vertically.
            ForEach(diamonds) { diamond in
                diamondMarker(diamond.color)
                    .overlay(alignment: .leading) {
                        if let label = diamond.label {
                            // A step larger than the milestone labels. The turned
                            // square's corner pokes past its frame, so start a
                            // little further out to keep the same visual gap.
                            markerLabel(label, font: .callout, after: diamondSize + 2)
                        }
                    }
                    .position(point(for: diamond.date, in: geo.size))
            }

            // Thin blue line at the start of today, so the chart shows where
            // "now" is. Drawn last so it sits over every marker and label. Only
            // shown while today is on the chart: a completed or overdue goal's
            // timeline ends before today, and the line would draw off the edge.
            if Date.now >= startSunday && Date.now < endSunday {
                Path { path in
                    let x = xPoint(for: .now, in: geo.size)
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: geo.size.height))
                }
                .stroke(.blue, lineWidth: 1)

                // The "now" triangle: a right-pointing arrow in the line's blue, its
                // tip touching the today line from the left (the past side) at the
                // current time of day. Drawn after the
                // line, so it too sits over everything earlier on the chart. Before
                // 8am it falls below the plot and is clipped like any other marker.
                triangleMarker(.blue)
                    .rotationEffect(.degrees(90))
                    .position(
                        x: xPoint(for: .now, in: geo.size) - diamondSize / 2,
                        y: yPoint(fraction: yFraction(for: .now), in: geo.size)
                    )
            }
        }
        .background(plotColor)
        // Anything outside the 8am–midnight range is clipped top and bottom, but
        // nothing is clipped on the sides: a marker label near the right edge
        // runs past the border rather than getting cut off.
        .clipShape(VerticalClip())
        .border(.secondary, width: 0.5)
    }

    // A square turned 45°.
    private func diamondMarker(_ color: Color) -> some View {
        Rectangle()
            .fill(color)
            .frame(width: diamondSize, height: diamondSize)
            .rotationEffect(.degrees(45))
    }

    // The same square as the diamond, just not turned.
    private func squareMarker(_ color: Color) -> some View {
        Rectangle()
            .fill(color)
            .frame(width: diamondSize, height: diamondSize)
    }

    // An upward-pointing triangle in the same 8-point frame as the other markers.
    private func triangleMarker(_ color: Color) -> some View {
        Triangle()
            .fill(color)
            .frame(width: diamondSize, height: diamondSize)
    }

    // A milestone's square with its title beside it, placed like the diamonds.
    private func milestoneSquare(
        _ milestone: Milestone, at date: Date, color: Color, in size: CGSize
    ) -> some View {
        squareMarker(color)
            .overlay(alignment: .leading) {
                markerLabel(milestone.title, font: .caption, after: diamondSize)
            }
            .position(point(for: date, in: size))
    }

    // A circle in its own smaller frame.
    private func circleMarker(_ color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: circleSize, height: circleSize)
    }

    // White text just right of a marker, centered on it vertically. fixedSize
    // lets the text take its natural width instead of the marker's few points.
    private func markerLabel(_ text: String, font: Font, after markerWidth: CGFloat) -> some View {
        Text(text)
            .font(font)
            .foregroundStyle(.white)
            .fixedSize()
            .offset(x: markerWidth + 4)
    }

    // Right gutter: 12am / 8pm / 4pm / 12pm / 8am, each label's center on its
    // hour's height so it lines up with the dashed line (or border) it names.
    // Positioned rather than stacked so the end labels sit on the plot's edges
    // instead of drifting half a line-height inward. (Mirrors verticalAxis in
    // the effort charts.)
    private var timeAxis: some View {
        GeometryReader { geo in
            ForEach(labeledHours, id: \.self) { hour in
                Text(hourLabel(hour))
                    .frame(width: geo.size.width, alignment: .leading)
                    .position(
                        x: geo.size.width / 2,
                        y: yPoint(fraction: hourFraction(hour), in: geo.size)
                    )
            }
        }
        .font(.callout)
        .foregroundStyle(gridlineColor)
        .frame(width: timeAxisWidth)
    }

    // Strip under the plot: each Sunday's month/day centered on its gridline.
    // Shares the plot's width, so the same inset x math lines them up.
    private var dateAxis: some View {
        GeometryReader { geo in
            ForEach(sundays, id: \.self) { sunday in
                Text(dateLabel(sunday))
                    .fixedSize()
                    .position(
                        x: xPoint(for: sunday, in: geo.size),
                        y: geo.size.height / 2
                    )
            }
        }
        .font(.callout)
        .foregroundStyle(gridlineColor)
        .frame(height: dateAxisHeight)
    }
}

// The frame's full height, extended far past its left and right edges: as a
// clip shape it trims the top and bottom only.
private struct VerticalClip: Shape {
    func path(in rect: CGRect) -> Path {
        Path(CGRect(
            x: rect.minX - 10_000,
            y: rect.minY,
            width: rect.width + 20_000,
            height: rect.height
        ))
    }
}

// An upward-pointing triangle filling its frame: apex at the top center, base
// along the bottom edge.
private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

#Preview {

    let calendar = Calendar.current

    // Created a couple of weeks before starting, at a fixed morning time, so the
    // preview shows the empty wait and puts the white diamond inside the plot's
    // 8am–midnight range.
    let creationDate = calendar.date(
        from: DateComponents(
            year: 2026,
            month: 8,
            day: 24,
            hour: 9,
            minute: 15
        )
    )!

    let startDate = calendar.date(
        from: DateComponents(
            year: 2026,
            month: 9,
            day: 11,
            hour: 10,
            minute: 30
        )
    )!

    // A 5pm time so the due diamond lands inside the plot's 8am–midnight range.
    let dueDate = calendar.date(
        from: DateComponents(
            year: 2027,
            month: 1,
            day: 1,
            hour: 17
        )
    )!

    let goal = Goal(
        title: "Complete Merlin Diet",
        creationDate: creationDate,
        dueDate: dueDate,
        startDate: startDate,
        isComplete: false,
        status: .inProgress
    )

    GoalTimelineView(goal: goal)
        .modelContainer(for: Goal.self, inMemory: true)
    
        //.modelContainer(for: [Goal.self, Milestone.self], inMemory: true)
}
