# Kairos — Progress Module Directive

## Product context

Kairos is a macOS app (my daily driver is a 2020 13″ M1 MacBook Pro) for setting and achieving goals. Tracking progress and productivity is meant to give a felt sense of forward motion — hence the name. I'm currently building only the **Progress** module; the Pomodoro/productivity side exists in the codebase but is out of scope for now.

## Stack

Swift, SwiftUI for UI, SwiftData for the model layer (object graph + persistence). macOS target only — do not add iOS-conditional code or assume UIKit.

## Data model (settled — do not redesign)

Four-tier hierarchy, single rooted tree, strict containment:

`Goal → Milestone → Step → TaskItem`

- **Goal** and **Milestone**: `title` (String), `detail` (String), `creationDate`, `dueDate?`, `isComplete`, `completionDate?`.
- **Step** and **TaskItem**: `detail` only (no title), `creationDate`, `completionDate?`.
- Relationships use `@Relationship(deleteRule: .cascade, inverse:)` on the parent's collection; the child holds an optional back-pointer to its parent. Cascade chains down the whole tree.
- The leaf (`TaskItem`) is named `TaskItem`, **not** `Task`, to avoid shadowing Swift Concurrency's `Task`. Do not rename it.
- There is no `threads` field and no sideways tagging layer — the tree is the only organizing dimension. Don't reintroduce one.

## Validation constraints

- `title`: hard limit 40 characters — stop accepting input at the limit, no typing past it. No counter or warning needed.
- `detail`: hard limit 100 characters, same hard-stop behavior.

## UI layout — left pane (sidebar)

`NavigationSplitView`. Left pane is the goals list, built with `List` + `Section`:

- `GoalHeader` view starts as a simple row, then evolves into the **section header**.
- `MilestoneRow` views render as the section's rows, beneath their Goal's header.
- So: each Goal is a Section, its header is `GoalHeader`, its Milestones are the rows.
- Tapping a `MilestoneRow` does **nothing** for now — no selection, no navigation. Just displays.

## UI layout — right pane (detail)

`GoalDetailView`, driven by the selected Goal. For now it only shows the goal's `creationDate`. Later it will own Milestone management — adding Milestones to the Goal here, with richer rows showing Milestone details and drag-to-reorder. Later still it hosts Steps and TaskItems as stacked `Section`s showing the 100-char `detail` strings (this is why Step/TaskItem have no title — the main pane has the horizontal room).

## Creating Goals

The plus button in the toolbar already adds a Goal. On creation, assign `"New Goal"` to the title immediately (no blank-title rows). The user renames it afterward.

## Working style

Build incrementally. Don't scaffold ahead of what's asked — implement the current step, let me verify it builds and runs, then move on. When a decision is genuinely ambiguous, ask rather than guess. Prefer the simplest thing that works over clever abstractions.


## Current Sprint:
# Goal: Flesh out TaskItemDetail
- Give the user a way to complete the current TaskItem being worked on in TaskItemDetailView
- Reflect the task item is complete with "Complete" to the right of its detail in TaskItemRow

# Design

# TaskItem
We need to add an isComplete to the model.

# TaskItemRow
We need to put the task item status in a separate task, say "Complete" to the right of the task item detail text/textfield, only when it is complete, for now.

# TaskItemDetailView
- Show a "Complete Task" button below the TaskItem detail text in TaskItemDetailView.
    - Only show it when the button says "resume", not when it says pause, or when the pomodoro timer completes. The user either completes the chosent task after a little more work before the pomodoro timer goes off, or after the timer goes off.
- Show an alert to confirm the completion, and set the new varaible TaskItem.isComplete to true if confirmed.
- Make the Alert message in TaskItemDetailView look like this
    - Message above should read "Complete Task: 'taskItem.detail string' ?"
    - Cancel and Confirm on the bottom, where Confirm sets taskItem.isComplete = true, and Cancel does nothing, both dismiss the alert.

# Scope
Don't get ambitious and mess with Goal, Milestone, or Step. Just focuson the TaskItem,
TaskItemRow, TaskItemDetailView, and PomodoroTimer for this sprint.


# Done
Done Criteria:
We are done when the user can see a Complete Task button below the task name in the header of TaskItemDetailView
- When the user taps the button, an Alert should appear both to confirm and make the process not so "willy-nilly" feeling, but to add a litle pomp and circumstance, just the minim amount for completing a task.
- The Alert sheet works
- Returning to MilestoneDetailView showing the Steps and the TaskItemRows, the completed TaskItems show "Complete" to the right of the task item detail text/textfield


    

