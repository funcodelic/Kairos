//
//  CompleteButton.swift
//  Kairos
//
//  The bordered "Complete" button a Step, Milestone or Goal shows once everything
//  under it is done. It arrives in its level's color, then prompts the user: it
//  turns white, back to its color, and settles on white, text and border together,
//  0.7 seconds each way, so it stands out from the row's color motif.
//
//  The prompt plays from the start each time the button comes on screen. A button
//  can become completable while its screen is covered (the last task is checked
//  two screens down the stack), so appearing isn't enough: the hosting screen says
//  when it is the top of the navigation stack through `isScreenOnTop`, and the
//  prompt waits for that.
//
//  The button stays in its row once the thing is complete, so the change is one
//  view changing color in place: it fades from white to the row's secondary gray
//  and loses its border, becoming the plain completed text (or fading away
//  altogether, where the host has no completed text to show).
//

import SwiftUI

extension EnvironmentValues {
    // Whether the screen this view belongs to is the top of the navigation stack,
    // not covered by a pushed screen. GoalDetailView and MilestoneDetailView set
    // it from the navigation path.
    @Entry var isScreenOnTop = true
}

struct CompleteButton: View {
    let title: String
    // The level's color code: orange for a step, blue for a milestone, purple for a goal.
    let color: Color
    // Completed: plain secondary text in the same spot, no border, not tappable.
    var isComplete = false
    // For hosts with no completed text to show: fade out entirely once complete.
    var fadesAwayWhenComplete = false
    let action: () -> Void

    @Environment(\.isScreenOnTop) private var isScreenOnTop

    // The color on show now; nil is the level's own color.
    @State private var promptColor: Color?

    // How long each change of color takes.
    private let stepSeconds = 0.7
    // Lets the pop back to this screen finish, so the prompt is seen from its start.
    private let settleSeconds = 0.4

    private var tint: Color { isComplete ? .secondary : promptColor ?? color }

    var body: some View {
        Button(title, action: action)
        .buttonStyle(.plain)
        .foregroundStyle(tint)
        // The side padding stays when complete so the text doesn't move; the
        // vertical padding goes, returning the row to its usual height.
        .padding(.horizontal, 12)
        .padding(.vertical, isComplete ? 0 : 6)
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(tint, lineWidth: 1)
                .opacity(isComplete ? 0 : 1)
        }
        .opacity(isComplete && fadesAwayWhenComplete ? 0 : 1)
        .allowsHitTesting(!isComplete)
        // Completing fades the button to its completed look at the prompt's pace.
        .animation(.easeInOut(duration: stepSeconds), value: isComplete)
        // Runs when the button appears, whenever its screen comes to the top or is
        // covered, and on completion; a run still in flight is cancelled first.
        .task(id: [isScreenOnTop, isComplete]) { await prompt() }
    }

    // White, back to the level's color, then white to stay. Starts over from the
    // level's color each time, and does nothing while the screen is covered or
    // once the thing is complete.
    private func prompt() async {
        promptColor = nil
        guard isScreenOnTop, !isComplete else { return }
        do {
            try await Task.sleep(for: .seconds(settleSeconds))
            for next in [Color.white, nil, Color.white] {
                withAnimation(.easeInOut(duration: stepSeconds)) { promptColor = next }
                try await Task.sleep(for: .seconds(stepSeconds))
            }
        } catch {
            // Cancelled: the screen was covered or the button went away.
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        CompleteButton(title: "Complete", color: .orange) {}
        CompleteButton(title: "Complete", color: .blue) {}
        CompleteButton(title: "Accomplish", color: .purple) {}
    }
    .font(.title2)
    .padding(40)
}
