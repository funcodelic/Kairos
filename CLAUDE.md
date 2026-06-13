# Kairos — Progress Module Directive

## Product context

Kairos is a macOS app (my daily driver is a 2020 13″ M1 MacBook Pro) for setting and achieving goals. Tracking progress and productivity is meant to give a felt sense of forward motion — hence the name. I'm currently working on setting TaskItem.isComplete with a toggle and showing its status next to it in TaskPomodoroView, in place of the "Complete Task" button.

## Stack

Swift, SwiftUI for UI, SwiftData for the model layer (object graph + persistence). macOS target only — do not add iOS-conditional code or assume UIKit.

## Data model (settled — do not redesign)

Four-tier hierarchy, single rooted tree, strict containment:

`Goal → Milestone → Step → TaskItem`

Right now we are working on TaskItem, and nothing further, to set it to complete.


Build incrementally. Don't scaffold ahead of what's asked — implement the current step, let me verify it builds and runs, then move on. When a decision is genuinely ambiguous, ask rather than guess. Prefer the simplest thing that works over clever abstractions.


## Current Sprint:
# Goal: Replace "Complete Task" button with toggle & status
- Let the user toggle the taskItem's isComplete with a toggle that is always enabled
- Show the user the completion status of the task item.

# Scope
Only edit TaskPomodoroView for this task.

# Design
Add the toggle and the status string in an HStack replacing the "Complete Task" button.
Add a single status of Text(taskItem.isComplete ? "Status: In Progress" : "Status: Complete") for the status

Or use a calculated variable.
var statusString = {
if isComplete { return "In Progress"} else { return "Complete" } // Single line
}
But i think we can get away with a simple Ternary in the status Text() itself.

# Done
Done Criteria:
We replaced the "Complete Task" button in TaskPomodoroView with a Toggle and Text.
Use an HStack with left alignment for the text and a spacing of 8.
The Toggle sets the task item's isComplete boolean flag to true, or false if already checked. it is always exposed, not tied to the state of the pomodoro timer in any way.
The Text to the right of the toggle is Text("Status: \(taskItem.statusString)")





    

